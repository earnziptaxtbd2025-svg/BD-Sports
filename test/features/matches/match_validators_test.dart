import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bd_sports/features/matches/domain/match_models.dart';
import 'package:bd_sports/features/matches/domain/match_validators.dart';

MatchResult fb(int h, int a, {String? w, bool draw = false}) => MatchResult(
    matchId: 'm', sport: MatchSport.football, homeScore: h, awayScore: a,
    winnerTeamId: w, isDraw: draw);

MatchResult cr(int h, int a,
        {String? w, bool draw = false, int? hw, int? aw, double? ho, double? ao}) =>
    MatchResult(matchId: 'm', sport: MatchSport.cricket, homeScore: h, awayScore: a,
        winnerTeamId: w, isDraw: draw, homeWickets: hw, awayWickets: aw, homeOvers: ho, awayOvers: ao);

void main() {
  group('match number', () {
    test('first number is 1', () => expect(MatchValidators.nextMatchNumber([]), 1));
    test('next is max + 1 even with gaps',
        () => expect(MatchValidators.nextMatchNumber([1, 2, 7]), 8));
    test('formats with 3 digits', () => expect(MatchValidators.formatMatchNumber(4), '004'));
  });

  group('teams', () {
    final ok = {'a', 'b', 'c'};
    test('valid pair', () => expect(MatchValidators.teams(homeId: 'a', awayId: 'b', approvedIds: ok), isEmpty));
    test('same team rejected', () => expect(MatchValidators.teams(homeId: 'a', awayId: 'a', approvedIds: ok), contains(MatchError.sameTeam)));
    test('unapproved team rejected', () => expect(MatchValidators.teams(homeId: 'a', awayId: 'z', approvedIds: ok), contains(MatchError.teamNotApproved)));
    test('missing team rejected for manual', () => expect(MatchValidators.teams(homeId: 'a', approvedIds: ok), contains(MatchError.teamRequired)));
    test('placeholder allowed for fixtures', () => expect(MatchValidators.teams(homeId: 'a', approvedIds: ok, allowPlaceholders: true), isEmpty));
  });

  group('schedule', () {
    test('required date/time', () {
      final v = MatchValidators.schedule(required: true);
      expect(v.errors, containsAll([MatchError.invalidDate, MatchError.invalidTime]));
    });
    test('end must be after start', () {
      final v = MatchValidators.schedule(date: DateTime(2026, 12, 15),
          start: const TimeOfDay(hour: 15, minute: 30), end: const TimeOfDay(hour: 15, minute: 30));
      expect(v.errors, contains(MatchError.endBeforeStart));
    });
    test('valid schedule', () {
      final v = MatchValidators.schedule(date: DateTime(2026, 12, 15),
          start: const TimeOfDay(hour: 15, minute: 30), end: const TimeOfDay(hour: 17, minute: 0));
      expect(v.ok, isTrue);
    });
    test('warnings outside tournament range and when closed', () {
      final v = MatchValidators.schedule(
          date: DateTime(2026, 12, 1), start: const TimeOfDay(hour: 9, minute: 0),
          tournamentStart: DateTime(2026, 12, 10), tournamentEnd: DateTime(2026, 12, 20),
          tournamentClosed: true);
      expect(v.ok, isTrue);
      expect(v.warnings, containsAll([MatchWarning.beforeTournamentStart, MatchWarning.tournamentClosed]));
      final late = MatchValidators.schedule(date: DateTime(2026, 12, 25),
          tournamentStart: DateTime(2026, 12, 10), tournamentEnd: DateTime(2026, 12, 20));
      expect(late.warnings, contains(MatchWarning.afterTournamentEnd));
    });
  });

  group('venue / map', () {
    test('valid coordinates', () => expect(MatchValidators.venue(latitude: 23.8, longitude: 90.4), isEmpty));
    test('latitude out of range', () => expect(MatchValidators.venue(latitude: 91, longitude: 90), contains(MatchError.invalidCoordinates)));
    test('longitude out of range', () => expect(MatchValidators.venue(latitude: 10, longitude: 181), contains(MatchError.invalidCoordinates)));
    test('only one coordinate', () => expect(MatchValidators.venue(latitude: 10), contains(MatchError.invalidCoordinates)));
    test('NaN rejected', () => expect(MatchValidators.venue(latitude: double.nan, longitude: 1), contains(MatchError.invalidCoordinates)));
    test('https url ok', () => expect(MatchValidators.venue(mapUrl: 'https://maps.google.com/?q=1,2'), isEmpty));
    test('unsafe schemes rejected', () {
      for (final u in ['javascript:alert(1)', 'file:///etc/passwd', 'intent://x', 'ftp://a.b', 'not a url', 'https://']) {
        expect(MatchValidators.venue(mapUrl: u), contains(MatchError.invalidMapUrl), reason: u);
      }
    });
  });

  group('status transitions', () {
    test('scheduled -> ongoing/completed/cancelled allowed', () {
      for (final s in [MatchStatus.ongoing, MatchStatus.completed, MatchStatus.cancelled]) {
        expect(MatchStatus.scheduled.canMoveTo(s), isTrue);
      }
    });
    test('completed is final', () => expect(MatchStatus.values.any(MatchStatus.completed.canMoveTo), isFalse));
    test('cancelled can be reinstated only', () {
      expect(MatchStatus.cancelled.canMoveTo(MatchStatus.scheduled), isTrue);
      expect(MatchStatus.cancelled.canMoveTo(MatchStatus.completed), isFalse);
    });
    test('completing needs a result', () {
      expect(MatchValidators.statusChange(MatchStatus.ongoing, MatchStatus.completed, hasResult: false),
          contains(MatchError.resultRequired));
      expect(MatchValidators.statusChange(MatchStatus.ongoing, MatchStatus.completed, hasResult: true), isEmpty);
    });
  });

  group('football result', () {
    test('home win', () => expect(MatchValidators.footballResult(fb(2, 1, w: 'h'), homeId: 'h', awayId: 'a'), isEmpty));
    test('draw', () => expect(MatchValidators.footballResult(fb(1, 1, draw: true), homeId: 'h', awayId: 'a'), isEmpty));
    test('negative score', () => expect(MatchValidators.footballResult(fb(-1, 0, w: 'a'), homeId: 'h', awayId: 'a'), contains(MatchError.invalidScore)));
    test('draw with winner', () => expect(MatchValidators.footballResult(fb(1, 1, w: 'h', draw: true), homeId: 'h', awayId: 'a'), contains(MatchError.drawWithWinner)));
    test('missing winner', () => expect(MatchValidators.footballResult(fb(2, 1), homeId: 'h', awayId: 'a'), contains(MatchError.missingWinner)));
    test('winner not a participant', () => expect(MatchValidators.footballResult(fb(2, 1, w: 'x'), homeId: 'h', awayId: 'a'), contains(MatchError.winnerNotParticipant)));
    test('winner contradicts score', () => expect(MatchValidators.footballResult(fb(2, 1, w: 'a'), homeId: 'h', awayId: 'a'), contains(MatchError.winnerMismatch)));
    test('draw flagged but scores differ', () => expect(MatchValidators.footballResult(fb(2, 1, draw: true), homeId: 'h', awayId: 'a'), contains(MatchError.winnerMismatch)));
    test('outcome helper', () {
      expect(MatchValidators.footballOutcome(2, 1, 'h', 'a').winnerId, 'h');
      expect(MatchValidators.footballOutcome(1, 1, 'h', 'a').isDraw, isTrue);
    });
  });

  group('cricket result', () {
    test('valid', () => expect(MatchValidators.cricketResult(cr(145, 146, w: 'a', hw: 7, aw: 5, ho: 20, ao: 19.4), homeId: 'h', awayId: 'a'), isEmpty));
    test('wickets > 10', () => expect(MatchValidators.cricketResult(cr(1, 2, w: 'a', hw: 11), homeId: 'h', awayId: 'a'), contains(MatchError.invalidWickets)));
    test('overs 19.7 invalid', () => expect(MatchValidators.cricketResult(cr(1, 2, w: 'a', ho: 19.7), homeId: 'h', awayId: 'a'), contains(MatchError.invalidOvers)));
    test('overs 19.5 valid', () => expect(MatchValidators.validOvers(19.5), isTrue));
    test('tie has no winner', () => expect(MatchValidators.cricketResult(cr(120, 120, draw: true), homeId: 'h', awayId: 'a'), isEmpty));
    test('tie with winner rejected', () => expect(MatchValidators.cricketResult(cr(120, 120, w: 'h', draw: true), homeId: 'h', awayId: 'a'), contains(MatchError.drawWithWinner)));
  });

  group('report', () {
    test('valid', () => expect(MatchValidators.report('Final', 'Team A won'), isEmpty));
    test('empty title', () => expect(MatchValidators.report(' ', 'x'), contains(MatchError.invalidReport)));
    test('empty summary', () => expect(MatchValidators.report('t', ''), contains(MatchError.invalidReport)));
    test('too long title', () => expect(MatchValidators.report('a' * 121, 'x'), contains(MatchError.invalidReport)));
  });
}
