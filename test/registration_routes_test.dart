import 'package:bd_sports/core/auth/app_user.dart';
import 'package:bd_sports/core/auth/current_user_provider.dart';
import 'package:bd_sports/core/providers/backend_provider.dart';
import 'package:bd_sports/core/storage/shared_preferences_provider.dart';
import 'package:bd_sports/core/theme/app_theme.dart';
import 'package:bd_sports/features/registration/presentation/my_registrations_page.dart';
import 'package:bd_sports/features/registration/presentation/registration_wizard_page.dart';
import 'package:bd_sports/features/registration/presentation/team_applications_page.dart';
import 'package:bd_sports/features/team/presentation/create_team_page.dart';
import 'package:bd_sports/features/team/presentation/my_teams_page.dart';
import 'package:bd_sports/features/team/presentation/team_detail_page.dart';
import 'package:bd_sports/features/team/presentation/team_edit_page.dart';
import 'package:bd_sports/features/team/presentation/team_squad_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bd_sports/core/auth/account_role.dart';

class _User extends CurrentUserNotifier {
  @override
  AppUser? build() => const AppUser(
        id: 'u1',
        displayName: 'Rahim',
        accountRole: AccountRole.member,
        tournamentRoles: {},
        isSuspended: false,
      );
}

/// The eight pages with the sample id of the navigation test: a friendly
/// message, no exception, and pumpAndSettle settles. The redirect guards
/// (who may open which path) are tested with the existing navigation tests.
void main() {
  final pages = <String, Widget Function()>{
    'create.team': () => const CreateTeamPage(),
    'mine.teams': () => const MyTeamsPage(),
    'mine.registrations': () => const MyRegistrationsPage(),
    'tournament.register': () => const RegistrationWizardPage(id: 'abcd2345'),
    'manage.teams': () => const TeamApplicationsPage(id: 'abcd2345'),
    'team.detail': () => const TeamDetailPage(id: 'abcd2345'),
    'team.squad': () => const TeamSquadPage(id: 'abcd2345'),
    'team.edit': () => const TeamEditPage(id: 'abcd2345'),
  };

  for (final e in pages.entries) {
    testWidgets('${e.key} opens with an unknown id and settles', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          backendConfiguredProvider.overrideWithValue(false),
          currentUserProvider.overrideWith(_User.new),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: e.value(),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
