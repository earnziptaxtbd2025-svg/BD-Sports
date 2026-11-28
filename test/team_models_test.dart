import 'package:bd_sports/core/team/registration_models.dart';
import 'package:bd_sports/core/team/team_models.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime.utc(2026, 5, 1, 10);

TeamPlayer _p(String id, int n, {bool cap = false}) => TeamPlayer(
      id: id,
      fullName: 'Player $n',
      jerseyNumber: n,
      position: 'MF',
      isCaptain: cap,
      sortOrder: n,
    );

void main() {
  test('player round trip and damaged data', () {
    final p = _p('a', 7, cap: true).copyWith(photoPath: 'u/t/a.jpg');
    expect(TeamPlayer.fromJson(p.toJson()), p);
    expect(TeamPlayer.fromJson(null), isNull);
    expect(TeamPlayer.fromJson({'id': 'a'}), isNull);
    expect(TeamPlayer.fromJson({...p.toJson(), 'jersey_number': 'x'}), isNull);
  });

  test('team round trip and damaged data', () {
    final t = Team(
      id: 't1',
      ownerId: 'u1',
      name: 'Rangpur Tigers',
      sport: TeamSport.football,
      description: 'Hello',
      contactPhone: '+8801712345678',
      createdAt: _now,
      updatedAt: _now,
    );
    expect(Team.fromJson(t.toJson()), t);
    expect(Team.fromJson({...t.toJson(), 'sport': 'rugby'}), isNull);
    expect(Team.fromJson({...t.toJson(), 'created_at': 'x'}), isNull);
    expect(Team.fromJson('text'), isNull);
    expect(TeamBundle.fromJson({'team': 1, 'players': []}), isNull);
  });

  test('registration round trip, server row and damaged data', () {
    final r = Registration(
      id: 'r1',
      tournamentId: 'x',
      teamId: 't1',
      applicantId: 'u1',
      teamName: 'Tigers',
      captainName: 'Player 1',
      players: [_p('a', 1, cap: true)],
      status: RegistrationStatus.pending,
      syncState: RegistrationSyncState.notAccepted,
      syncReason: 'No',
      createdAt: _now,
    );
    expect(Registration.fromJson(r.toJson()), r);
    final server = {
      ...r.toJson()..remove('players'),
      'registration_players': [_p('a', 1, cap: true).toJson()],
    };
    expect(Registration.fromJson(server)?.players.length, 1);
    expect(Registration.fromJson({...r.toJson(), 'status': 'weird'}), isNull);
    expect(Registration.fromJson(null), isNull);
  });

  test('status codes', () {
    for (final s in RegistrationStatus.values) {
      expect(RegistrationStatus.tryFromCode(s.code), s);
    }
    expect(RegistrationStatus.tryFromCode('x'), isNull);
    expect(RegistrationStatus.pending.isActive, isTrue);
    expect(RegistrationStatus.rejected.isFinal, isTrue);
    expect(RegistrationStatus.withdrawn.isFinal, isTrue);
  });
}
