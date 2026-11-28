import 'package:bd_sports/features/fixture/data/fixture_data_models.dart';
import 'package:bd_sports/features/fixture/data/fixture_demo.dart';
import 'package:bd_sports/features/fixture/data/fixture_outbox.dart';
import 'package:bd_sports/features/fixture/data/fixture_ports.dart';
import 'package:bd_sports/features/fixture/data/fixture_repository.dart';
import 'package:bd_sports/features/fixture/data/local_fixture_repository.dart';
import 'package:bd_sports/features/fixture/fixture.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fixture_test_support.dart';

({
  OfflineFirstFixtureRepository repo,
  DemoFixtureRemote remote,
  StoreFixtureOutbox outbox,
  MemoryKeyValueStore store,
}) _make() {
  final store = MemoryKeyValueStore();
  final remote = DemoFixtureRemote();
  final outbox = StoreFixtureOutbox(store);
  final repo = OfflineFirstFixtureRepository(
    local: LocalFixtureRepository(store),
    remote: remote,
    outbox: outbox,
    clock: () => testNow,
  );
  return (repo: repo, remote: remote, outbox: outbox, store: store);
}

Future<void> _settle(OfflineFirstFixtureRepository repo) async {
  await pumpEventQueue();
  await repo.syncPending();
  await pumpEventQueue();
}

void main() {
  group('confirm is local-first', () {
    test('saves immediately as version 1 and queues one operation', () async {
      final h = _make();
      h.remote.offline = true;
      final plan = generate(8, cfg(FixtureFormat.knockout));
      final saved = await h.repo.confirm(plan, replace: false);
      expect(saved.fixture.status, FixtureStatus.confirmed);
      expect(saved.fixture.version, 1);
      expect((await h.repo.currentFixture('tour1'))?.fixture.id, saved.fixture.id);
      expect((await h.outbox.all()).length, 1);
    });

    test('works offline and syncs later (pending -> synced)', () async {
      final h = _make();
      h.remote.offline = true;
      await h.repo.confirm(generate(8, cfg(FixtureFormat.knockout)), replace: false);
      await _settle(h.repo);
      expect((await h.repo.syncInfo('tour1')).state, FixtureSyncState.pending);

      h.remote.offline = false;
      await _settle(h.repo);
      expect((await h.repo.syncInfo('tour1')).state, FixtureSyncState.synced);
      expect(await h.outbox.all(), isEmpty);
      expect(await h.remote.loadFixture('tour1'), isNotNull);
    });

    test('a retried operation never duplicates the fixture on the server', () async {
      final h = _make();
      final plan = generate(8, cfg(FixtureFormat.knockout));
      final saved = await h.repo.confirm(plan, replace: false);
      await _settle(h.repo);
      final again = await h.remote.confirm(saved.fixture.id, saved);
      expect(again.fixture.id, saved.fixture.id);
      expect((await h.remote.loadFixture('tour1'))?.fixture.version, 1);
    });
  });

  group('existing fixture', () {
    test('cannot be replaced without explicit confirmation', () async {
      final h = _make();
      await h.repo.confirm(generate(8, cfg(FixtureFormat.knockout)), replace: false);
      await expectLater(
        h.repo.confirm(generate(8, cfg(FixtureFormat.knockout)), replace: false),
        throwsA(isA<FixtureRuleException>().having(
          (e) => e.issues.map((i) => i.code),
          'codes',
          contains(FixtureIssueCode.existingFixtureNeedsConfirmation),
        )),
      );
      expect((await h.repo.versions('tour1')).length, 1);
    });

    test('replace creates version 2 and keeps version 1 as history', () async {
      final h = _make();
      await h.repo.confirm(generate(8, cfg(FixtureFormat.knockout)), replace: false);
      await _settle(h.repo);
      final next = FixtureGenerator.generate(GenerationInput(
        fixtureId: 'fx2',
        tournamentId: 'tour1',
        createdBy: 'u1',
        teams: makeTeams(8).reversed.toList(),
        configuration: cfg(FixtureFormat.knockout),
        now: testNow,
      ));
      final v2 = await h.repo.confirm(next, replace: true);
      await _settle(h.repo);
      expect(v2.fixture.version, 2);
      final versions = await h.repo.versions('tour1');
      expect(versions.map((p) => p.fixture.version).toSet(), <int>{1, 2});
      expect(
        versions.where((p) => p.fixture.status == FixtureStatus.confirmed).length,
        1,
      );
      expect((await h.repo.currentFixture('tour1'))?.fixture.version, 2);
    });
  });

  group('drafts', () {
    test('round trip and cleared after confirmation', () async {
      final h = _make();
      final plan = generate(8, cfg(FixtureFormat.knockout));
      final draft = FixtureDraft(
        tournamentId: 'tour1',
        selectedTeamIds: <String>[for (final t in plan.teams) t.teamId],
        orderedTeamIds: <String>[for (final t in plan.teams) t.teamId],
        format: FixtureFormat.knockout,
        configuration: cfg(FixtureFormat.knockout),
        plan: plan,
        fixtureId: plan.fixture.id,
        updatedAt: testNow,
      );
      await h.repo.saveDraft(draft);
      final loaded = await h.repo.loadDraft('tour1');
      expect(loaded?.selectedTeamIds, draft.selectedTeamIds);
      expect(loaded?.plan, plan);
      await h.repo.confirm(plan, replace: false);
      expect(await h.repo.loadDraft('tour1'), isNull);
    });

    test('corrupt stored draft is ignored instead of crashing', () async {
      final h = _make();
      await h.store.write('fixture.v1.draft.tour1', '{not json');
      expect(await h.repo.loadDraft('tour1'), isNull);
    });
  });

  group('demo remote', () {
    test('never needs the real backend and knows its tournaments', () async {
      final remote = DemoFixtureRemote();
      final list = await remote.loadManagedTournaments();
      expect(list.map((t) => t.id), containsAll(<String>['demo-8', 'demo-16', 'demo-32']));
      expect((await remote.loadApprovedTeams('demo-16')).length, 16);
      expect(
        () => remote.loadApprovedTeams('missing'),
        throwsA(isA<FixtureRemoteException>()),
      );
    });
  });
}
