import 'package:bd_sports_cricket_points_table/engine/nrr.dart';
import 'package:bd_sports_cricket_points_table/engine/overs.dart';
import 'package:bd_sports_cricket_points_table/engine/points.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('TEST 5 — overs conversion: 19.4 overs = 118 balls (not decimal)', () {
    expect(oversToBalls('19.4'), 118);
    expect(oversToBalls(19.4), 118);
    expect(oversToBalls('20'), 120);
    expect(oversToBalls('0.5'), 5);
    expect(ballsToOvers(118), '19.4');
    expect(() => oversToBalls('19.6'), throwsA(isA<RangeError>()));
    expect(() => oversToBalls('abc'), throwsA(isA<RangeError>()));
    expect(oversToBalls('9.4', 6), 58);
  });

  test('NRR formula uses exact balls and rounds only for display', () {
    expect(
        nrrFromTotals(
            runsScored: 160, ballsFaced: 120, runsConceded: 150, ballsBowled: 120),
        0.5);
    final v = nrrFromTotals(
        runsScored: 150, ballsFaced: 118, runsConceded: 140, ballsBowled: 120);
    expect((v - (150 * 6 / 118 - 7)).abs() < 1e-12, isTrue);
    expect(
        nrrFromTotals(
            runsScored: 0, ballsFaced: 0, runsConceded: 0, ballsBowled: 0),
        0);
  });

  test('NRR display format: sign, 3 decimals, no -0.000', () {
    expect(formatNrr(1.25), '+1.250');
    expect(formatNrr(0.875), '+0.875');
    expect(formatNrr(0), '0.000');
    expect(formatNrr(-0.625), '-0.625');
    expect(formatNrr(-0.0001), '0.000');
  });

  test('points: defaults only when tournament config is unset; tournament rules win',
      () {
    expect(resolvePoints(),
        const PointsRules(win: 2, loss: 0, noResult: 1, tie: 1));
    final r = resolvePoints(win: 4, loss: 0, noResult: 2, tie: 2);
    expect(calcPoints(w: 2, l: 1, a: 1, t: 1, rules: r), 2 * 4 + 2 + 2);
    expect(() => resolvePoints(win: -1), throwsA(isA<RangeError>()));
  });
}
