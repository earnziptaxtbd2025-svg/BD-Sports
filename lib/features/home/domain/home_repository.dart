import 'location.dart';
import 'match_summary.dart';
import 'sport.dart';
import 'tournament.dart';
import 'viewer.dart';

enum HomeFailureKind { offline, timeout, server, unknown }

/// The only exception type the UI layer understands. Adapters must map their
/// transport errors (socket, HTTP 5xx, Firebase, Supabase...) to this and never
/// put raw backend messages or stack traces in it.
class HomeDataException implements Exception {
  const HomeDataException(this.kind);

  final HomeFailureKind kind;

  @override
  String toString() => 'HomeDataException(${kind.name})';
}

/// Integration boundary between the Home Page and the existing backend.
///
/// Implement this on top of the project's real repository/API layer. The
/// backend (rules / RLS / API) MUST enforce: only published and approved
/// tournaments are returned, and no private organizer data is included.
/// The client additionally re-validates, but that is defense-in-depth only.
abstract class HomeRepository {
  /// Whether the backend exposes a reliable popularity signal (registered
  /// teams, participants, verified views). When false, the Popular section is
  /// hidden rather than faked.
  bool get supportsPopularity;

  /// Never throws for guests: return [HomeViewer.guest].
  Future<HomeViewer> loadViewer();

  /// Tournaments explicitly flagged as featured by a trusted backend field.
  Future<List<Tournament>> featuredTournaments({
    required Sport? sport,
    required int limit,
  });

  Future<List<Tournament>> nearbyTournaments({
    required LocationQuery location,
    required Sport? sport,
    required int limit,
  });

  /// Most recently created published tournaments, newest first.
  Future<List<Tournament>> newTournaments({
    required Sport? sport,
    required int limit,
  });

  /// Published tournaments starting on/after [fromUtc], soonest first.
  Future<List<Tournament>> upcomingTournaments({
    required Sport? sport,
    required DateTime fromUtc,
    required int limit,
  });

  /// Ranked by a real popularity signal. Only called when
  /// [supportsPopularity] is true.
  Future<List<Tournament>> popularTournaments({
    required Sport? sport,
    required int limit,
  });

  /// Matches with `startUtc <= startsAt < endUtc`, soonest first.
  Future<List<MatchSummary>> matches({
    required DateTime startUtc,
    required DateTime endUtc,
    required Sport? sport,
    required int limit,
  });
}
