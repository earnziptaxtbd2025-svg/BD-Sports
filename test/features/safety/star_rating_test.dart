import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../lib/features/safety/safety.dart';
import 'test_helpers.dart';

void main() {
  group('StarRating', () {
    testWidgets('selects 1–5 stars and shows the label', (tester) async {
      int? got;
      await tester.pumpWidget(wrap(StarRating(value: 0, onChanged: (v) => got = v)));
      await tester.tap(find.byKey(const Key('star-4')));
      await tester.pump();
      expect(got, 4);
    });

    testWidgets('shows the Bangla label of the current value', (tester) async {
      await tester.pumpWidget(wrap(StarRating(value: 4, onChanged: (_) {})));
      expect(find.text('4 স্টার — ভালো'), findsOneWidget);
    });

    testWidgets('supports keyboard arrows and clamps at 5', (tester) async {
      final calls = <int>[];
      await tester.pumpWidget(wrap(StarRating(value: 5, onChanged: calls.add)));
      final el = tester.element(find.byKey(const Key('star-5')));
      Focus.of(el).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(calls, <int>[5]);
    });

    testWidgets('arrow left moves one star down', (tester) async {
      final calls = <int>[];
      await tester.pumpWidget(wrap(StarRating(value: 3, onChanged: calls.add)));
      final el = tester.element(find.byKey(const Key('star-3')));
      Focus.of(el).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(calls, <int>[2]);
    });

    testWidgets('is read-only without onChanged', (tester) async {
      await tester.pumpWidget(wrap(const StarRating(value: 3)));
      expect(find.byKey(const Key('star-1')), findsNothing);
    });
  });

  group('RatingSummaryCard', () {
    testWidgets('computes percentages from real counts', (tester) async {
      await tester.pumpWidget(wrap(const RatingSummaryCard(
        s: RatingSummary(
          total: 4,
          average: 4.5,
          counts: <int, int>{5: 3, 4: 1, 3: 0, 2: 0, 1: 0},
        ),
      )));
      expect(tester.widget<Text>(find.byKey(const Key('avg'))).data, '4.5');
      expect(find.text('3 (75%)'), findsOneWidget);
      expect(find.text('1 (25%)'), findsOneWidget);
    });

    testWidgets('shows empty state with zero reviews', (tester) async {
      await tester.pumpWidget(wrap(const RatingSummaryCard(
        s: RatingSummary(
          total: 0,
          average: 0,
          counts: <int, int>{5: 0, 4: 0, 3: 0, 2: 0, 1: 0},
        ),
      )));
      expect(find.text('এখনো রেটিং নেই।'), findsOneWidget);
    });
  });
}
