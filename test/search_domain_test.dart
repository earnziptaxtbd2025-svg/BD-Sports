import 'package:bd_sports/features/search/domain/search_filters.dart';
import 'package:bd_sports/features/search/domain/search_matcher.dart';
import 'package:bd_sports/features/search/domain/search_models.dart';
import 'package:bd_sports/features/search/domain/search_text.dart';
import 'package:flutter_test/flutter_test.dart';

TournamentSearchItem _t(
  String id,
  String name,
  String status, {
  String? sport,
  String? format,
  num? fee,
  num? prize,
  String? prizeInfo,
  DateTime? start,
  DateTime? end,
  String? village,
  String? ground,
  String? area,
  Map<LocationLevel, String> ids = const {},
}) =>
    TournamentSearchItem(
      id: id,
      name: name,
      statusCode: status,
      sport: sport,
      format: format,
      entryFee: fee,
      prizeTotal: prize,
      prizeInfo: prizeInfo,
      startDate: start,
      endDate: end,
      villageName: village,
      groundName: ground,
      areaName: area,
      locationIds: ids,
    );

final _items = <TournamentSearchItem>[
  _t('1', 'Savar Premier Cup', 'registration_open',
      sport: 'football',
      format: 'knockout',
      fee: 0,
      prize: 50000,
      start: DateTime(2026, 12, 10),
      end: DateTime(2026, 12, 20),
      village: 'Ashulia',
      ground: 'Bir Uttam Field',
      area: 'Savar',
      ids: {LocationLevel.district: 'd1', LocationLevel.upazila: 'u1'}),
  _t('2', 'ঢাকা ক্রিকেট লিগ', 'ongoing',
      sport: 'cricket',
      format: 'league',
      fee: 500,
      prizeInfo: 'Trophy',
      start: DateTime(2026, 11, 1),
      end: DateTime(2026, 11, 30),
      village: 'মিরপুর',
      ids: {LocationLevel.district: 'd2'}),
  _t('3', 'Old Cup', 'completed', sport: 'football'),
  _t('4', 'Draft Cup', 'draft', sport: 'football'),
  _t('5', 'Cup Final Series', 'published',
      sport: 'football',
      format: 'league',
      fee: 100,
      prize: 0,
      start: DateTime(2027, 1, 5)),
];

List<String> _ids(List<TournamentSearchItem> l) => l.map((e) => e.id).toList();

List<String> _run(String q, [SearchFilters f = const SearchFilters()]) =>
    _ids(SearchMatcher.tournaments(_items, q, f));

void main() {
  group('SearchText', () {
    test('normalize trims, collapses spaces and limits length', () {
      expect(SearchText.normalize('  a\n\tb   c '), 'a b c');
      expect(SearchText.normalize(null), '');
      expect(SearchText.normalize('   '), '');
      expect(SearchText.normalize('x' * 100).length, 80);
      expect(SearchText.normalize('  ঢাকা  লিগ '), 'ঢাকা লিগ');
    });

    test('escapeLike makes special characters plain text', () {
      expect(SearchText.escapeLike(r'100%_\'), r'100\%\_\\');
    });

    test('rank order and case insensitivity', () {
      int r(String q, String n, [List<String?> o = const []]) =>
          SearchText.rank(q, name: n, others: o);
      expect(r('cup', 'CUP'), 0);
      expect(r('cu', 'Cup Final'), 1);
      expect(r('fin', 'Cup Final'), 2);
      expect(r('sav', 'Cup', ['Savar']), 3);
      expect(r('var', 'Cup', ['Savar']), 4);
      expect(r('zzz', 'Cup', ['Savar']), SearchText.noMatch);
    });
  });

  group('SearchFilters', () {
    test('tokens depend on category', () {
      final f = const SearchFilters().copyWith(
        sports: {SearchSport.football},
        fee: FeeFilter.free,
        statuses: {StatusGroup.ongoing},
      );
      expect(f.activeCount(SearchCategory.tournaments), 3);
      expect(f.activeCount(SearchCategory.teams), 1);
    });

    test('validation', () {
      const base = SearchFilters();
      expect(
        base
            .copyWith(
              startDate: DateTime(2026, 5, 10),
              endDate: DateTime(2026, 5, 9),
            )
            .validate(SearchCategory.tournaments),
        FilterIssue.dateRange,
      );
      expect(
        base
            .copyWith(startDate: DateTime(2026, 5, 10), endDate: DateTime(2026, 5, 10))
            .validate(SearchCategory.tournaments),
        isNull,
      );
      expect(
        base
            .copyWith(minPrize: 10, maxPrize: 5)
            .validate(SearchCategory.tournaments),
        FilterIssue.prizeRange,
      );
      expect(
        base
            .copyWith(prize: PrizeFilter.notSpecified, minPrize: 5)
            .validate(SearchCategory.tournaments),
        FilterIssue.prizeConflict,
      );
      expect(
        base
            .copyWith(minPrize: 10, maxPrize: 5)
            .validate(SearchCategory.teams),
        isNull,
      );
    });

    test('remove and clear tokens', () {
      var f = const SearchFilters().copyWith(
        sports: {SearchSport.football, SearchSport.cricket},
        minPrize: 5,
        startDate: DateTime(2026, 1, 1),
      );
      f = f.remove(const FilterToken(FilterKind.sport, SearchSport.cricket));
      expect(f.sports, {SearchSport.football});
      f = f.remove(const FilterToken(FilterKind.minPrize));
      expect(f.minPrize, isNull);
      f = f.remove(const FilterToken(FilterKind.startDate));
      expect(f.startDate, isNull);
    });

    test('location keeps the parent-child path', () {
      const div = LocationOption(id: 'a', nameBn: 'ঢাকা', nameEn: 'Dhaka');
      const dis = LocationOption(id: 'b', nameBn: 'গাজীপুর', nameEn: 'Gazipur');
      const upa = LocationOption(id: 'c', nameBn: 'কালীগঞ্জ', nameEn: 'Kaliganj');
      var loc = const LocationFilter()
          .select(LocationLevel.division, div)
          .select(LocationLevel.district, dis)
          .select(LocationLevel.upazila, upa);
      expect(loc.deepest, LocationLevel.upazila);
      loc = loc.select(LocationLevel.district, dis);
      expect(loc[LocationLevel.upazila], isNull);
      loc = loc.clearFrom(LocationLevel.division);
      expect(loc.isEmpty, isTrue);
    });

    test('signature changes with filters', () {
      const a = SearchFilters();
      final b = a.copyWith(fee: FeeFilter.paid);
      expect(a.signature(SearchCategory.tournaments),
          isNot(b.signature(SearchCategory.tournaments)));
      expect(a.signature(SearchCategory.teams),
          b.signature(SearchCategory.teams));
    });
  });

  group('models', () {
    test('damaged rows give null', () {
      expect(TournamentSearchItem.tryParse(null), isNull);
      expect(TournamentSearchItem.tryParse({'id': 'x'}), isNull);
      expect(TeamSearchItem.tryParse({'name': 'x'}), isNull);
      final t = TournamentSearchItem.tryParse({
        'id': 'x',
        'name': ' Cup ',
        'status': 'ongoing',
        'entry_fee': '100',
        'start_date': '2026-12-01',
        'district_id': 'd1',
      })!;
      expect(t.name, 'Cup');
      expect(t.entryFee, 100);
      expect(t.startDate, DateTime(2026, 12, 1));
      expect(t.locationIds[LocationLevel.district], 'd1');
    });
  });

  group('matcher (same rules as SQL)', () {
    test('draft and cancelled are never found', () {
      expect(_run(''), isNot(contains('4')));
    });

    test('search by name, partial text and ranking', () {
      expect(_run('cup'), ['5', '1', '3']);
      expect(_run('sav'), ['1']);
      expect(_run('  CUP  '.trim()), ['5', '1', '3']);
    });

    test('search by village, ground and area', () {
      expect(_run('ashulia'), ['1']);
      expect(_run('uttam'), ['1']);
      expect(_run('savar'), ['1']);
    });

    test('Bangla and English text', () {
      expect(_run('ক্রিকেট'), ['2']);
      expect(_run('মিরপুর'), ['2']);
      expect(_run('premier'), ['1']);
    });

    test('no match gives empty list', () {
      expect(_run('nothing here'), isEmpty);
    });

    test('sport, status, fee, format', () {
      expect(_run('', const SearchFilters(sports: {SearchSport.cricket})), ['2']);
      expect(_run('', const SearchFilters(statuses: {StatusGroup.ongoing})), ['2']);
      expect(_run('', const SearchFilters(statuses: {StatusGroup.upcoming})),
          ['5', '1']);
      expect(_run('', const SearchFilters(statuses: {StatusGroup.completed})),
          ['3']);
      expect(_run('', const SearchFilters(fee: FeeFilter.free)), ['1']);
      expect(_run('', const SearchFilters(fee: FeeFilter.paid)), ['5', '2']);
      expect(
          _run('', const SearchFilters(formats: {TournamentFormat.league})),
          ['5', '2']);
    });

    test('prize filters', () {
      expect(_run('', const SearchFilters(prize: PrizeFilter.available)),
          ['1', '2']);
      expect(_run('', const SearchFilters(prize: PrizeFilter.notSpecified)),
          ['5', '3']);
      expect(_run('', const SearchFilters(minPrize: 1000)), ['1']);
      expect(_run('', const SearchFilters(maxPrize: 60000)), ['5', '1']);
    });

    test('date range overlap and missing dates', () {
      final f = SearchFilters(
        startDate: DateTime(2026, 12, 1),
        endDate: DateTime(2026, 12, 31),
      );
      expect(_run('', f), ['1']);
    });

    test('location follows the parent-child ids', () {
      const d1 = LocationOption(id: 'd1', nameBn: 'ক', nameEn: 'A');
      const u2 = LocationOption(id: 'u2', nameBn: 'খ', nameEn: 'B');
      final district = const SearchFilters().copyWith(
        location: const LocationFilter().select(LocationLevel.district, d1),
      );
      expect(_run('', district), ['1']);
      final wrong = const SearchFilters().copyWith(
        location: const LocationFilter()
            .select(LocationLevel.district, d1)
            .select(LocationLevel.upazila, u2),
      );
      expect(_run('', wrong), isEmpty);
    });

    test('several filters together', () {
      const f = SearchFilters(
        sports: {SearchSport.football},
        fee: FeeFilter.free,
        statuses: {StatusGroup.upcoming},
      );
      expect(_run('cup', f), ['1']);
    });

    test('duplicates are removed', () {
      final doubled = [..._items, ..._items];
      expect(
        _ids(SearchMatcher.tournaments(doubled, 'cup', const SearchFilters())),
        ['5', '1', '3'],
      );
    });

    test('teams: name, village, sport and location', () {
      const teams = [
        TeamSearchItem(
          id: 't1',
          name: 'Savar United',
          sport: 'football',
          villageName: 'Ashulia',
          locationIds: {LocationLevel.district: 'd1'},
        ),
        TeamSearchItem(id: 't2', name: 'মিরপুর স্টার', sport: 'cricket'),
      ];
      List<String> run(String q, [SearchFilters f = const SearchFilters()]) =>
          SearchMatcher.teams(teams, q, f).map((e) => e.id).toList();
      expect(run('united'), ['t1']);
      expect(run('ashulia'), ['t1']);
      expect(run('মিরপুর'), ['t2']);
      expect(run('', const SearchFilters(sports: {SearchSport.cricket})), ['t2']);
      expect(
        run(
          '',
          const SearchFilters().copyWith(
            location: const LocationFilter().select(
              LocationLevel.district,
              const LocationOption(id: 'd1', nameBn: 'ক', nameEn: 'A'),
            ),
          ),
        ),
        ['t1'],
      );
    });
  });
}
