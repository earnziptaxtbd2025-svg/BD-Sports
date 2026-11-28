import 'package:bd_sports/core/team/registration_models.dart';
import 'package:bd_sports/core/team/registration_rules.dart';
import 'package:bd_sports/core/team/team_models.dart';
import 'package:bd_sports/core/tournament/tournament_status.dart';
import 'package:flutter_test/flutter_test.dart';

TeamPlayer _p(int n, {String pos = 'MF', bool cap = false, String? name}) =>
    TeamPlayer(
      id: 'p$n',
      fullName: name ?? 'Rahim Uddin $n',
      jerseyNumber: n,
      position: pos,
      isCaptain: cap,
    );

List<TeamPlayer> _squad(int count) => [
      for (var i = 1; i <= count; i++) _p(i, cap: i == 1),
    ];

void main() {
  group('team fields', () {
    test('team name', () {
      expect(RegistrationRules.validateTeamName('Ab'), RuleIssue.teamName);
      expect(RegistrationRules.validateTeamName('Abc'), isNull);
      expect(RegistrationRules.validateTeamName('A' * 40), isNull);
      expect(RegistrationRules.validateTeamName('A' * 41), RuleIssue.teamName);
      expect(RegistrationRules.validateTeamName('   Ab   '), RuleIssue.teamName);
      expect(RegistrationRules.validateTeamName('১২৩৪'), RuleIssue.teamName);
      expect(RegistrationRules.validateTeamName('রংপুর টাইগার্স'), isNull);
      expect(RegistrationRules.validateTeamName(null), RuleIssue.teamName);
    });

    test('duplicate key ignores case and spaces', () {
      expect(RegistrationRules.nameKey('  Rangpur   Tigers '),
          RegistrationRules.nameKey('rangpur tigers'));
    });

    test('description and phone', () {
      expect(RegistrationRules.validateDescription('a' * 200), isNull);
      expect(RegistrationRules.validateDescription('a' * 201), RuleIssue.description);
      expect(RegistrationRules.validateDescription(null), isNull);
      expect(RegistrationRules.validatePhone('01712345678'), isNull);
      expect(RegistrationRules.validatePhone('123'), RuleIssue.phone);
      expect(RegistrationRules.validatePhone(null), RuleIssue.phone);
    });

    test('team step needs a logo', () {
      expect(
        RegistrationRules.validateTeamStep(
          name: 'Tigers',
          description: '',
          phone: '01712345678',
          hasLogo: false,
        ),
        [RuleIssue.logo],
      );
    });
  });

  group('players', () {
    test('jersey parsing accepts Bangla digits', () {
      expect(RegistrationRules.parseJersey('০'), 0);
      expect(RegistrationRules.parseJersey('৯৯'), 99);
      expect(RegistrationRules.parseJersey('10'), 10);
      expect(RegistrationRules.parseJersey('100'), isNull);
      expect(RegistrationRules.parseJersey('-1'), isNull);
      expect(RegistrationRules.parseJersey('x'), isNull);
    });

    test('valid squad passes', () {
      expect(
        RegistrationRules.validatePlayers(_squad(8), TeamSport.football, min: 7, max: 15),
        isEmpty,
      );
    });

    test('each rule', () {
      List<RuleIssue> run(List<TeamPlayer> l, {int min = 0, int max = 25}) =>
          RegistrationRules.validatePlayers(l, TeamSport.football, min: min, max: max);
      expect(run([_p(1, cap: true), _p(1)]), contains(RuleIssue.jerseyTaken));
      expect(run([_p(100, cap: true)]), contains(RuleIssue.jerseyRange));
      expect(run([_p(1)]), contains(RuleIssue.noCaptain));
      expect(run([_p(1, cap: true), _p(2, cap: true)]), contains(RuleIssue.manyCaptains));
      expect(run([_p(1, cap: true, pos: 'BAT')]), contains(RuleIssue.position));
      expect(run([_p(1, cap: true, name: 'A')]), contains(RuleIssue.playerName));
      expect(run(_squad(6), min: 7), contains(RuleIssue.tooFew));
      expect(run(_squad(16), max: 15), contains(RuleIssue.tooMany));
      expect(run(_squad(26), max: 40), contains(RuleIssue.hardLimit));
      expect(run(const []), isEmpty);
      expect(
        RegistrationRules.validatePlayers(
          [_p(1, cap: true, pos: 'WK')],
          TeamSport.cricket,
        ),
        isEmpty,
      );
    });
  });

  group('status moves', () {
    test('decision table', () {
      for (final from in RegistrationStatus.values) {
        for (final d in RegistrationDecision.values) {
          final expected = switch ((from, d)) {
            (RegistrationStatus.pending, RegistrationDecision.approve) =>
              RegistrationStatus.approved,
            (RegistrationStatus.pending, RegistrationDecision.reject) =>
              RegistrationStatus.rejected,
            (RegistrationStatus.pending, RegistrationDecision.waitlist) =>
              RegistrationStatus.waitlisted,
            (RegistrationStatus.waitlisted, RegistrationDecision.approve) =>
              RegistrationStatus.approved,
            (RegistrationStatus.waitlisted, RegistrationDecision.reject) =>
              RegistrationStatus.rejected,
            (RegistrationStatus.approved, RegistrationDecision.reject) =>
              RegistrationStatus.rejected,
            _ => null,
          };
          expect(RegistrationRules.applyDecision(from, d), expected,
              reason: '$from $d');
        }
      }
    });

    test('final statuses have no decisions and no withdraw', () {
      for (final s in [RegistrationStatus.rejected, RegistrationStatus.withdrawn]) {
        expect(RegistrationRules.nextAllowedDecisions(s), isEmpty);
        expect(RegistrationRules.canWithdraw(s), isFalse);
      }
      expect(RegistrationRules.canWithdraw(RegistrationStatus.approved), isTrue);
    });

    test('reason only for reject', () {
      expect(RegistrationRules.requiresReason(RegistrationDecision.reject), isTrue);
      expect(RegistrationRules.requiresReason(RegistrationDecision.approve), isFalse);
      expect(RegistrationRules.isValidReason('123456789'), isFalse);
      expect(RegistrationRules.isValidReason('1234567890'), isTrue);
      expect(RegistrationRules.isValidReason('          '), isFalse);
    });

    test('initial status', () {
      expect(RegistrationRules.initialStatus(approvedCount: 3, teamLimit: 4),
          RegistrationStatus.pending);
      expect(RegistrationRules.initialStatus(approvedCount: 4, teamLimit: 4),
          RegistrationStatus.waitlisted);
      expect(RegistrationRules.initialStatus(approvedCount: 99, teamLimit: null),
          RegistrationStatus.pending);
    });

    test('canEditPlayers for every pair', () {
      for (final t in TournamentStatus.values) {
        for (final r in RegistrationStatus.values) {
          final expected = r.isActive &&
              t != TournamentStatus.ongoing &&
              t != TournamentStatus.completed &&
              t != TournamentStatus.cancelled;
          expect(
            RegistrationRules.canEditPlayers(tournament: t, registration: r),
            expected,
          );
        }
      }
    });

    test('open check uses status and deadline', () {
      RegistrationTournamentInfo info(TournamentStatus s, DateTime? d) =>
          RegistrationTournamentInfo(
            id: 'x',
            title: 't',
            sport: TeamSport.football,
            status: s,
            registrationDeadline: d,
          );
      final now = DateTime.utc(2026, 6, 1);
      expect(RegistrationRules.isOpen(info(TournamentStatus.registrationOpen, null), now), isTrue);
      expect(RegistrationRules.isOpen(info(TournamentStatus.published, null), now), isFalse);
      expect(
        RegistrationRules.isOpen(
          info(TournamentStatus.registrationOpen, now.subtract(const Duration(seconds: 1))),
          now,
        ),
        isFalse,
      );
    });
  });

  test('public form hides phone and (by default) photos', () {
    Registration reg({required bool show}) => Registration(
          id: 'r',
          tournamentId: 't',
          teamId: 'tm',
          applicantId: 'secret-user',
          teamName: 'Tigers',
          captainName: 'Cap',
          contactPhone: '+8801712345678',
          players: [_p(1, cap: true).copyWith(photoPath: 'u/tm/p1.jpg')],
          showPlayerPhotos: show,
          status: RegistrationStatus.approved,
          createdAt: DateTime.utc(2026),
        );
    final hidden = RegistrationRules.toPublic(reg(show: false));
    expect(hidden.players.single.photoPath, isNull);
    expect(hidden.players.single.fullName, isNotEmpty);
    expect(RegistrationRules.toPublic(reg(show: true)).players.single.photoPath,
        'u/tm/p1.jpg');
  });

  test('counts', () {
    final base = Registration(
      id: 'r',
      tournamentId: 't',
      teamId: 'tm',
      applicantId: 'u',
      teamName: 'T',
      captainName: 'C',
      players: const [],
      status: RegistrationStatus.pending,
      createdAt: DateTime.utc(2026),
    );
    final c = RegistrationRules.counts([
      base,
      base.copyWith(status: RegistrationStatus.approved),
      base.copyWith(status: RegistrationStatus.approved),
      base.copyWith(status: RegistrationStatus.waitlisted),
      base.copyWith(status: RegistrationStatus.rejected),
    ]);
    expect([c.pending, c.approved, c.waitlisted, c.rejected], [1, 2, 1, 1]);
  });
}
