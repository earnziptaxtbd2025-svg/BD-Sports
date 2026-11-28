import 'package:bd_sports/features/home/home.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

void main() {
  group('BdTime', () {
    test('start of day is Bangladesh midnight expressed in UTC', () {
      // 2026-11-22 10:00Z == 16:00 in Bangladesh.
      final now = DateTime.utc(2026, 11, 22, 10);
      expect(BdTime.startOfDayUtc(now), DateTime.utc(2026, 11, 21, 18));
      expect(
        BdTime.startOfDayUtc(now, dayOffset: 1),
        DateTime.utc(2026, 11, 22, 18),
      );
    });

    test('date boundary: 20:00Z is already the next day in Bangladesh', () {
      final now = DateTime.utc(2026, 11, 22, 20); // 02:00 on the 23rd in BD
      expect(BdTime.startOfDayUtc(now), DateTime.utc(2026, 11, 22, 18));
    });

    test('month boundary rolls over correctly', () {
      final now = DateTime.utc(2026, 11, 30, 19); // 01:00 on Dec 1 in BD
      expect(BdTime.startOfDayUtc(now), DateTime.utc(2026, 11, 30, 18));
      expect(
        BdTime.startOfDayUtc(now, dayOffset: 1),
        DateTime.utc(2026, 12, 1, 18),
      );
    });
  });

  group('TournamentRules.visible', () {
    test('hides draft, pending, completed, cancelled and unknown', () {
      final list = TournamentRules.visible(<Tournament>[
        tournament('a', status: TournamentStatus.draft),
        tournament('b', status: TournamentStatus.pendingApproval),
        tournament('c', status: TournamentStatus.completed),
        tournament('d', status: TournamentStatus.cancelled),
        tournament('e', status: TournamentStatus.unknown),
        tournament('f', status: TournamentStatus.upcoming),
        tournament('g', status: TournamentStatus.ongoing),
      ]);
      expect(list.map((t) => t.id), <String>['f', 'g']);
    });

    test('filters by sport and removes duplicates and malformed records', () {
      final list = TournamentRules.visible(<Tournament>[
        tournament('a', sport: Sport.football),
        tournament('a', sport: Sport.football),
        tournament('b', sport: Sport.cricket),
        tournament('', sport: Sport.football),
        tournament('c', name: '   ', sport: Sport.football),
      ], sport: Sport.football);
      expect(list.map((t) => t.id), <String>['a']);
    });
  });

  group('TournamentRules.featured', () {
    test('returns only explicitly featured tournaments', () {
      final list = TournamentRules.featured(<Tournament>[
        tournament('a'),
        tournament('b', featured: true),
      ]);
      expect(list.map((t) => t.id), <String>['b']);
    });

    test('never promotes a tournament to featured on its own', () {
      expect(TournamentRules.featured(<Tournament>[tournament('a')]), isEmpty);
    });
  });

  group('TournamentRules.newest', () {
    test('sorts newest first and excludes records without createdAt', () {
      final list = TournamentRules.newest(<Tournament>[
        tournament('old', createdAt: DateTime.utc(2026, 1, 1)),
        tournament('new', createdAt: DateTime.utc(2026, 11, 1)),
        tournament('mid', createdAt: DateTime.utc(2026, 6, 1)),
        tournament('none'),
      ]);
      expect(list.map((t) => t.id), <String>['new', 'mid', 'old']);
    });

    test('does not expose draft tournaments even if newest', () {
      final list = TournamentRules.newest(<Tournament>[
        tournament(
          'draft',
          status: TournamentStatus.draft,
          createdAt: DateTime.utc(2026, 11, 20),
        ),
        tournament('ok', createdAt: DateTime.utc(2026, 1, 1)),
      ]);
      expect(list.map((t) => t.id), <String>['ok']);
    });
  });

  group('TournamentRules.upcoming', () {
    // 2026-11-22 10:00Z == 16:00 Bangladesh time on the 22nd.
    final now = DateTime.utc(2026, 11, 22, 10);

    test('keeps future start dates sorted by nearest first', () {
      final list = TournamentRules.upcoming(<Tournament>[
        tournament('later', startDate: DateTime.utc(2026, 12, 20)),
        tournament('soon', startDate: DateTime.utc(2026, 11, 25)),
      ], nowUtc: now);
      expect(list.map((t) => t.id), <String>['soon', 'later']);
    });

    test('excludes past, ongoing, completed, cancelled and undated', () {
      final list = TournamentRules.upcoming(<Tournament>[
        tournament('past', startDate: DateTime.utc(2026, 11, 1)),
        tournament(
          'ongoing',
          status: TournamentStatus.ongoing,
          startDate: DateTime.utc(2026, 12, 1),
        ),
        tournament(
          'completed',
          status: TournamentStatus.completed,
          startDate: DateTime.utc(2026, 12, 1),
        ),
        tournament(
          'cancelled',
          status: TournamentStatus.cancelled,
          startDate: DateTime.utc(2026, 12, 1),
        ),
        tournament('undated'),
        tournament('ok', startDate: DateTime.utc(2026, 12, 1)),
      ], nowUtc: now);
      expect(list.map((t) => t.id), <String>['ok']);
    });

    test('a tournament starting later today (Bangladesh) is still upcoming', () {
      // 2026-11-22 18:00 BD == 12:00Z
      final list = TournamentRules.upcoming(<Tournament>[
        tournament('today', startDate: DateTime.utc(2026, 11, 22, 12)),
        // started yesterday evening Bangladesh time
        tournament('yesterday', startDate: DateTime.utc(2026, 11, 21, 17)),
      ], nowUtc: now);
      expect(list.map((t) => t.id), <String>['today']);
    });
  });

  group('TournamentRules.popular', () {
    test('keeps the backend ranking and drops hidden records', () {
      final list = TournamentRules.popular(<Tournament>[
        tournament('1', teams: 40),
        tournament('draft', status: TournamentStatus.draft, teams: 99),
        tournament('2', teams: 12),
      ]);
      expect(list.map((t) => t.id), <String>['1', '2']);
    });
  });

  group('MatchRules.forRange', () {
    final start = DateTime.utc(2026, 11, 21, 18);
    final end = DateTime.utc(2026, 11, 22, 18);

    test('includes start, excludes end (half-open range)', () {
      final list = MatchRules.forRange(<MatchSummary>[
        match('at-start', start),
        match('at-end', end),
        match('inside', DateTime.utc(2026, 11, 22, 3)),
      ], startUtc: start, endUtc: end);
      expect(list.map((m) => m.id), <String>['at-start', 'inside']);
    });

    test('dedupes, filters sport and sorts by time', () {
      final list = MatchRules.forRange(<MatchSummary>[
        match('b', DateTime.utc(2026, 11, 22, 5)),
        match('a', DateTime.utc(2026, 11, 22, 1)),
        match('a', DateTime.utc(2026, 11, 22, 1)),
        match('c', DateTime.utc(2026, 11, 22, 2), sport: Sport.cricket),
      ], startUtc: start, endUtc: end, sport: Sport.football);
      expect(list.map((m) => m.id), <String>['a', 'b']);
    });
  });

  group('Location resolution', () {
    const profile = UserLocationProfile(
      union: AreaRef(id: 'u1', name: 'Union'),
      upazila: AreaRef(id: 'up1', name: 'Upazila'),
      district: AreaRef(id: 'd1', name: 'District'),
    );

    test('nearby uses the most specific profile area', () {
      final r = ResolvedLocation.resolve(LocationScope.nearby, profile);
      expect(r.level, AreaLevel.union);
      expect(r.query, const LocationQuery(level: AreaLevel.union, areaId: 'u1'));
    });

    test('nearby falls back to upazila, then district', () {
      final noUnion = ResolvedLocation.resolve(
        LocationScope.nearby,
        const UserLocationProfile(
          upazila: AreaRef(id: 'up1', name: 'Upazila'),
          district: AreaRef(id: 'd1', name: 'District'),
        ),
      );
      expect(noUnion.level, AreaLevel.upazila);
      final onlyDistrict = ResolvedLocation.resolve(
        LocationScope.nearby,
        const UserLocationProfile(district: AreaRef(id: 'd1', name: 'District')),
      );
      expect(onlyDistrict.level, AreaLevel.district);
    });

    test('missing profile data is reported, never silently widened', () {
      expect(ResolvedLocation.resolve(LocationScope.union, null).isMissing, isTrue);
      expect(ResolvedLocation.resolve(LocationScope.nearby, null).isMissing, isTrue);
      expect(ResolvedLocation.resolve(LocationScope.country, null).isMissing, isFalse);
    });

    test('each scope maps to its own level', () {
      expect(
        ResolvedLocation.resolve(LocationScope.upazila, profile).query.level,
        AreaLevel.upazila,
      );
      expect(
        ResolvedLocation.resolve(LocationScope.district, profile).query.areaId,
        'd1',
      );
      expect(
        ResolvedLocation.resolve(LocationScope.country, profile).query.isNationwide,
        isTrue,
      );
    });
  });

  group('HomeFormat', () {
    test('formats Bangladesh time in English and Bangla', () {
      final t = DateTime.utc(2026, 11, 22, 13, 30); // 19:30 BD
      expect(HomeFormat.time(t, bangla: false), '7:30 PM');
      expect(HomeFormat.time(t, bangla: true), 'সন্ধ্যা ৭:৩০');
      expect(HomeFormat.date(t, bangla: false), '22 Nov 2026');
      expect(HomeFormat.date(t, bangla: true), '২২ নভেম্বর ২০২৬');
    });

    test('date uses the Bangladesh day, not the UTC day', () {
      final t = DateTime.utc(2026, 11, 22, 19); // 01:00 on the 23rd in BD
      expect(HomeFormat.date(t, bangla: false), '23 Nov 2026');
    });
  });
}
