import 'package:bd_sports/core/team/registration_models.dart';
import 'package:bd_sports/core/theme/app_theme.dart';
import 'package:bd_sports/core/widgets/neon_button.dart';
import 'package:bd_sports/core/widgets/registration_status_badge.dart';
import 'package:bd_sports/core/widgets/team_card.dart';
import 'package:bd_sports/features/registration/presentation/reject_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget home, {Locale locale = const Locale('en'), bool dark = true, double scale = 1}) =>
    ProviderScope(
      child: MaterialApp(
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        locale: locale,
        supportedLocales: const [Locale('en'), Locale('bn')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (c, w) => MediaQuery(
          data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
          child: w!,
        ),
        home: Scaffold(body: SingleChildScrollView(child: home)),
      ),
    );

void _size(WidgetTester t, double w) {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = Size(w, 900);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('badges in English and Bangla, dark and light', (tester) async {
    const expected = {
      'en': ['Pending review', 'Approved', 'Rejected', 'Waiting list', 'Withdrawn'],
      'bn': ['যাচাইয়ের অপেক্ষায়', 'অনুমোদিত', 'প্রত্যাখ্যাত', 'অপেক্ষা তালিকায়', 'প্রত্যাহার করা'],
    };
    for (final lang in ['en', 'bn']) {
      for (final dark in [true, false]) {
        _size(tester, 400);
        await tester.pumpWidget(_app(
          Column(children: [
            for (final s in RegistrationStatus.values) RegistrationStatusBadge(status: s),
          ]),
          locale: Locale(lang),
          dark: dark,
        ));
        await tester.pumpAndSettle();
        for (final text in expected[lang]!) {
          expect(find.text(text), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('sending and notAccepted badges show the reason', (tester) async {
    _size(tester, 400);
    await tester.pumpWidget(_app(Column(children: const [
      RegistrationStatusBadge(
        status: RegistrationStatus.pending,
        syncState: RegistrationSyncState.sending,
      ),
      RegistrationStatusBadge(
        status: RegistrationStatus.pending,
        syncState: RegistrationSyncState.notAccepted,
        syncReason: 'Registration is closed',
      ),
    ])));
    await tester.pumpAndSettle();
    expect(find.text('Sending...'), findsOneWidget);
    expect(find.text('Not accepted'), findsOneWidget);
    expect(find.text('Registration is closed'), findsOneWidget);
  });

  testWidgets('team card does not overflow at 320 dp and text scale 1.3', (tester) async {
    _size(tester, 320);
    await tester.pumpWidget(_app(
      TeamCard(
        name: 'আন্তঃইউনিয়ন গ্রামীণ যুব ফুটবল দল রংপুর টাইগার্স',
        leading: const CircleAvatar(radius: 24),
        areaText: 'দক্ষিণ চরমোহনপুর, সদর উপজেলা, রংপুর',
        captainName: 'মোহাম্মদ আব্দুল্লাহ আল মামুন',
        playerCount: 15,
        contactPhone: '+8801712345678',
        badge: const RegistrationStatusBadge(status: RegistrationStatus.waitlisted),
        actions: [
          NeonButton(label: 'Approve', onPressed: () {}),
          NeonButton(label: 'Reject', onPressed: () {}),
        ],
      ),
      locale: const Locale('bn'),
      scale: 1.3,
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('reject dialog blocks a short reason and accepts a valid one', (tester) async {
    _size(tester, 400);
    String? result;
    await tester.pumpWidget(_app(Builder(
      builder: (context) => TextButton(
        onPressed: () async => result = await showRejectDialog(context),
        child: const Text('open'),
      ),
    )));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    NeonButton reject() => tester.widget<NeonButton>(find.widgetWithText(NeonButton, 'Reject'));
    expect(reject().onPressed, isNull);
    await tester.enterText(find.byType(TextField), 'too short');
    await tester.pump();
    expect(reject().onPressed, isNull);
    await tester.enterText(find.byType(TextField), 'Not enough players');
    await tester.pump();
    expect(reject().onPressed, isNotNull);
    await tester.tap(find.widgetWithText(NeonButton, 'Reject'));
    await tester.pumpAndSettle();
    expect(result, 'Not enough players');
  });
}
