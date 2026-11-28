import 'package:bd_sports/core/auth/app_user.dart';
import 'package:bd_sports/core/auth/current_user_provider.dart';
import 'package:bd_sports/core/providers/backend_provider.dart';
import 'package:bd_sports/core/storage/shared_preferences_provider.dart';
import 'package:bd_sports/core/sync/outbox.dart';
import 'package:bd_sports/core/tournament/status_change.dart';
import 'package:bd_sports/core/tournament/tournament_status.dart';
import 'package:bd_sports/core/tournament/tournament_status_service.dart';
import 'package:bd_sports/core/tournament/tournament_status_store.dart';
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

AppUser _organizer() => const AppUser(
      id: 'u1',
      displayName: 'Rahim',
      accountRole: AccountRole.member,
      tournamentRoles: {
        't1': {TournamentRole.organizer},
      },
      isSuspended: false,
    );

AppUser _member() => const AppUser(
      id: 'u2',
      displayName: 'Karim',
      accountRole: AccountRole.member,
      tournamentRoles: {},
      isSuspended: false,
    );

Future<ProviderContainer> _container({
  AppUser? user,
  bool backend = false,
  List<StartCheck> checks = const [],
  Map<String, Object> initial = const {},
}) async {
  SharedPreferences.setMockInitialValues(initial);
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      currentUserProvider.overrideWith(() => _FakeUser(user)),
      backendConfiguredProvider.overrideWithValue(backend),
      startChecksProvider.overrideWithValue(checks),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

Matcher _denied(StatusChangeDeniedKind kind) => throwsA(
      isA<StatusChangeDenied>().having((e) => e.kind, 'kind', kind),
    );

void main() {
  const id = 't1';

  Future<void> seed(ProviderContainer c, TournamentStatus s) =>
      c.read(tournamentStatusStoreProvider).setStatus(id, s);

  test('legal change updates the store and the history', () async {
    final c = await _container(user: _organizer());
    await seed(c, TournamentStatus.draft);

    final result = await c
        .read(tournamentStatusServiceProvider)
        .change(id, TournamentStatus.pendingApproval);

    expect(result.status, TournamentStatus.pendingApproval);
    expect(result.queued, isFalse);
    expect(c.read(tournamentStatusProvider(id)),
        TournamentStatus.pendingApproval);
    final history = c.read(tournamentStatusStoreProvider).history(id);
    expect(history.length, 1);
    expect(history.single.from, TournamentStatus.draft);
    expect(history.single.to, TournamentStatus.pendingApproval);
    expect(history.single.byUserId, 'u1');
    expect(history.single.byName, 'Rahim');
    expect(c.read(statusHistoryProvider(id)).length, 1);
  });

  test('illegal change is refused and nothing changes', () async {
    final c = await _container(user: _organizer());
    await seed(c, TournamentStatus.draft);

    await expectLater(
      c.read(tournamentStatusServiceProvider).change(
            id,
            TournamentStatus.published,
          ),
      _denied(StatusChangeDeniedKind.illegalTransition),
    );
    final store = c.read(tournamentStatusStoreProvider);
    expect(store.status(id), TournamentStatus.draft);
    expect(store.history(id), isEmpty);
  });

  test('missing permission is refused', () async {
    final c = await _container(user: _member());
    await seed(c, TournamentStatus.draft);

    await expectLater(
      c.read(tournamentStatusServiceProvider).change(
            id,
            TournamentStatus.pendingApproval,
          ),
      _denied(StatusChangeDeniedKind.notAllowed),
    );
    final signedOut = await _container();
    await seed(signedOut, TournamentStatus.draft);
    await expectLater(
      signedOut.read(tournamentStatusServiceProvider).change(
            id,
            TournamentStatus.pendingApproval,
          ),
      _denied(StatusChangeDeniedKind.notAllowed),
    );
    expect(c.read(tournamentStatusStoreProvider).status(id),
        TournamentStatus.draft);
    expect(c.read(tournamentStatusStoreProvider).history(id), isEmpty);
  });

  test('missing reason is refused', () async {
    final c = await _container(user: _organizer());
    await seed(c, TournamentStatus.published);
    final service = c.read(tournamentStatusServiceProvider);

    await expectLater(
      service.change(id, TournamentStatus.cancelled),
      _denied(StatusChangeDeniedKind.reasonRequired),
    );
    await expectLater(
      service.change(id, TournamentStatus.cancelled, reason: 'too short'),
      _denied(StatusChangeDeniedKind.reasonRequired),
    );
    final store = c.read(tournamentStatusStoreProvider);
    expect(store.status(id), TournamentStatus.published);
    expect(store.history(id), isEmpty);

    await service.change(
      id,
      TournamentStatus.cancelled,
      reason: '  Not enough teams joined  ',
    );
    expect(store.status(id), TournamentStatus.cancelled);
    expect(store.history(id).single.reason, 'Not enough teams joined');
  });

  test('a failing start check is refused', () async {
    final c = await _container(
      user: _organizer(),
      checks: [(tid) async => 'Need at least 2 approved teams'],
    );
    await seed(c, TournamentStatus.registrationClosed);

    await expectLater(
      c.read(tournamentStatusServiceProvider).change(
            id,
            TournamentStatus.ongoing,
          ),
      throwsA(
        isA<StatusChangeDenied>()
            .having((e) => e.kind, 'kind', StatusChangeDeniedKind.checkFailed)
            .having(
              (e) => e.reason,
              'reason',
              'Need at least 2 approved teams',
            ),
      ),
    );
    final store = c.read(tournamentStatusStoreProvider);
    expect(store.status(id), TournamentStatus.registrationClosed);
    expect(store.history(id), isEmpty);
  });

  test('a passing start check lets the tournament start', () async {
    final c = await _container(
      user: _organizer(),
      checks: [(tid) async => null],
    );
    await seed(c, TournamentStatus.registrationClosed);
    await c
        .read(tournamentStatusServiceProvider)
        .change(id, TournamentStatus.ongoing);
    expect(c.read(tournamentStatusStoreProvider).status(id),
        TournamentStatus.ongoing);
  });

  test('nothing is queued when the backend is not configured', () async {
    final c = await _container(user: _organizer(), backend: false);
    await seed(c, TournamentStatus.draft);
    final result = await c
        .read(tournamentStatusServiceProvider)
        .change(id, TournamentStatus.pendingApproval);
    expect(result.queued, isFalse);
    expect(await c.read(outboxProvider.future), isEmpty);
  });

  test('one operation with the right payload is queued with a backend',
      () async {
    final c = await _container(user: _organizer(), backend: true);
    await seed(c, TournamentStatus.published);
    final result = await c.read(tournamentStatusServiceProvider).change(
          id,
          TournamentStatus.cancelled,
          reason: 'Stadium is not available',
        );
    expect(result.queued, isTrue);

    final ops = await c.read(outboxProvider.future);
    expect(ops.length, 1);
    expect(ops.single.type, 'tournament.status');
    expect(ops.single.payload, {
      'tournament_id': id,
      'from': 'published',
      'to': 'cancelled',
      'reason': 'Stadium is not available',
    });
  });

  test('history keeps the latest 50, newest first', () async {
    final c = await _container(user: _organizer());
    final store = c.read(tournamentStatusStoreProvider);
    for (var i = 0; i < 60; i++) {
      await store.addChange(
        StatusChange(
          id: 'c$i',
          tournamentId: id,
          from: TournamentStatus.draft,
          to: TournamentStatus.pendingApproval,
          reason: 'line $i',
          at: DateTime.utc(2026, 1, 1).add(Duration(minutes: i)),
        ),
      );
    }
    final history = store.history(id);
    expect(history.length, 50);
    expect(history.first.id, 'c59');
    expect(history.last.id, 'c10');
  });

  test('damaged saved data does not crash', () async {
    final c = await _container(
      user: _organizer(),
      initial: {
        'tournament_status_v1_$id': 'weird_value',
        'tournament_status_history_v1_$id': [
          'not json',
          '{"id": 1}',
          '[]',
        ],
        'tournament_status_v1_other': 123,
        'tournament_status_history_v1_other': 'text',
      },
    );
    final store = c.read(tournamentStatusStoreProvider);
    expect(store.status(id), isNull);
    expect(store.history(id), isEmpty);
    expect(store.status('other'), isNull);
    expect(store.history('other'), isEmpty);
    expect(c.read(tournamentStatusProvider(id)), isNull);
    await expectLater(
      c.read(tournamentStatusServiceProvider).change(
            id,
            TournamentStatus.pendingApproval,
          ),
      _denied(StatusChangeDeniedKind.illegalTransition),
    );
  });

  test('StatusChange json round trip and damaged json', () {
    final change = StatusChange(
      id: 'a',
      tournamentId: id,
      from: TournamentStatus.draft,
      to: TournamentStatus.pendingApproval,
      byUserId: 'u1',
      byName: 'Rahim',
      reason: 'Because',
      at: DateTime.utc(2026, 2, 3, 4, 5),
    );
    expect(StatusChange.fromJson(change.toJson()), change);
    expect(StatusChange.fromJson(null), isNull);
    expect(StatusChange.fromJson({'id': 'a'}), isNull);
    expect(
      StatusChange.fromJson({...change.toJson(), 'to': 'bogus'}),
      isNull,
    );
    expect(
      StatusChange.fromJson({...change.toJson(), 'at': 'yesterday'}),
      isNull,
    );
  });
}
