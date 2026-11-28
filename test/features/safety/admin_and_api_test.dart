import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../../lib/features/safety/api.dart';
import '../../../lib/features/safety/safety.dart';
import 'test_helpers.dart';

Map<String, dynamic> _row() => {
      'id': '1', 'reference_id': 'RPT-2026-000001', 'target_type': 'tournament', 'target_id': 't',
      'category_key': 'fake_tournament', 'priority': 'high', 'status': 'pending',
      'created_at': DateTime.now().toIso8601String(), 'assigned_to': null, 'version': 1,
      'reporter_id': 'u', 'reporter_name': 'Rakib', 'target_label': 'Dhaka Cup', 'needs_attention': true,
    };

Map<String, dynamic> _detail() => {
      'report': {
        'id': '1', 'reference_id': 'RPT-2026-000001', 'reporter_id': 'u',
        'created_at': DateTime.now().toIso8601String(), 'target_type': 'tournament', 'target_id': 't',
        'category_key': 'fake_tournament', 'status': 'pending', 'priority': 'high',
        'description': 'বিবরণ এখানে', 'decision_reason': null, 'resolution_note': null,
        'assigned_to': null, 'version': 1, 'target_snapshot': {'name': 'Dhaka Cup'},
      },
      'reporter': {'id': 'u', 'name': 'Rakib'},
      'target_current': {'id': 't', 'name': 'Dhaka Cup', 'organizer_id': 'o', 'organizer_name': 'Org'},
      'distinct_reporters': 1, 'history': [], 'notes': [],
    };

void main() {
  group('SafetyApi error mapping', () {
    test('maps SAFETY_ codes to Bangla messages', () async {
      final api = SafetyApi(rpc: (fn, args) async => throw PostgrestException(message: 'SAFETY_DUPLICATE_REPORT'));
      await expectLater(
        api.eligibility('t'),
        throwsA(isA<SafetyError>()
            .having((e) => e.code, 'code', 'DUPLICATE_REPORT')
            .having((e) => e.message, 'message', kSafetyMessages['DUPLICATE_REPORT'])),
      );
    });

    test('network failure becomes NETWORK', () async {
      final api = SafetyApi(rpc: (fn, args) async => throw Exception('SocketException: Failed host lookup'));
      await expectLater(api.eligibility('t'), throwsA(isA<SafetyError>().having((e) => e.code, 'code', 'NETWORK')));
    });

    test('unknown failure becomes SERVER_ERROR', () async {
      final api = SafetyApi(rpc: (fn, args) async => throw Exception('boom'));
      await expectLater(api.eligibility('t'), throwsA(isA<SafetyError>().having((e) => e.code, 'code', 'SERVER_ERROR')));
    });

    test('parses rating summary', () async {
      final api = SafetyApi(rpc: (fn, args) async => {'total': 4, 'average': 4.5, 'counts': {'5': 3, '4': 1, '3': 0, '2': 0, '1': 0}});
      final s = await api.ratingSummary('t');
      expect(s.total, 4);
      expect(s.average, 4.5);
      expect(s.countFor(5), 3);
    });
  });

  group('AdminReportsPage', () {
    testWidgets('shows the empty state', (tester) async {
      final rpc = FakeRpc({
        'admin_report_summary': (_) => emptySummaryJson(),
        'admin_list_reports': (_) => {'total': 0, 'items': []},
        'list_report_categories': (_) => [],
      });
      await tester.pumpWidget(MaterialApp(home: AdminReportsPage(api: SafetyApi(rpc: rpc.call))));
      await tester.pumpAndSettle();
      expect(find.text('কোনো রিপোর্ট নেই।'), findsOneWidget);
    });

    testWidgets('shows an error state with retry', (tester) async {
      final rpc = FakeRpc({
        'admin_report_summary': (_) => throw Exception('x'),
        'admin_list_reports': (_) => throw Exception('x'),
        'list_report_categories': (_) => [],
      });
      await tester.pumpWidget(MaterialApp(home: AdminReportsPage(api: SafetyApi(rpc: rpc.call))));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('error-banner')), findsOneWidget);
      expect(find.text('আবার চেষ্টা করুন'), findsOneWidget);
    });

    testWidgets('renders rows, opens detail and moves report to under_review', (tester) async {
      final rpc = FakeRpc({
        'admin_report_summary': (_) => {...emptySummaryJson(), 'total': 1, 'pending': 1},
        'admin_list_reports': (_) => {'total': 1, 'items': [_row()]},
        'list_report_categories': (_) => [],
        'admin_get_report': (_) => _detail(),
        'admin_set_report_status': (_) => {'id': '1', 'status': 'under_review', 'version': 2},
      });
      await tester.pumpWidget(MaterialApp(home: AdminReportsPage(api: SafetyApi(rpc: rpc.call))));
      await tester.pumpAndSettle();
      expect(find.text('RPT-2026-000001'), findsOneWidget);
      expect(find.text('⚠ নজর দরকার'), findsOneWidget);
      expect(find.textContaining('Dhaka Cup'), findsOneWidget);

      await tester.tap(find.byKey(const Key('row-1')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.byKey(const Key('to-under-review')), 300);
      await tester.tap(find.byKey(const Key('to-under-review')));
      await tester.pumpAndSettle();
      final args = rpc.callsTo('admin_set_report_status').single.args;
      expect(args['p_new_status'], 'under_review');
      expect(args['p_expected_version'], 1);
      expect(args['p_report_id'], '1');
    });
  });

  group('AdminReviewsPage', () {
    testWidgets('shows empty state and passes the rating filter to the API', (tester) async {
      final rpc = FakeRpc({'admin_list_reviews': (_) => {'total': 0, 'items': []}});
      await tester.pumpWidget(MaterialApp(home: AdminReviewsPage(api: SafetyApi(rpc: rpc.call))));
      await tester.pumpAndSettle();
      expect(find.text('কোনো রিভিউ নেই।'), findsOneWidget);
      await tester.tap(find.byKey(const Key('rv-rating')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 স্টার').last);
      await tester.pumpAndSettle();
      expect(rpc.callsTo('admin_list_reviews').last.args['p_rating'], 1);
    });

    testWidgets('hides a visible review with a category and reason', (tester) async {
      final rpc = FakeRpc({
        'admin_list_reviews': (_) => {
              'total': 1,
              'items': [
                {'id': 'r1', 'tournament_id': 't', 'user_id': 'u', 'rating': 1, 'title': null,
                 'review_text': 'বাজে রিভিউ', 'status': 'visible',
                 'created_at': DateTime.now().toIso8601String(), 'report_count': 2}
              ]
            },
        'admin_hide_review': (_) => null,
      });
      await tester.pumpWidget(MaterialApp(home: AdminReviewsPage(api: SafetyApi(rpc: rpc.call))));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('hide-r1')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('hide-reason')));
      await tester.enterText(find.byKey(const Key('hide-reason')), 'এটি স্প্যাম বিজ্ঞাপন, তাই হাইড করা হলো।');
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('hide-confirm')));
      await tester.tap(find.byKey(const Key('hide-confirm')));
      await tester.pumpAndSettle();
      final args = rpc.callsTo('admin_hide_review').single.args;
      expect(args['p_review'], 'r1');
      expect(args['p_reason_category'], 'spam');
    });
  });

  group('MyReportsPage', () {
    testWidgets('shows neutral status label', (tester) async {
      final rpc = FakeRpc({
        'my_reports': (_) => {
              'total': 1,
              'items': [
                {'reference_id': 'RPT-2026-000001', 'target_type': 'tournament', 'category_key': 'fake_tournament',
                 'created_at': DateTime.now().toIso8601String(), 'status': 'under_review'}
              ]
            },
      });
      await tester.pumpWidget(MaterialApp(home: MyReportsPage(api: SafetyApi(rpc: rpc.call))));
      await tester.pumpAndSettle();
      expect(find.text('পর্যালোচনা চলছে'), findsOneWidget);
    });
  });
}
