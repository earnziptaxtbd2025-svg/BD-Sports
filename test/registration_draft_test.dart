import 'dart:typed_data';

import 'package:bd_sports/core/auth/app_user.dart';
import 'package:bd_sports/core/auth/current_user_provider.dart';
import 'package:bd_sports/core/storage/shared_preferences_provider.dart';
import 'package:bd_sports/core/team/registration_draft_store.dart';
import 'package:bd_sports/core/team/team_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bd_sports/core/auth/account_role.dart';

class _FakeUser extends CurrentUserNotifier {
  @override
  AppUser? build() => const AppUser(
        id: 'u1',
        displayName: 'Rahim',
        accountRole: AccountRole.member,
        tournamentRoles: {},
        isSuspended: false,
      );
}

Future<ProviderContainer> _container(Map<String, Object> initial) async {
  SharedPreferences.setMockInitialValues(initial);
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(overrides: [
    sharedPreferencesProvider.overrideWithValue(prefs),
    currentUserProvider.overrideWith(_FakeUser.new),
  ]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('draft is saved after every change and restored', () async {
    final c = await _container({});
    final n = c.read(registrationDraftProvider('t1').notifier);
    n.setAccepted(true);
    n.setTeamFields(
      name: 'Tigers',
      description: 'About',
      area: null,
      phone: '01712345678',
      logo: Uint8List.fromList([1, 2]),
    );
    n.setPlayers([
      const TeamPlayer(id: 'a', fullName: 'Rahim Uddin', jerseyNumber: 5, position: 'MF', isCaptain: true),
    ], {'a': Uint8List.fromList([9])});
    n.setStep(2);
    final id = c.read(registrationDraftProvider('t1')).registrationId;

    final again = await _container(
      {for (final k in (await SharedPreferences.getInstance()).getKeys())
        k: (await SharedPreferences.getInstance()).get(k)!},
    );
    final d = again.read(registrationDraftProvider('t1'));
    expect(d.registrationId, id);
    expect(d.teamName, 'Tigers');
    expect(d.step, 2);
    expect(d.accepted, isTrue);
    expect(d.players.single.fullName, 'Rahim Uddin');
    expect(d.playerPhotos['a'], [9]);
    expect(d.logo, [1, 2]);
  });

  test('draft is deleted after a successful submit', () async {
    final c = await _container({});
    final n = c.read(registrationDraftProvider('t1').notifier);
    n.setAccepted(true);
    final before = c.read(registrationDraftProvider('t1')).registrationId;
    await n.clear();
    final after = c.read(registrationDraftProvider('t1'));
    expect(after.accepted, isFalse);
    expect(after.registrationId, isNot(before));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(RegistrationDraftStore.key('u1', 't1')), isNull);
  });

  test('a damaged draft is ignored', () async {
    final c = await _container({
      RegistrationDraftStore.key('u1', 't1'): '{not json',
    });
    final d = c.read(registrationDraftProvider('t1'));
    expect(d.isEmpty, isTrue);
    expect(d.tournamentId, 't1');
  });

  test('draft json round trip and damaged json', () {
    const d = RegistrationDraft(registrationId: 'r', tournamentId: 't', teamId: 'm');
    expect(RegistrationDraft.fromJson(d.toJson())?.registrationId, 'r');
    expect(RegistrationDraft.fromJson({'registration_id': 1}), isNull);
    expect(RegistrationDraft.fromJson(null), isNull);
  });
}
