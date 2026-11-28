import 'package:bd_sports/app.dart';
import 'package:bd_sports/core/auth/app_user.dart';
import 'package:bd_sports/core/auth/current_user_provider.dart';
import 'package:bd_sports/core/auth/division.dart';
import 'package:bd_sports/core/auth/initial_user_provider.dart';
import 'package:bd_sports/core/network/connectivity_providers.dart';
import 'package:bd_sports/core/router/app_router.dart';
import 'package:bd_sports/core/storage/shared_preferences_provider.dart';
import 'package:bd_sports/core/tournament/tournament.dart';
import 'package:bd_sports/core/tournament/tournament_enums.dart';
import 'package:bd_sports/core/tournament/tournament_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Create Tournament form, in the app, from the first step to the saved tournament.
void main() {
  late SharedPreferences prefs;

  const person = AppUser(
    id: 'u1',
    displayName: 'Rakib Islam',
    phone: '+8801712345678',
    division: Division.rangpur,
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{'language_v1': 'en'});
    prefs = await SharedPreferences.getInstance();
  });

  Future<ProviderContainer> start(WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        internetReachableProvider.overrideWith((ref) => Stream<bool>.value(true)),
        initialUserProvider.overrideWithValue(person),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const BdSportsApp()),
    );
    await tester.pumpAndSettle();
    container.read(appRouterProvider).go('/create/tournament');
    await tester.pumpAndSettle();
    return container;
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> pickDate(WidgetTester tester) async {
    await tester.tap(find.text('Choose a date').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
  }

  Future<void> fillBasicInfo(WidgetTester tester) async {
    await tester.enterText(find.byType(TextFormField).at(0), 'Rangpur Cup 2026');
    await pickDate(tester);
    await pickDate(tester);
  }

  testWidgets('empty answers stop the person on the first step', (tester) async {
    await start(tester);
    expect(find.text('Basic info'), findsOneWidget);

    await tapText(tester, 'Next');
    expect(find.text('Title is too short.'), findsOneWidget);
    expect(find.text('Choose a date.'), findsNWidgets(2));
    expect(find.text('Rules'), findsOneWidget); // still the step label only
  });

  testWidgets('the rules step shows cricket choices only for cricket', (tester) async {
    await start(tester);
    await tapText(tester, 'Cricket');
    await fillBasicInfo(tester);
    await tapText(tester, 'Next');

    expect(find.text('T20'), findsOneWidget);
    expect(find.text('ODI'), findsOneWidget);
    expect(find.text('Time of one match'), findsNothing);
    await tapText(tester, 'T10');
    expect(find.text('10 overs'), findsOneWidget);
  });

  testWidgets('a whole tournament is created and saved on the phone', (tester) async {
    final container = await start(tester);

    // Step 1: basic info.
    await fillBasicInfo(tester);
    await tapText(tester, 'Next');

    // Step 2: rules. The organizer asks for the captain only.
    expect(find.text('What must a team give when it registers?'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(2), 'Seven players a side. Fair play.');
    await tapText(tester, 'Captain only');
    await tapText(tester, 'Next');

    // Step 3: prize and fee.
    await tester.enterText(find.byType(TextFormField).at(0), '500');
    await tester.enterText(find.byType(TextFormField).at(1), '50000');
    await tapText(tester, 'Next');

    // Step 4: the place is needed.
    await tapText(tester, 'Next');
    expect(find.text('Choose at least the division.'), findsOneWidget);
    await tapText(tester, 'Choose your area');
    await tapText(tester, 'Choose your division');
    await tapText(tester, 'Rangpur');
    await tapText(tester, 'Confirm location');
    await tapText(tester, 'Next');

    // Step 5: review and send.
    expect(find.text('Rangpur Cup 2026'), findsWidgets);
    expect(find.text('Captain only'), findsWidgets);
    await tapText(tester, 'Submit for review');

    final saved = container.read(myTournamentsProvider);
    expect(saved, hasLength(1));
    final Tournament tournament = saved.single;
    expect(tournament.name, 'Rangpur Cup 2026');
    expect(tournament.status, TournamentStatus.pendingApproval);
    expect(tournament.entryMode, TeamEntryMode.captainOnly);
    expect(tournament.entryFee, 500);
    expect(tournament.championPrize, 50000);
    expect(tournament.organizerId, 'u1');
    expect(tournament.contactPhone, '+8801712345678');
    expect(tournament.area?.division, Division.rangpur);

    // The tournament page opens, and it is in the list of the organizer.
    expect(find.text('Waiting for review'), findsWidgets);
    container.read(appRouterProvider).go('/my-sports/tournaments');
    await tester.pumpAndSettle();
    expect(find.text('Rangpur Cup 2026'), findsOneWidget);
  });

  testWidgets('a draft is saved and is not public', (tester) async {
    final container = await start(tester);
    await fillBasicInfo(tester);
    await tapText(tester, 'Next');
    await tester.enterText(find.byType(TextFormField).at(2), 'Seven players a side. Fair play.');
    await tapText(tester, 'Next');
    await tapText(tester, 'Next');
    await tapText(tester, 'Choose your area');
    await tapText(tester, 'Choose your division');
    await tapText(tester, 'Rangpur');
    await tapText(tester, 'Confirm location');
    await tapText(tester, 'Next');
    await tapText(tester, 'Save as draft');

    final saved = container.read(myTournamentsProvider).single;
    expect(saved.status, TournamentStatus.draft);
    expect(saved.status.isPublic, isFalse);
    // The default answer is a full squad list.
    expect(saved.entryMode, TeamEntryMode.fullSquad);
  });
}
