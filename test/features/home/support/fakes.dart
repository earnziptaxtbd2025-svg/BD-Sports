import 'dart:async';

import 'package:bd_sports/features/home/home.dart';

/// Test double for the repository boundary. Used only in tests.
class FakeHomeRepository implements HomeRepository {
  FakeHomeRepository({
    this.viewer = const HomeViewer(
      user: HomeUser(displayName: 'Rafi'),
      location: UserLocationProfile(
        union: AreaRef(id: 'u1', name: 'Dhanmondi'),
        upazila: AreaRef(id: 'up1', name: 'Dhanmondi Upazila'),
        district: AreaRef(id: 'd1', name: 'Dhaka'),
      ),
    ),
    this.popularSupported = true,
  });

  HomeViewer viewer;
  bool popularSupported;

  List<Tournament> featured = <Tournament>[];
  List<Tournament> nearby = <Tournament>[];
  List<Tournament> newest = <Tournament>[];
  List<Tournament> upcoming = <Tournament>[];
  List<Tournament> popular = <Tournament>[];
  List<MatchSummary> matchList = <MatchSummary>[];

  Object? nearbyError;
  Object? matchesError;
  Object? viewerError;
  Future<void>? nearbyGate;

  int nearbyCalls = 0;
  int popularCalls = 0;
  int matchCalls = 0;
  LocationQuery? lastNearbyQuery;
  Sport? lastNearbySport;
  DateTime? lastMatchStart;
  DateTime? lastMatchEnd;

  List<Tournament> _bySport(List<Tournament> src, Sport? sport) =>
      sport == null ? List<Tournament>.of(src) : src.where((t) => t.sport == sport).toList();

  @override
  bool get supportsPopularity => popularSupported;

  @override
  Future<HomeViewer> loadViewer() async {
    final error = viewerError;
    if (error != null) throw error;
    return viewer;
  }

  @override
  Future<List<Tournament>> featuredTournaments({
    required Sport? sport,
    required int limit,
  }) async => List<Tournament>.of(featured);

  @override
  Future<List<Tournament>> nearbyTournaments({
    required LocationQuery location,
    required Sport? sport,
    required int limit,
  }) async {
    nearbyCalls++;
    lastNearbyQuery = location;
    lastNearbySport = sport;
    final snapshot = List<Tournament>.of(nearby);
    await nearbyGate;
    final error = nearbyError;
    if (error != null) throw error;
    return snapshot;
  }

  @override
  Future<List<Tournament>> newTournaments({
    required Sport? sport,
    required int limit,
  }) async => List<Tournament>.of(newest);

  @override
  Future<List<Tournament>> upcomingTournaments({
    required Sport? sport,
    required DateTime fromUtc,
    required int limit,
  }) async => List<Tournament>.of(upcoming);

  @override
  Future<List<Tournament>> popularTournaments({
    required Sport? sport,
    required int limit,
  }) async {
    popularCalls++;
    return _bySport(popular, sport);
  }

  @override
  Future<List<MatchSummary>> matches({
    required DateTime startUtc,
    required DateTime endUtc,
    required Sport? sport,
    required int limit,
  }) async {
    matchCalls++;
    lastMatchStart = startUtc;
    lastMatchEnd = endUtc;
    final error = matchesError;
    if (error != null) throw error;
    return List<MatchSummary>.of(matchList);
  }
}

class FakeFilterStore implements HomeFilterStore {
  FakeFilterStore([this.saved]);

  HomeFilters? saved;
  HomeFilters? written;

  @override
  Future<HomeFilters?> read() async => saved;

  @override
  Future<void> write(HomeFilters filters) async {
    written = filters;
  }
}

Tournament tournament(
  String id, {
  String? name,
  Sport sport = Sport.football,
  TournamentStatus status = TournamentStatus.upcoming,
  RegistrationStatus registration = RegistrationStatus.open,
  DateTime? startDate,
  DateTime? createdAt,
  String? posterUrl,
  String? location = 'Dhanmondi, Dhaka',
  String? organizer,
  int? teams,
  bool featured = false,
}) {
  return Tournament(
    id: id,
    name: name ?? 'Tournament $id',
    sport: sport,
    status: status,
    registration: registration,
    startDate: startDate,
    createdAt: createdAt,
    posterUrl: posterUrl,
    locationLabel: location,
    organizerName: organizer,
    registeredTeams: teams,
    isFeatured: featured,
  );
}

MatchSummary match(
  String id,
  DateTime startsAt, {
  Sport sport = Sport.football,
  String teamA = 'Team A',
  String teamB = 'Team B',
  String tournamentName = 'League',
  String? venue,
  MatchStatus status = MatchStatus.scheduled,
}) {
  return MatchSummary(
    id: id,
    sport: sport,
    teamA: teamA,
    teamB: teamB,
    startsAt: startsAt,
    tournamentName: tournamentName,
    venue: venue,
    status: status,
  );
}
