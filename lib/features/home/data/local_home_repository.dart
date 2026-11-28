import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/current_user_provider.dart';
import '../../../core/l10n/app_formats.dart';
import '../../../core/l10n/app_language.dart';
import '../../../core/l10n/language_provider.dart';
import '../../../core/location/area_location.dart';
import '../../../core/tournament/tournament.dart' as core;
import '../../../core/tournament/tournament_enums.dart' as core;
import '../../../core/tournament/tournament_repository.dart';
import '../application/bd_time.dart';
import '../domain/home_repository.dart';
import '../domain/location.dart';
import '../domain/match_summary.dart';
import '../domain/sport.dart';
import '../domain/tournament.dart' as home;
import '../domain/viewer.dart';

/// Gives the Home page its data from the tournaments kept on the phone (Step 1.3 and
/// 1.4). When the server is connected later, only this class changes.
///
/// Not available yet (the Home page then hides or empties the section):
/// * Featured: needs the admin flag (Step 1.14).
/// * Popular: needs registered-team counts (Step 1.7).
/// * Today and tomorrow matches: need matches (Step 1.9).
/// * Posters: pictures are only on the phone, there is no picture address yet.
class LocalHomeRepository implements HomeRepository {
  LocalHomeRepository(this._ref);

  final Ref _ref;

  TournamentRepository get _tournaments => _ref.read(tournamentRepositoryProvider);

  AppLanguage get _language => _ref.read(languageProvider);

  @override
  bool get supportsPopularity => false;

  @override
  Future<HomeViewer> loadViewer() async {
    final user = _ref.read(currentUserProvider);
    if (user == null) {
      return HomeViewer.guest;
    }
    return HomeViewer(
      user: HomeUser(displayName: user.displayName),
      location: profileLocation(user.area, _language),
    );
  }

  @override
  Future<List<home.Tournament>> featuredTournaments({
    required Sport? sport,
    required int limit,
  }) async =>
      const <home.Tournament>[];

  @override
  Future<List<home.Tournament>> nearbyTournaments({
    required LocationQuery location,
    required Sport? sport,
    required int limit,
  }) async {
    return _all(sport).where((entry) => inArea(entry.$1, location)).map((e) => e.$2).take(limit).toList();
  }

  @override
  Future<List<home.Tournament>> newTournaments({
    required Sport? sport,
    required int limit,
  }) async =>
      _all(sport).map((e) => e.$2).take(limit).toList();

  @override
  Future<List<home.Tournament>> upcomingTournaments({
    required Sport? sport,
    required DateTime fromUtc,
    required int limit,
  }) async =>
      _all(sport).map((e) => e.$2).take(limit).toList();

  @override
  Future<List<home.Tournament>> popularTournaments({
    required Sport? sport,
    required int limit,
  }) async =>
      const <home.Tournament>[];

  @override
  Future<List<MatchSummary>> matches({
    required DateTime startUtc,
    required DateTime endUtc,
    required Sport? sport,
    required int limit,
  }) async =>
      const <MatchSummary>[];

  /// Every saved tournament as (saved record, Home record). The Home rules drop the
  /// ones that must stay hidden (draft, pending approval, completed, cancelled).
  List<(core.Tournament, home.Tournament)> _all(Sport? sport) {
    final result = <(core.Tournament, home.Tournament)>[];
    for (final core.Tournament saved in _tournaments.listAll()) {
      final mapped = toHome(saved, _language);
      if (sport != null && mapped.sport != sport) {
        continue;
      }
      result.add((saved, mapped));
    }
    return result;
  }

  // ---- Mapping (public so tests can check it) ----------------------------

  static home.TournamentStatus statusOf(core.TournamentStatus status) {
    switch (status) {
      case core.TournamentStatus.draft:
        return home.TournamentStatus.draft;
      case core.TournamentStatus.pendingApproval:
        return home.TournamentStatus.pendingApproval;
      case core.TournamentStatus.published:
      case core.TournamentStatus.registrationOpen:
      case core.TournamentStatus.registrationClosed:
        return home.TournamentStatus.upcoming;
      case core.TournamentStatus.ongoing:
        return home.TournamentStatus.ongoing;
      case core.TournamentStatus.completed:
        return home.TournamentStatus.completed;
      case core.TournamentStatus.cancelled:
        return home.TournamentStatus.cancelled;
    }
  }

  static home.RegistrationStatus registrationOf(core.TournamentStatus status) {
    switch (status) {
      case core.TournamentStatus.published:
        return home.RegistrationStatus.notStarted;
      case core.TournamentStatus.registrationOpen:
        return home.RegistrationStatus.open;
      case core.TournamentStatus.registrationClosed:
      case core.TournamentStatus.ongoing:
      case core.TournamentStatus.completed:
        return home.RegistrationStatus.closed;
      case core.TournamentStatus.draft:
      case core.TournamentStatus.pendingApproval:
      case core.TournamentStatus.cancelled:
        return home.RegistrationStatus.unknown;
    }
  }

  static home.Tournament toHome(core.Tournament t, AppLanguage language) {
    final area = t.area;
    return home.Tournament(
      id: t.id,
      name: t.name,
      sport: t.sport == core.TournamentSport.cricket ? Sport.cricket : Sport.football,
      status: statusOf(t.status),
      registration: registrationOf(t.status),
      // The saved date is a whole day; the Home page works with Bangladesh time.
      startDate: DateTime.utc(t.startDate.year, t.startDate.month, t.startDate.day)
          .subtract(BdTime.offset),
      createdAt: t.createdAt.toUtc(),
      locationLabel: area == null || area.isEmpty ? null : area.summary(language),
      organizerName: t.organizerName.trim().isEmpty ? null : t.organizerName.trim(),
      prizeText: t.prizeTotal > 0 ? AppFormats(language).money(t.prizeTotal) : null,
    );
  }

  /// Text written by people is compared in one shape: trimmed, lower case, single spaces.
  static String key(String text) =>
      text.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  /// District has an exact code. Upazila and union are typed text (Step 1.2), so their
  /// id is the district code plus the typed name in one shape.
  static String areaId(String districtCode, String typed) => '$districtCode|${key(typed)}';

  static UserLocationProfile? profileLocation(AreaLocation? area, AppLanguage language) {
    final district = area?.district;
    if (area == null || district == null) {
      return null;
    }
    AreaRef? typed(String text) => key(text).isEmpty
        ? null
        : AreaRef(id: areaId(district.code, text), name: text.trim());
    return UserLocationProfile(
      union: typed(area.union),
      upazila: typed(area.upazila),
      district: AreaRef(id: district.code, name: district.labelFor(language)),
    );
  }

  static bool inArea(core.Tournament t, LocationQuery query) {
    if (query.isNationwide) {
      return true;
    }
    final area = t.area;
    final district = area?.district;
    if (area == null || district == null) {
      return false;
    }
    switch (query.level) {
      case AreaLevel.district:
        return district.code == query.areaId;
      case AreaLevel.upazila:
        return areaId(district.code, area.upazila) == query.areaId;
      case AreaLevel.union:
        return areaId(district.code, area.union) == query.areaId;
      case null:
        return true;
    }
  }
}

final homeRepositoryProvider = Provider<HomeRepository>(
  (ref) => LocalHomeRepository(ref),
);
