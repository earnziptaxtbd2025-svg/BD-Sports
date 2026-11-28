import 'dart:typed_data';

import 'package:bd_sports/core/auth/division.dart';
import 'package:bd_sports/core/l10n/strings_bn.dart';
import 'package:bd_sports/core/l10n/strings_en.dart';
import 'package:bd_sports/core/location/area_location.dart';
import 'package:bd_sports/core/security/validation_issue.dart';
import 'package:bd_sports/core/tournament/tournament.dart';
import 'package:bd_sports/core/tournament/tournament_dates.dart';
import 'package:bd_sports/core/tournament/tournament_draft.dart';
import 'package:bd_sports/core/tournament/tournament_enums.dart';
import 'package:bd_sports/core/tournament/tournament_repository.dart';
import 'package:bd_sports/core/tournament/tournament_row.dart';
import 'package:bd_sports/core/tournament/tournament_validators.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final RegExp _banglaLetters = RegExp(r'[\u0980-\u09FF]');

TournamentDraft _filledDraft() {
  return TournamentDraft()
    ..name = '  Rangpur   Cup 2026 '
    ..startDate = DateTime.utc(2026, 12, 10, 12)
    ..endDate = DateTime.utc(2026, 12, 20, 12)
    ..rules = 'Eleven players. Fair play.'
    ..area = const AreaLocation(division: Division.rangpur)
    ..organizerName = 'Rakib Islam'
    ..contactPhone = '01712345678'
    ..entryFee = 500
    ..championPrize = 50000;
}

void main() {
  group('dates', () {
    test('a day is kept as 12:00 UTC and written as yyyy-mm-dd', () {
      final day = TournamentDates.dateOnly(DateTime(2026, 12, 5, 23, 59));
      expect(day, DateTime.utc(2026, 12, 5, 12));
      expect(TournamentDates.toText(day), '2026-12-05');
      expect(TournamentDates.fromText('2026-12-05'), day);
    });

    test('wrong texts are not dates', () {
      expect(TournamentDates.fromText('2026-02-31'), isNull);
      expect(TournamentDates.fromText('2026-13-01'), isNull);
      expect(TournamentDates.fromText('12/05/2026'), isNull);
      expect(TournamentDates.fromText(null), isNull);
    });

    test('today follows Bangladesh time', () {
      // 20:00 UTC on 4 December is already 5 December in Bangladesh.
      final now = DateTime.utc(2026, 12, 4, 20);
      expect(TournamentDates.today(now), DateTime.utc(2026, 12, 5, 12));
    });
  });

  group('validators', () {
    final today = DateTime.utc(2026, 12, 1, 12);

    test('dates', () {
      expect(TournamentValidators.startDate(null, today: today), ValidationIssue.dateRequired);
      expect(
        TournamentValidators.startDate(DateTime.utc(2026, 11, 30, 12), today: today),
        ValidationIssue.startInPast,
      );
      expect(TournamentValidators.startDate(today, today: today), isNull);
      final start = DateTime.utc(2026, 12, 10, 12);
      expect(
        TournamentValidators.endDate(DateTime.utc(2026, 12, 9, 12), start: start),
        ValidationIssue.endBeforeStart,
      );
      expect(TournamentValidators.endDate(start, start: start), isNull);
    });

    test('registration deadline is optional but must fit', () {
      final start = DateTime.utc(2026, 12, 10, 12);
      expect(TournamentValidators.registrationDeadline(null, start: start, today: today), isNull);
      expect(
        TournamentValidators.registrationDeadline(
          DateTime.utc(2026, 12, 11, 12),
          start: start,
          today: today,
        ),
        ValidationIssue.deadlineInvalid,
      );
      expect(
        TournamentValidators.registrationDeadline(
          DateTime.utc(2026, 12, 5, 12),
          start: start,
          today: today,
        ),
        isNull,
      );
    });

    test('rules, ages, amounts and squad', () {
      expect(TournamentValidators.rules('short'), ValidationIssue.rulesTooShort);
      expect(TournamentValidators.rules('Eleven players a side.'), isNull);
      expect(TournamentValidators.rules('a' * 1001), ValidationIssue.rulesTooLong);

      expect(TournamentValidators.optionalAge(''), isNull);
      expect(TournamentValidators.optionalAge('2'), ValidationIssue.ageInvalid);
      expect(TournamentValidators.optionalAge('81'), ValidationIssue.ageInvalid);
      expect(TournamentValidators.readAge('১৮'), 18);
      expect(TournamentValidators.ageRange(20, 18), ValidationIssue.ageRangeInvalid);
      expect(TournamentValidators.ageRange(null, 18), isNull);

      expect(TournamentValidators.optionalAmount(''), isNull);
      expect(TournamentValidators.optionalAmount('50,000'), isNull);
      expect(TournamentValidators.optionalAmount('abc'), ValidationIssue.amountInvalid);
      expect(TournamentValidators.readAmount(''), isNull);
      expect(TournamentValidators.readAmount('1,00,000'), 100000);

      expect(TournamentValidators.squadRange(7, 15), isNull);
      expect(TournamentValidators.squadRange(8, 7), ValidationIssue.squadRangeInvalid);
      expect(TournamentValidators.squadRange(7, 31), ValidationIssue.squadRangeInvalid);
    });

    test('the place needs at least a division', () {
      expect(TournamentValidators.area(null), ValidationIssue.locationRequired);
      expect(
        TournamentValidators.area(const AreaLocation(division: Division.sylhet)),
        isNull,
      );
    });
  });

  group('the draft', () {
    test('changing the sport resets what belongs to one sport', () {
      final draft = TournamentDraft()..awards = <TournamentAward>{TournamentAward.topScorer};
      draft.changeSport(TournamentSport.cricket);
      expect(draft.awards, isEmpty);
      expect(draft.minPlayers, 11);
      expect(draft.overs, 20);
      draft.changeCricketFormat(CricketFormat.odi);
      expect(draft.overs, 50);
      draft.changeSport(TournamentSport.football);
      expect(draft.minPlayers, 7);
    });

    test('a football tournament keeps no cricket values', () {
      final t = _filledDraft().toTournament(
        id: 'k7m2xq9d',
        organizerId: 'u1',
        status: TournamentStatus.pendingApproval,
        createdAt: DateTime.utc(2026, 11, 22),
      );
      expect(t.name, 'Rangpur Cup 2026');
      expect(t.cricketFormat, isNull);
      expect(t.overs, isNull);
      expect(t.matchMinutes, 40);
      expect(t.contactPhone, '+8801712345678');
      expect(t.isFree, isFalse);
    });

    test('a cricket tournament keeps overs and no match minutes', () {
      final draft = _filledDraft()..changeSport(TournamentSport.cricket);
      draft.awards = <TournamentAward>{TournamentAward.topBatsman, TournamentAward.topScorer};
      final t = draft.toTournament(
        id: 'k7m2xq9d',
        organizerId: 'u1',
        status: TournamentStatus.draft,
        createdAt: DateTime.utc(2026, 11, 22),
      );
      expect(t.cricketFormat, CricketFormat.t20);
      expect(t.overs, 20);
      expect(t.matchMinutes, isNull);
      // A football award is dropped for a cricket tournament.
      expect(t.awards, <TournamentAward>{TournamentAward.topBatsman});
    });

    test('the team entry choice is kept', () {
      final draft = _filledDraft()..entryMode = TeamEntryMode.captainOnly;
      final t = draft.toTournament(
        id: 'k7m2xq9d',
        organizerId: 'u1',
        status: TournamentStatus.draft,
        createdAt: DateTime.utc(2026, 11, 22),
      );
      expect(t.entryMode, TeamEntryMode.captainOnly);
      expect(Tournament.fromJson(t.toJson())!.entryMode, TeamEntryMode.captainOnly);
    });
  });

  group('saved data', () {
    test('a tournament survives writing and reading', () {
      final draft = _filledDraft()
        ..registrationDeadline = DateTime.utc(2026, 12, 5, 12)
        ..awards = <TournamentAward>{TournamentAward.bestGoalkeeper}
        ..minAge = 15
        ..maxAge = 25
        ..poster = Uint8List.fromList(<int>[1, 2, 3]);
      final t = draft.toTournament(
        id: 'k7m2xq9d',
        organizerId: 'u1',
        status: TournamentStatus.pendingApproval,
        createdAt: DateTime.utc(2026, 11, 22, 8),
      );
      final back = Tournament.fromJson(t.toJson())!;
      expect(back.toJson(), t.toJson());
      expect(back.registrationDeadline, DateTime.utc(2026, 12, 5, 12));
      expect(back.area?.division, Division.rangpur);
      expect(back.photos, <TournamentPhotoKind>{TournamentPhotoKind.poster});
    });

    test('damaged data gives null, not a crash', () {
      expect(Tournament.fromJson(null), isNull);
      expect(Tournament.fromJson(<String, Object?>{'id': 'x'}), isNull);
      expect(Tournament.fromJson('text'), isNull);
    });

    test('the database row uses underscores and the signed-in person', () {
      final t = _filledDraft().toTournament(
        id: 'k7m2xq9d',
        organizerId: 'someone-else',
        status: TournamentStatus.pendingApproval,
        createdAt: DateTime.utc(2026, 11, 22),
      );
      final row = tournamentRow(t, 'real-user');
      expect(row['organizer_id'], 'real-user');
      expect(row['status'], 'pending_approval');
      expect(row['format'], 'knockout');
      expect(row['entry_mode'], 'full_squad');
      expect(row['start_date'], '2026-12-10');
      expect(row['division'], 'rangpur');
    });
  });

  group('the phone repository', () {
    late SharedPreferences prefs;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      prefs = await SharedPreferences.getInstance();
    });

    Tournament make(String id, String organizer, DateTime created) {
      return _filledDraft().toTournament(
        id: id,
        organizerId: organizer,
        status: TournamentStatus.draft,
        createdAt: created,
      );
    }

    test('saves, finds, lists newest first and keeps pictures', () async {
      final repo = LocalTournamentRepository(prefs);
      await repo.save(make('aaaaaaaa', 'u1', DateTime.utc(2026, 11, 1)));
      await repo.save(
        make('bbbbbbbb', 'u1', DateTime.utc(2026, 11, 2)),
        photos: <TournamentPhotoKind, Uint8List>{
          TournamentPhotoKind.poster: Uint8List.fromList(<int>[9, 8, 7]),
        },
      );
      await repo.save(make('cccccccc', 'u2', DateTime.utc(2026, 11, 3)));

      expect(repo.byId('aaaaaaaa')?.name, 'Rangpur Cup 2026');
      expect(repo.byId('zzzzzzzz'), isNull);
      expect(
        repo.listByOrganizer('u1').map((t) => t.id).toList(),
        <String>['bbbbbbbb', 'aaaaaaaa'],
      );
      expect(repo.photo('bbbbbbbb', TournamentPhotoKind.poster), <int>[9, 8, 7]);
      expect(repo.photo('aaaaaaaa', TournamentPhotoKind.poster), isNull);
    });

    test('saving the same id again replaces it and lists it once', () async {
      final repo = LocalTournamentRepository(prefs);
      await repo.save(make('aaaaaaaa', 'u1', DateTime.utc(2026, 11, 1)));
      await repo.save(
        make('aaaaaaaa', 'u1', DateTime.utc(2026, 11, 1)).copyWith(
          status: TournamentStatus.pendingApproval,
        ),
      );
      final list = repo.listByOrganizer('u1');
      expect(list, hasLength(1));
      expect(list.single.status, TournamentStatus.pendingApproval);
    });
  });

  group('texts in both languages', () {
    const en = EnglishStrings();
    const bn = BanglaStrings();

    test('every format, award and status has a name', () {
      for (final value in TournamentFormat.values) {
        expect(en.tcFormatName(value).trim(), isNotEmpty, reason: value.name);
        expect(_banglaLetters.hasMatch(bn.tcFormatName(value)), isTrue, reason: value.name);
      }
      for (final value in TournamentAward.values) {
        expect(en.tcAward(value).trim(), isNotEmpty, reason: value.name);
        expect(_banglaLetters.hasMatch(bn.tcAward(value)), isTrue, reason: value.name);
      }
      for (final value in TournamentStatus.values) {
        expect(en.tnStatus(value).trim(), isNotEmpty, reason: value.name);
        expect(_banglaLetters.hasMatch(bn.tnStatus(value)), isTrue, reason: value.name);
      }
    });

    test('Bangla numbers and plurals read well', () {
      expect(bn.tnTeamsCount(16), '১৬টি দল');
      expect(en.tnTeamsCount(1), '1 team');
      expect(en.tnTeamsCount(16), '16 teams');
      expect(bn.tcMinutes(40), '৪০ মিনিট');
      expect(en.tnAgeRange(null, 18), 'Up to age 18');
      expect(en.tnAgeRange(null, null), 'Open to all ages');
    });
  });
}
