import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../../lib/features/safety/api.dart';
import '../../../lib/features/safety/safety.dart';
import 'test_helpers.dart';

const _cat = <String, dynamic>{
  'target_type': 'tournament',
  'key': 'fake_tournament',
  'label_en': 'Fake',
  'label_bn': 'ভুয়া টুর্নামেন্ট',
  'default_priority': 'high',
  'description_required': true,
};

Widget _dialog(SafetyApi api) => MaterialApp(
      home: Scaffold(
        body: ReportDialog(
          targetType: ReportTargetType.tournament,
          targetId: 't1',
          api: api,
          newIdempotencyKey: () => 'idem-1',
          onClose: () {},
        ),
      ),
    );

void main() {
  group('ReportDialog', () {
    testWidgets('blocks submit until category and 20+ chars are given', (tester) async {
      final rpc = FakeRpc({'list_report_categories': (_) => [_cat]});
      await tester.pumpWidget(_dialog(SafetyApi(rpc: rpc.call)));
      await tester.pumpAndSettle();
      expect(find.text('ভুয়া টুর্নামেন্ট'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('report-submit')));
      await tester.tap(find.byKey(const Key('report-submit')));
      await tester.pump();
      expect(rpc.callsTo('submit_report'), isEmpty);
      expect(find.text('একটি ধরন বেছে নিন'), findsOneWidget);
    });

    testWidgets('submits with an idempotency key and shows the reference id', (tester) async {
      final rpc = FakeRpc({
        'list_report_categories': (_) => [_cat],
        'submit_report': (_) => {'id': '1', 'reference_id': 'RPT-2026-000001', 'status': 'pending'},
      });
      await tester.pumpWidget(_dialog(SafetyApi(rpc: rpc.call)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cat-fake_tournament')));
      await tester.pump();
      await tester.enterText(find.byKey(const Key('report-description')),
          'এই টুর্নামেন্টের আয়োজক ভুয়া বলে মনে হচ্ছে, প্রমাণ আছে।');
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('report-submit')));
      await tester.tap(find.byKey(const Key('report-submit')));
      await tester.pumpAndSettle();
      expect(tester.widget<SelectableText>(find.byKey(const Key('report-ref'))).data, 'RPT-2026-000001');
      final args = rpc.callsTo('submit_report').single.args;
      expect(args['p_idempotency_key'], 'idem-1');
      expect(args['p_target_type'], 'tournament');
      expect(args['p_target_id'], 't1');
      expect(args['p_category'], 'fake_tournament');
      expect(args['p_new_incident'], false);
    });

    testWidgets('shows the Bangla server error', (tester) async {
      final rpc = FakeRpc({
        'list_report_categories': (_) => [_cat],
        'submit_report': (_) => throw PostgrestException(message: 'SAFETY_DUPLICATE_REPORT'),
      });
      await tester.pumpWidget(_dialog(SafetyApi(rpc: rpc.call)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cat-fake_tournament')));
      await tester.pump();
      await tester.enterText(find.byKey(const Key('report-description')),
          'এই টুর্নামেন্টের আয়োজক ভুয়া বলে মনে হচ্ছে, প্রমাণ আছে।');
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('report-submit')));
      await tester.tap(find.byKey(const Key('report-submit')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('error-banner')), findsOneWidget);
      expect(find.text(kSafetyMessages['DUPLICATE_REPORT']!), findsOneWidget);
    });
  });

  group('ReviewForm', () {
    testWidgets('does not submit without a rating or with short text', (tester) async {
      final rpc = FakeRpc({'submit_review': (_) => {'id': 'r1'}});
      await tester.pumpWidget(wrap(ReviewForm(
        tournamentId: 't', existing: null, api: SafetyApi(rpc: rpc.call), onCancel: () {}, onSaved: () {})));
      await tester.ensureVisible(find.byKey(const Key('review-submit')));
      await tester.tap(find.byKey(const Key('review-submit')));
      await tester.pump();
      expect(rpc.callsTo('submit_review'), isEmpty);
      expect(find.text('রেটিং বেছে নিন'), findsOneWidget);
    });

    testWidgets('submits a valid review', (tester) async {
      final rpc = FakeRpc({'submit_review': (_) => {'id': 'r1'}});
      var saved = false;
      await tester.pumpWidget(wrap(ReviewForm(
        tournamentId: 't', existing: null, api: SafetyApi(rpc: rpc.call), onCancel: () {}, onSaved: () => saved = true)));
      await tester.tap(find.byKey(const Key('star-5')));
      await tester.pump();
      await tester.enterText(find.byKey(const Key('review-text')), 'খুব সুন্দর আয়োজন ছিল, সবকিছু সময়মতো হয়েছে।');
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('review-submit')));
      await tester.tap(find.byKey(const Key('review-submit')));
      await tester.pumpAndSettle();
      expect(saved, isTrue);
      final args = rpc.callsTo('submit_review').single.args;
      expect(args['p_tournament'], 't');
      expect(args['p_rating'], 5);
      expect(args['p_title'], '');
    });
  });

  group('ReviewSection', () {
    Map<String, dynamic> review() => {
          'id': 'r1', 'rating': 4, 'title': null, 'review_text': 'ভালো আয়োজন ছিল সবকিছু',
          'created_at': DateTime.now().toIso8601String(), 'updated_at': DateTime.now().toIso8601String(),
          'edited': false, 'is_verified_participant': false, 'is_mine': false,
          'reviewer_name': 'Rakib', 'reviewer_avatar': null,
        };

    testWidgets('logged-out user is asked to log in', (tester) async {
      final rpc = FakeRpc({
        'rating_summary': (_) => {'total': 0, 'average': 0, 'counts': {'5': 0, '4': 0, '3': 0, '2': 0, '1': 0}},
        'list_reviews': (_) => {'total': 0, 'items': []},
      });
      await tester.pumpWidget(wrap(ReviewSection(tournamentId: 't', isLoggedIn: false, api: SafetyApi(rpc: rpc.call))));
      await tester.pumpAndSettle();
      expect(find.text('রিভিউ দিতে লগইন করুন।'), findsOneWidget);
      expect(find.text('এখনো কোনো রিভিউ নেই।'), findsOneWidget);
      expect(rpc.callsTo('review_eligibility'), isEmpty);
    });

    testWidgets('eligible user sees write button and the review list', (tester) async {
      final rpc = FakeRpc({
        'rating_summary': (_) => {'total': 1, 'average': 4, 'counts': {'5': 0, '4': 1, '3': 0, '2': 0, '1': 0}},
        'list_reviews': (_) => {'total': 1, 'items': [review()]},
        'review_eligibility': (_) => {'eligible': true, 'reason': null, 'my_review': null},
      });
      await tester.pumpWidget(wrap(ReviewSection(tournamentId: 't', isLoggedIn: true, api: SafetyApi(rpc: rpc.call))));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('write-review')), findsOneWidget);
      expect(find.text('ভালো আয়োজন ছিল সবকিছু'), findsOneWidget);
      expect(find.byKey(const Key('report-r1')), findsOneWidget);
    });

    testWidgets('not-completed tournament shows the reason', (tester) async {
      final rpc = FakeRpc({
        'rating_summary': (_) => {'total': 0, 'average': 0, 'counts': {'5': 0, '4': 0, '3': 0, '2': 0, '1': 0}},
        'list_reviews': (_) => {'total': 0, 'items': []},
        'review_eligibility': (_) => {'eligible': false, 'reason': 'NOT_COMPLETED', 'my_review': null},
      });
      await tester.pumpWidget(wrap(ReviewSection(tournamentId: 't', isLoggedIn: true, api: SafetyApi(rpc: rpc.call))));
      await tester.pumpAndSettle();
      expect(find.text('টুর্নামেন্ট শেষ হওয়ার পর রিভিউ দেওয়া যাবে।'), findsOneWidget);
      expect(find.byKey(const Key('write-review')), findsNothing);
    });
  });
}
