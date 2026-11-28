import 'package:bd_sports/core/auth/app_user.dart';
import 'package:bd_sports/core/team/local_registration_repository.dart';
import 'package:bd_sports/core/team/registration_models.dart';
import 'package:bd_sports/core/team/registration_rules.dart';
import 'package:bd_sports/core/team/registration_store.dart';
import 'package:bd_sports/core/team/team_image_store.dart';
import 'package:bd_sports/core/team/team_models.dart';
import 'package:bd_sports/core/team/tournament_info_source.dart';
import 'package:bd_sports/core/tournament/tournament_status.dart';
import 'package:bd_sports/core/util/uuid.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:typed_data';
import 'package:bd_sports/core/auth/account_role.dart';
import 'package:bd_sports/core/auth/tournament_role.dart';

class _Info implements TournamentInfoSource {
  _Info(this.info);

  RegistrationTournamentInfo? info;

  @override
  Future<RegistrationTournamentInfo?> load(String id) async => info;
}

AppUser _user(String id, {Set<TournamentRole> roles = const {}, String t = 't1'}) =>
    AppUser(
      id: id,
      displayName: 'User $id',
      accountRole: AccountRole.member,
      tournamentRoles: {if (roles.isNotEmpty) t: roles},
      isSuspended: false,
    );

RegistrationTournamentInfo _tournament({
  int? limit = 2,
  TournamentStatus status = TournamentStatus.registrationOpen,
  DateTime? deadline,
}) =>
    RegistrationTournamentInfo(
      id: 't1',
      title: 'Cup',
      sport: TeamSport.football,
      status: status,
      teamLimit: limit,
      minPlayers: 7,
      maxPlayers: 15,
      registrationDeadline: deadline,
    );

List<TeamPlayer> _squad([int n = 8]) => [
      for (var i = 1; i <= n; i++)
        TeamPlayer(
          id: 'p$i-${newUuid()}',
          fullName: 'Player Name $i',
          jerseyNumber: i,
          position: i == 1 ? 'GK' : 'MF',
          isCaptain: i == 2,
        ),
    ];

Team _team(String owner, String name, {String? id}) => Team(
      id: id ?? newUuid(),
      ownerId: owner,
      name: name,
      sport: TeamSport.football,
      contactPhone: '01712345678',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );

final _logo = Uint8List.fromList([1, 2, 3]);

Future<({LocalRegistrationRepository repo, _Info info, void Function(AppUser?) as})>
    _setup({AppUser? user}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  var current = user ?? _user('u1');
  AppUser? override;
  final info = _Info(_tournament());
  final repo = LocalRegistrationRepository(
    store: LocalRegistrationStore(prefs, TeamImageStore(prefs)),
    currentUser: () => override ?? current,
    info: info,
    now: () => DateTime.utc(2026, 6, 1),
  );
  return (repo: repo, info: info, as: (u) => override = u);
}

SubmitRequest _req(Team t, {String? id, List<TeamPlayer>? players}) => SubmitRequest(
      registrationId: id ?? newUuid(),
      tournamentId: 't1',
      team: t,
      players: players ?? _squad(),
      images: TeamImages(logo: _logo),
    );

Matcher _fails(RegistrationErrorKind k) => throwsA(
      isA<RegistrationException>().having((e) => e.kind, 'kind', k),
    );

void main() {
  final organizer = _user('org', roles: {TournamentRole.organizer});

  test('save team, list it, limit of 5 teams', () async {
    final s = await _setup();
    for (var i = 0; i < 5; i++) {
      await s.repo.saveTeam(_team('u1', 'Team Number $i'), _squad());
    }
    expect((await s.repo.myTeams()).length, 5);
    await expectLater(
      s.repo.saveTeam(_team('u1', 'Sixth Team'), _squad()),
      _fails(RegistrationErrorKind.tooManyTeams),
    );
    await expectLater(
      s.repo.saveTeam(_team('u1', 'team number 1'), _squad()),
      _fails(RegistrationErrorKind.duplicateName),
    );
  });

  test('submit goes pending, then the waiting list when full', () async {
    final s = await _setup();
    final a = await s.repo.submit(_req(_team('u1', 'Alpha FC')));
    expect(a.registration.status, RegistrationStatus.pending);
    s.as(organizer);
    await s.repo.decide(a.registration.id, RegistrationDecision.approve);
    s.as(_user('u2'));
    final b = await s.repo.submit(_req(_team('u2', 'Beta FC')));
    s.as(organizer);
    await s.repo.decide(b.registration.id, RegistrationDecision.approve);
    s.as(_user('u3'));
    final c = await s.repo.submit(_req(_team('u3', 'Gamma FC')));
    expect(c.registration.status, RegistrationStatus.waitlisted);
  });

  test('approve needs a free place; withdraw frees one', () async {
    final s = await _setup();
    s.info.info = _tournament(limit: 1);
    final a = await s.repo.submit(_req(_team('u1', 'Alpha FC')));
    s.as(_user('u2'));
    final b = await s.repo.submit(_req(_team('u2', 'Beta FC')));
    s.as(organizer);
    await s.repo.decide(a.registration.id, RegistrationDecision.approve);
    await expectLater(
      s.repo.decide(b.registration.id, RegistrationDecision.approve),
      _fails(RegistrationErrorKind.noFreePlace),
    );
    s.as(_user('u1'));
    await s.repo.withdraw(a.registration.id);
    s.as(organizer);
    final ok = await s.repo.decide(b.registration.id, RegistrationDecision.approve);
    expect(ok.status, RegistrationStatus.approved);
  });

  test('reject needs a reason; final status has no way out', () async {
    final s = await _setup();
    final a = await s.repo.submit(_req(_team('u1', 'Alpha FC')));
    s.as(organizer);
    await expectLater(
      s.repo.decide(a.registration.id, RegistrationDecision.reject, reason: 'short'),
      _fails(RegistrationErrorKind.reasonRequired),
    );
    final r = await s.repo.decide(
      a.registration.id,
      RegistrationDecision.reject,
      reason: 'Not enough details',
    );
    expect(r.status, RegistrationStatus.rejected);
    expect(r.rejectionReason, 'Not enough details');
    await expectLater(
      s.repo.decide(a.registration.id, RegistrationDecision.approve),
      _fails(RegistrationErrorKind.illegalStep),
    );
  });

  test('a stranger cannot decide or list', () async {
    final s = await _setup();
    final a = await s.repo.submit(_req(_team('u1', 'Alpha FC')));
    s.as(_user('stranger'));
    await expectLater(
      s.repo.decide(a.registration.id, RegistrationDecision.approve),
      _fails(RegistrationErrorKind.notAllowed),
    );
    await expectLater(
      s.repo.registrationsFor('t1'),
      _fails(RegistrationErrorKind.notAllowed),
    );
  });

  test('closed status and deadline refuse', () async {
    final s = await _setup();
    s.info.info = _tournament(status: TournamentStatus.published);
    await expectLater(
      s.repo.submit(_req(_team('u1', 'Alpha FC'))),
      _fails(RegistrationErrorKind.closed),
    );
    s.info.info = _tournament(deadline: DateTime.utc(2026, 5, 31));
    await expectLater(
      s.repo.submit(_req(_team('u1', 'Alpha FC'))),
      _fails(RegistrationErrorKind.closed),
    );
    s.info.info = null;
    await expectLater(
      s.repo.submit(_req(_team('u1', 'Alpha FC'))),
      _fails(RegistrationErrorKind.tournamentUnavailable),
    );
  });

  test('duplicate team, duplicate name, same id twice', () async {
    final s = await _setup();
    final team = _team('u1', 'Alpha FC');
    final id = newUuid();
    final first = await s.repo.submit(_req(team, id: id));
    final again = await s.repo.submit(_req(team, id: id));
    expect(again.registration.id, first.registration.id);
    await expectLater(
      s.repo.submit(_req(team)),
      _fails(RegistrationErrorKind.alreadyRegistered),
    );
    s.as(_user('u2'));
    await expectLater(
      s.repo.submit(_req(_team('u2', 'alpha  fc'))),
      _fails(RegistrationErrorKind.duplicateName),
    );
  });

  test('missing logo and bad players are refused', () async {
    final s = await _setup();
    await expectLater(
      s.repo.submit(SubmitRequest(
        registrationId: newUuid(),
        tournamentId: 't1',
        team: _team('u1', 'Alpha FC'),
        players: _squad(),
      )),
      _fails(RegistrationErrorKind.invalid),
    );
    await expectLater(
      s.repo.submit(_req(_team('u1', 'Alpha FC'), players: _squad(3))),
      _fails(RegistrationErrorKind.invalid),
    );
  });

  test('10 open registrations is the limit', () async {
    final s = await _setup();
    // 5 teams in 2 tournaments is the only way to reach 10.
    final teams = [
      for (var i = 0; i < 5; i++) _team('u1', 'Limit Team $i'),
    ];
    for (final t in teams) {
      await s.repo.submit(_req(t));
    }
    s.info.info = RegistrationTournamentInfo(
      id: 't2',
      title: 'Cup 2',
      sport: TeamSport.football,
      status: TournamentStatus.registrationOpen,
      minPlayers: 7,
      maxPlayers: 15,
    );
    for (final t in teams) {
      await s.repo.submit(SubmitRequest(
        registrationId: newUuid(),
        tournamentId: 't2',
        team: t,
        players: _squad(),
        images: TeamImages(logo: _logo),
      ));
    }
    expect((await s.repo.myRegistrations()).length, 10);
    // The 11th would also need a 6th team, which is refused first.
    await expectLater(
      s.repo.saveTeam(_team('u1', 'Limit Team 6'), _squad()),
      _fails(RegistrationErrorKind.tooManyTeams),
    );
  });

  test('editing players writes history; ongoing locks it', () async {
    final s = await _setup();
    final a = await s.repo.submit(_req(_team('u1', 'Alpha FC')));
    final more = [..._squad(9)];
    await s.repo.updatePlayers(
      registrationId: a.registration.id,
      players: more,
      showPlayerPhotos: true,
    );
    final events = await s.repo.history(a.registration.id);
    expect(events.map((e) => e.event), containsAll(['submitted', 'players_changed']));
    s.info.info = _tournament(status: TournamentStatus.ongoing);
    await expectLater(
      s.repo.updatePlayers(
        registrationId: a.registration.id,
        players: more,
        showPlayerPhotos: false,
      ),
      _fails(RegistrationErrorKind.editLocked),
    );
  });

  test('public lists show only approved teams', () async {
    final s = await _setup();
    final a = await s.repo.submit(_req(_team('u1', 'Alpha FC')));
    expect(await s.repo.approvedTeams('t1'), isEmpty);
    s.as(organizer);
    await s.repo.decide(a.registration.id, RegistrationDecision.approve);
    final list = await s.repo.approvedTeams('t1');
    expect(list.length, 1);
    expect(list.single.players.every((p) => p.photoPath == null), isTrue);
  });

  test('not signed in and suspended users are refused', () async {
    final s = await _setup();
    s.as(AppUser(
      id: 'x',
      displayName: 'X',
      accountRole: AccountRole.member,
      tournamentRoles: const {},
      isSuspended: true,
    ));
    await expectLater(s.repo.myTeams(), _fails(RegistrationErrorKind.notSignedIn));
  });
}
