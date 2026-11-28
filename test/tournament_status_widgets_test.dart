import 'package:bd_sports/core/auth/app_user.dart';
import 'package:bd_sports/core/auth/current_user_provider.dart';
import 'package:bd_sports/core/l10n/strings_bn.dart';
import 'package:bd_sports/core/l10n/strings_en.dart';
import 'package:bd_sports/core/providers/backend_provider.dart';
import 'package:bd_sports/core/storage/shared_preferences_provider.dart';
import 'package:bd_sports/core/theme/app_spacing.dart';
import 'package:bd_sports/core/theme/app_theme.dart';
import 'package:bd_sports/core/tournament/status_change.dart';
import 'package:bd_sports/core/tournament/tournament_status.dart';
import 'package:bd_sports/core/tournament/tournament_status_store.dart';
import 'package:bd_sports/core/widgets/neon_button.dart';
import 'package:bd_sports/core/widgets/neon_stepper.dart';
import 'package:bd_sports/core/widgets/tournament_status_badge.dart';
import 'package:bd_sports/core/widgets/tournament_status_timeline.dart';
import 'package:bd_sports/features/tournament/presentation/status_actions_card.dart';
import 'package:bd_sports/features/tournament/presentation/status_history_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bd_sports/core/auth/account_role.dart';
import 'package:bd_sports/core/auth/tournament_role.dart';

class _FakeUser extends CurrentUserNotifier {
  _FakeUser(this._user);

  final AppUser? _user;

  @override
  AppUser? build() => _user;
}

AppUser _user({
  AccountRole role = AccountRole.member,
  bool organizer = false,
}) =>
    AppUser(
      id: 'u1',
      displayName: 'Rahim',
      accountRole: role,
      tournamentRoles: {
        if (organizer) 't1': {TournamentRole.organizer},
      },
      isSuspended: false,
    );

Future<List<Override>> _overrides({
  AppUser? user,
  TournamentStatus? status,
  List<StatusChange> history = const [],
}) async {
  SharedPreferences.setMockInitialValues({
    if (status != null) TournamentStatusStore.statusKey('t1'): status.code,
  });
  final prefs = await SharedPreferences.getInstance();
  final store = TournamentStatusStore(prefs);
  for (final change in history) {
    await store.addChange(change);
  }
  store.dispose();
  return [
    sharedPreferencesProvider.overrideWithValue(prefs),
    currentUserProvider.overrideWith(() => _FakeUser(user)),
    backendConfiguredProvider.overrideWithValue(false),
  ];
}

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  List<Override> overrides = const [],
  Locale locale = const Locale('en'),
  Brightness brightness = Brightness.dark,
  double width = 400,
  double scale = 1.0,
}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = Size(width, 900);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: brightness == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
        locale: locale,
        supportedLocales: const [Locale('en'), Locale('bn')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: app!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.screenH),
            child: child,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  const icons = <TournamentStatus, IconData>{
    TournamentStatus.draft: Icons.edit_note,
    TournamentStatus.pendingApproval: Icons.schedule,
    TournamentStatus.published: Icons.campaign_outlined,
    TournamentStatus.registrationOpen: Icons.check_circle_outline,
    TournamentStatus.registrationClosed: Icons.lock_outline,
    TournamentStatus.ongoing: Icons.sensors,
    TournamentStatus.completed: Icons.emoji_events_outlined,
    TournamentStatus.cancelled: Icons.cancel_outlined,
  };
  const english = <TournamentStatus, String>{
    TournamentStatus.draft: 'Draft',
    TournamentStatus.pendingApproval: 'Pending approval',
    TournamentStatus.published: 'Published',
    TournamentStatus.registrationOpen: 'Registration open',
    TournamentStatus.registrationClosed: 'Registration closed',
    TournamentStatus.ongoing: 'Ongoing',
    TournamentStatus.completed: 'Completed',
    TournamentStatus.cancelled: 'Cancelled',
  };
  const bangla = <TournamentStatus, String>{
    TournamentStatus.draft: 'খসড়া',
    TournamentStatus.pendingApproval: 'অনুমোদনের অপেক্ষায়',
    TournamentStatus.published: 'প্রকাশিত',
    TournamentStatus.registrationOpen: 'নিবন্ধন চলছে',
    TournamentStatus.registrationClosed: 'নিবন্ধন বন্ধ',
    TournamentStatus.ongoing: 'চলমান',
    TournamentStatus.completed: 'সমাপ্ত',
    TournamentStatus.cancelled: 'বাতিল',
  };

  group('badge', () {
    test('label helper uses both languages', () {
      for (final s in TournamentStatus.values) {
        expect(tournamentStatusLabel(EnglishStrings(), s), english[s]);
        expect(tournamentStatusLabel(BanglaStrings(), s), bangla[s]);
      }
    });

    for (final brightness in Brightness.values) {
      for (final bn in [false, true]) {
        testWidgets('all statuses, ${bn ? 'Bangla' : 'English'}, $brightness',
            (tester) async {
          await _pump(
            tester,
            Wrap(
              children: [
                for (final s in TournamentStatus.values)
                  TournamentStatusBadge(status: s),
              ],
            ),
            locale: Locale(bn ? 'bn' : 'en'),
            brightness: brightness,
            overrides: await _overrides(),
          );
          for (final s in TournamentStatus.values) {
            expect(find.text((bn ? bangla : english)[s]!), findsOneWidget);
            expect(find.byIcon(icons[s]!), findsOneWidget);
          }
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  group('timeline', () {
    for (final status in TournamentStatus.values) {
      testWidgets('$status at 320 dp and text scale 1.3', (tester) async {
        await _pump(
          tester,
          TournamentStatusTimeline(status: status),
          width: 320,
          scale: 1.3,
          overrides: await _overrides(),
        );
        if (status == TournamentStatus.cancelled) {
          expect(find.text('This tournament was cancelled.'), findsOneWidget);
          expect(find.byIcon(Icons.cancel_outlined), findsOneWidget);
          expect(find.byType(NeonStepper), findsNothing);
        } else {
          expect(find.byType(NeonStepper), findsOneWidget);
          expect(
            tester.widget<NeonStepper>(find.byType(NeonStepper)).currentStep,
            status.timelineIndex,
          );
        }
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('actions card', () {
    Future<void> pumpCard(
      WidgetTester tester, {
      required AppUser? user,
      required TournamentStatus? status,
    }) async {
      await _pump(
        tester,
        const StatusActionsCard(tournamentId: 't1'),
        overrides: await _overrides(user: user, status: status),
      );
    }

    void expectButtons(List<String> labels) {
      expect(find.byType(NeonButton), findsNWidgets(labels.length));
      for (final label in labels) {
        expect(find.text(label), findsOneWidget);
      }
    }

    testWidgets('organizer in draft', (tester) async {
      await pumpCard(
        tester,
        user: _user(organizer: true),
        status: TournamentStatus.draft,
      );
      expectButtons(['Submit for approval', 'Cancel tournament']);
      expect(find.text('Manage status'), findsOneWidget);
    });

    testWidgets('admin in draft', (tester) async {
      await pumpCard(
        tester,
        user: _user(role: AccountRole.moderator),
        status: TournamentStatus.draft,
      );
      expectButtons(['Cancel tournament']);
    });

    testWidgets('admin in pending approval', (tester) async {
      await pumpCard(
        tester,
        user: _user(role: AccountRole.moderator),
        status: TournamentStatus.pendingApproval,
      );
      expectButtons([
        'Approve and publish',
        'Send back to draft',
        'Cancel tournament',
      ]);
    });

    testWidgets('organizer who is also admin in pending approval',
        (tester) async {
      await pumpCard(
        tester,
        user: _user(role: AccountRole.superAdmin, organizer: true),
        status: TournamentStatus.pendingApproval,
      );
      expectButtons([
        'Approve and publish',
        'Withdraw request',
        'Send back to draft',
        'Cancel tournament',
      ]);
    });

    testWidgets('organizer in registration closed', (tester) async {
      await pumpCard(
        tester,
        user: _user(organizer: true),
        status: TournamentStatus.registrationClosed,
      );
      expectButtons([
        'Start tournament',
        'Reopen registration',
        'Cancel tournament',
      ]);
    });

    testWidgets('nobody, final status and unknown status show no buttons',
        (tester) async {
      await pumpCard(
        tester,
        user: _user(),
        status: TournamentStatus.draft,
      );
      expectButtons([]);
      expect(find.text('No actions available.'), findsOneWidget);

      await pumpCard(
        tester,
        user: _user(role: AccountRole.superAdmin, organizer: true),
        status: TournamentStatus.completed,
      );
      expectButtons([]);

      await pumpCard(
        tester,
        user: _user(organizer: true),
        status: null,
      );
      expectButtons([]);
      expect(find.text('No actions available.'), findsOneWidget);
    });

    testWidgets('confirm dialog blocks a short reason and accepts a valid one',
        (tester) async {
      await pumpCard(
        tester,
        user: _user(organizer: true),
        status: TournamentStatus.draft,
      );

      await tester.tap(find.text('Cancel tournament'));
      await tester.pumpAndSettle();
      expect(find.text('Are you sure?'), findsOneWidget);

      NeonButton confirm() => tester.widget<NeonButton>(
            find.widgetWithText(NeonButton, 'Yes, continue'),
          );
      expect(confirm().onPressed, isNull);

      await tester.enterText(find.byType(TextField), 'too short');
      await tester.pump();
      expect(confirm().onPressed, isNull);

      await tester.enterText(find.byType(TextField), 'Not enough teams');
      await tester.pump();
      expect(confirm().onPressed, isNotNull);

      await tester.tap(find.text('Yes, continue'));
      await tester.pumpAndSettle();

      expect(find.text('Are you sure?'), findsNothing);
      expect(find.text('Status updated.'), findsOneWidget);
    });

    testWidgets('a change without a reason confirms at once', (tester) async {
      await pumpCard(
        tester,
        user: _user(organizer: true),
        status: TournamentStatus.draft,
      );
      await tester.tap(find.text('Submit for approval'));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      await tester.tap(find.text('Yes, continue'));
      await tester.pumpAndSettle();
      expect(find.text('Status updated.'), findsOneWidget);
    });
  });

  group('history card', () {
    StatusChange line(String id, String reason, int minute) => StatusChange(
          id: id,
          tournamentId: 't1',
          from: TournamentStatus.draft,
          to: TournamentStatus.pendingApproval,
          byName: 'Rahim',
          reason: reason,
          at: DateTime.utc(2026, 3, 1, 10, minute),
        );

    testWidgets('shows newest first', (tester) async {
      await _pump(
        tester,
        const StatusHistoryCard(tournamentId: 't1'),
        overrides: await _overrides(
          history: [
            line('a', 'Older reason', 1),
            line('b', 'Newer reason', 2),
          ],
        ),
      );
      expect(find.text('Status history'), findsOneWidget);
      expect(find.text('Draft to Pending approval'), findsNWidgets(2));
      expect(find.text('by Rahim'), findsNWidgets(2));
      final newer = tester.getTopLeft(find.text('Newer reason')).dy;
      final older = tester.getTopLeft(find.text('Older reason')).dy;
      expect(newer, lessThan(older));
    });

    testWidgets('shows the refused text for a server refusal', (tester) async {
      await _pump(
        tester,
        const StatusHistoryCard(tournamentId: 't1'),
        overrides: await _overrides(
          history: [line('a', StatusChange.serverRefusedReason, 1)],
        ),
      );
      expect(find.text('The server did not accept this change.'),
          findsOneWidget);
    });

    testWidgets('shows the empty text', (tester) async {
      await _pump(
        tester,
        const StatusHistoryCard(tournamentId: 't1'),
        overrides: await _overrides(),
      );
      expect(find.text('No changes yet.'), findsOneWidget);
    });
  });
}
