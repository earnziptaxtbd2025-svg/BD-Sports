// Minimal stand-ins for the existing Tournament/Team/Match modules
// (port of src/admin/setup.js: used by tests and the demo seed).
import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'database.dart';
import 'models.dart';

String hashToken(String t) => sha256.convert(utf8.encode(t)).toString();

int createUser(Db db,
    {required String name, required String role, required String token}) {
  if (!const {'admin', 'organizer', 'user'}.contains(role)) {
    throw ArgumentError('CHECK constraint failed: users.role');
  }
  final h = hashToken(token);
  if (db.users.values.any((u) => u.tokenHash == h)) {
    throw StateError('UNIQUE constraint failed: users.token_hash');
  }
  final id = db.nextId('users');
  db.users[id] =
      UserRecord(id: id, name: name, role: role, tokenHash: h);
  return id;
}

int createTeam(Db db, String name, [String? logoUrl]) {
  final id = db.nextId('teams');
  db.teams[id] = TeamRecord(id: id, name: name, logoUrl: logoUrl);
  return id;
}

int createTournament(
  Db db, {
  required String name,
  String? logoUrl,
  String? bannerUrl,
  String status = 'upcoming',
  String sport = 'cricket',
  required String format,
  required int overs,
  int ballsPerOver = 6,
  int? winPoints,
  int? lossPoints,
  int? noResultPoints,
  int? tiePoints,
  List<String> tiebreaks = const [],
  int? qualificationSpots,
  int? organizerId,
}) {
  if (overs <= 0) throw ArgumentError('CHECK constraint failed: overs_per_innings');
  if (ballsPerOver <= 0) throw ArgumentError('CHECK constraint failed: balls_per_over');
  for (final p in [winPoints, lossPoints, noResultPoints, tiePoints]) {
    if (p != null && p < 0) throw ArgumentError('CHECK constraint failed: points');
  }
  if (qualificationSpots != null && qualificationSpots <= 0) {
    throw ArgumentError('CHECK constraint failed: qualification_spots');
  }
  if (organizerId != null && !db.users.containsKey(organizerId)) {
    throw StateError('FOREIGN KEY constraint failed: tournaments.organizer_id');
  }
  final id = db.nextId('tournaments');
  db.tournaments[id] = TournamentRecord(
    id: id,
    name: name,
    logoUrl: logoUrl,
    bannerUrl: bannerUrl,
    status: status,
    sport: sport,
    format: format,
    oversPerInnings: overs,
    ballsPerOver: ballsPerOver,
    winPoints: winPoints,
    lossPoints: lossPoints,
    noResultPoints: noResultPoints,
    tiePoints: tiePoints,
    tiebreaks: List.unmodifiable(tiebreaks),
    qualificationSpots: qualificationSpots,
    organizerId: organizerId,
  );
  return id;
}

int createGroup(Db db, int tournamentId, String name) {
  if (!db.tournaments.containsKey(tournamentId)) {
    throw StateError('FOREIGN KEY constraint failed: groups.tournament_id');
  }
  if (db.groups.values
      .any((g) => g.tournamentId == tournamentId && g.name == name)) {
    throw StateError('UNIQUE constraint failed: groups.tournament_id, groups.name');
  }
  final id = db.nextId('groups');
  db.groups[id] = GroupRecord(id: id, tournamentId: tournamentId, name: name);
  return id;
}

void registerTeam(Db db, int tournamentId, int teamId, [int? groupId]) {
  if (!db.tournaments.containsKey(tournamentId) ||
      !db.teams.containsKey(teamId) ||
      (groupId != null && !db.groups.containsKey(groupId))) {
    throw StateError('FOREIGN KEY constraint failed: tournament_teams');
  }
  if (db.tournamentTeams
      .any((r) => r.tournamentId == tournamentId && r.teamId == teamId)) {
    throw StateError('UNIQUE constraint failed: tournament_teams');
  }
  db.tournamentTeams.add(TournamentTeamRecord(
      tournamentId: tournamentId, teamId: teamId, groupId: groupId));
}

int createMatch(
  Db db, {
  required int tournamentId,
  int? groupId,
  required int teamAId,
  required int teamBId,
  int? oversAllotted,
  String status = 'scheduled',
}) {
  if (teamAId == teamBId) throw ArgumentError('CHECK constraint failed: team_a_id <> team_b_id');
  if (oversAllotted != null && oversAllotted <= 0) {
    throw ArgumentError('CHECK constraint failed: overs_allotted');
  }
  if (!matchStatuses.contains(status)) {
    throw ArgumentError('CHECK constraint failed: matches.status');
  }
  if (!db.tournaments.containsKey(tournamentId) ||
      !db.teams.containsKey(teamAId) ||
      !db.teams.containsKey(teamBId) ||
      (groupId != null && !db.groups.containsKey(groupId))) {
    throw StateError('FOREIGN KEY constraint failed: matches');
  }
  final id = db.nextId('matches');
  db.matches[id] = MatchRecord(
    id: id,
    tournamentId: tournamentId,
    groupId: groupId,
    teamAId: teamAId,
    teamBId: teamBId,
    oversAllotted: oversAllotted,
    status: status,
  );
  return id;
}
