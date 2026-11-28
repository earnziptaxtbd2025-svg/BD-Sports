import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/fixture_data_models.dart';
import '../data/fixture_ports.dart';
import '../data/fixture_repository.dart';
import '../domain/fixture_configuration.dart';
import '../domain/fixture_enums.dart';
import '../domain/fixture_models.dart';
import '../engine/fixture_generator.dart';
import '../engine/fixture_rules.dart';
import '../engine/group_stage_generator.dart';
import '../engine/team_arranger.dart';
import 'fixture_providers.dart';
import 'fixture_wizard_state.dart';

/// Drives the whole generate -> configure -> arrange -> preview -> confirm flow
/// for one tournament. All algorithms live in the pure engine; this class only
/// holds state and calls it.
class FixtureWizardController
    extends FamilyNotifier<FixtureWizardState, String> {
  FixtureRepository get _repo => ref.read(fixtureRepositoryProvider);
  DateTime _now() => ref.read(fixtureClockProvider)();

  @override
  FixtureWizardState build(String arg) {
    Future<void>.microtask(load);
    return FixtureWizardState(tournamentId: arg);
  }

  // ------------------------------------------------------------------ loading

  Future<void> load() async {
    state = state.copyWith(loading: true, loadError: null);
    try {
      final tournament = await _repo.tournament(arg);
      if (tournament == null) {
        state = state.copyWith(loading: false, loadError: FixtureLoadError.notFound);
        return;
      }
      if (!await ref.read(fixtureAccessProvider).canManage(arg)) {
        state = state.copyWith(
          loading: false,
          tournament: tournament,
          loadError: FixtureLoadError.unauthorized,
        );
        return;
      }
      final teams = await _repo.approvedTeams(arg);
      final existing = await _repo.currentFixture(arg);
      final sync = await _repo.syncInfo(arg);
      state = state.copyWith(
        loading: false,
        tournament: tournament,
        eligible: teams,
        selectedIds: <String>[for (final t in teams) t.teamId],
        existing: existing,
        sync: sync,
      );
      await _restoreDraft();
    } on FixtureRemoteException catch (e) {
      state = state.copyWith(
        loading: false,
        loadError: e.failure == FixtureRemoteFailure.unauthorized
            ? FixtureLoadError.unauthorized
            : e.failure == FixtureRemoteFailure.notFound
                ? FixtureLoadError.notFound
                : FixtureLoadError.failed,
      );
    } on Object {
      state = state.copyWith(loading: false, loadError: FixtureLoadError.failed);
    }
  }

  Future<void> refreshSync() async {
    await _repo.refresh(arg);
    final existing = await _repo.currentFixture(arg);
    final sync = await _repo.syncInfo(arg);
    state = state.copyWith(existing: existing, sync: sync);
  }

  Future<void> retrySync() async {
    await _repo.retryFailed(arg);
    state = state.copyWith(
      existing: await _repo.currentFixture(arg),
      sync: await _repo.syncInfo(arg),
    );
  }

  Future<void> _restoreDraft() async {
    final draft = await _repo.loadDraft(arg);
    if (draft == null) return;
    final byId = <String, ApprovedTeam>{for (final t in state.eligible) t.teamId: t};
    final selected = <String>[
      for (final id in draft.selectedTeamIds)
        if (byId.containsKey(id)) id,
    ];
    if (selected.isEmpty) return;
    final ordered = <FixtureTeam>[
      for (final id in draft.orderedTeamIds)
        if (selected.contains(id)) byId[id]!.toFixtureTeam(selected.indexOf(id) + 1),
    ];
    final complete = ordered.length == selected.length;
    state = state.copyWith(
      selectedIds: selected,
      format: draft.format,
      config: draft.configuration,
      arrangement: draft.configuration?.arrangement ?? ArrangementMethod.automatic,
      history: complete
          ? ArrangementHistory<ArrangementValue>.start(
              ArrangementValue(ordered, draft.groups))
          : null,
      plan: complete ? draft.plan : null,
      fixtureId: draft.fixtureId,
    );
  }

  // ------------------------------------------------------------------ selection

  /// Any change to the selection / format / configuration makes the old
  /// arrangement and preview stale.
  void _invalidate({bool keepFormat = true}) {
    state = state.copyWith(
      history: null,
      plan: null,
      issues: const <FixtureIssue>[],
      draftSaved: false,
      justConfirmed: false,
    );
  }

  void toggleTeam(String teamId) {
    final ids = List<String>.of(state.selectedIds);
    if (ids.contains(teamId)) {
      ids.remove(teamId);
    } else if (state.eligible.any((t) => t.teamId == teamId)) {
      ids.add(teamId);
    }
    state = state.copyWith(selectedIds: ids);
    _afterSelectionChange();
  }

  void removeTeam(String teamId) {
    if (!state.selectedIds.contains(teamId)) return;
    state = state.copyWith(
      selectedIds: <String>[
        for (final id in state.selectedIds)
          if (id != teamId) id,
      ],
    );
    _afterSelectionChange();
  }

  void selectAll() {
    state = state.copyWith(selectedIds: <String>[for (final t in state.eligible) t.teamId]);
    _afterSelectionChange();
  }

  void clearSelection() {
    state = state.copyWith(selectedIds: const <String>[]);
    _afterSelectionChange();
  }

  void _afterSelectionChange() {
    final format = state.format;
    if (format != null) {
      state = state.copyWith(config: FixtureDefaults.config(format, state.selectedCount));
    }
    _invalidate();
  }

  // ------------------------------------------------------------- format / config

  void setFormat(FixtureFormat format) {
    state = state.copyWith(
      format: format,
      config: FixtureDefaults.config(format, state.selectedCount)
          .copyWith(arrangement: state.arrangement),
    );
    _invalidate();
  }

  void updateConfig(FixtureConfiguration config) {
    final groupsChanged = config.groupCount != state.config?.groupCount;
    state = state.copyWith(config: config);
    if (groupsChanged) {
      _invalidate();
    } else {
      // Settings such as round-robin type keep the arrangement but need a new plan.
      state = state.copyWith(plan: null, issues: const <FixtureIssue>[], draftSaved: false);
    }
  }

  List<FixtureIssue> configIssues() {
    final config = state.config;
    if (config == null) return const <FixtureIssue>[];
    return FixtureRules.checkConfiguration(config, state.selectedCount);
  }

  // ----------------------------------------------------------------- arrangement

  List<FixtureTeam> _selectedFixtureTeams() => <FixtureTeam>[
        for (var i = 0; i < state.selectedTeams.length; i++)
          state.selectedTeams[i].toFixtureTeam(i + 1),
      ];

  /// Builds the arrangement for the current method if none exists yet.
  void ensureArrangement() {
    if (state.history != null || state.format == null) return;
    final teams = _selectedFixtureTeams();
    final order = state.arrangement == ArrangementMethod.random
        ? TeamArranger.random(teams)
        : TeamArranger.automatic(teams, state.format!);
    state = state.copyWith(
      history: ArrangementHistory<ArrangementValue>.start(ArrangementValue(order, null)),
    );
  }

  void setMethod(ArrangementMethod method) {
    final format = state.format;
    if (format == null) return;
    final teams = _selectedFixtureTeams();
    final current = state.arrangementValue;
    final List<FixtureTeam> order;
    switch (method) {
      case ArrangementMethod.automatic:
        order = TeamArranger.automatic(teams, format);
      case ArrangementMethod.random:
        order = TeamArranger.random(teams);
      case ArrangementMethod.manual:
        order = current?.order ?? TeamArranger.automatic(teams, format);
    }
    state = state.copyWith(
      arrangement: method,
      config: state.config?.copyWith(arrangement: method),
      history: ArrangementHistory<ArrangementValue>.start(
        ArrangementValue(order, method == ArrangementMethod.manual ? current?.groups : null),
      ),
      plan: null,
      issues: const <FixtureIssue>[],
      draftSaved: false,
    );
  }

  /// Explicit random draw; can be repeated and undone.
  void shuffle() {
    ensureArrangement();
    final value = state.arrangementValue;
    if (value == null) return;
    _apply(ArrangementValue(TeamArranger.random(value.order), null), ArrangementMethod.random);
  }

  void move(int from, int to) {
    ensureArrangement();
    final value = state.arrangementValue;
    if (value == null) return;
    _apply(ArrangementValue(TeamArranger.move(value.order, from, to), value.groups),
        ArrangementMethod.manual);
  }

  void swap(int a, int b) {
    ensureArrangement();
    final value = state.arrangementValue;
    if (value == null) return;
    _apply(ArrangementValue(TeamArranger.swap(value.order, a, b), value.groups),
        ArrangementMethod.manual);
  }

  /// Groups as currently arranged (manual groups, or the automatic snake).
  List<List<String>> currentGroups() {
    ensureArrangement();
    final value = state.arrangementValue;
    final count = state.config?.groupCount;
    if (value == null || count == null || count < 1) return const <List<String>>[];
    return value.groups ??
        GroupDistribution.distribute(value.order.map((t) => t.teamId).toList(), count);
  }

  void moveToGroup(String teamId, int targetGroup) {
    final value = state.arrangementValue;
    final groups = currentGroups();
    if (value == null || groups.isEmpty) return;
    _apply(
      ArrangementValue(value.order, TeamArranger.moveToGroup(groups, teamId, targetGroup)),
      ArrangementMethod.manual,
    );
  }

  void _apply(ArrangementValue next, ArrangementMethod method) {
    final history = state.history;
    if (history == null) return;
    state = state.copyWith(
      arrangement: method,
      config: state.config?.copyWith(arrangement: method),
      history: history.apply(next),
      plan: null,
      issues: const <FixtureIssue>[],
      draftSaved: false,
    );
    regenerate();
  }

  void undo() {
    final history = state.history;
    if (history == null || !history.canUndo) return;
    state = state.copyWith(history: history.undo(), draftSaved: false);
    regenerate();
  }

  void resetArrangement() {
    final history = state.history;
    if (history == null) return;
    state = state.copyWith(history: history.reset(), draftSaved: false);
    regenerate();
  }

  // ------------------------------------------------------------------ generation

  /// Rebuilds the preview from the current selection, configuration and
  /// arrangement. Never touches registrations.
  void regenerate() {
    final format = state.format;
    final config = state.config;
    if (format == null || config == null) return;
    ensureArrangement();
    final value = state.arrangementValue;
    if (value == null) return;
    final fixtureId = state.fixtureId ?? FixtureUuid.v4();
    try {
      final plan = _repo.generateLocal(GenerationInput(
        fixtureId: fixtureId,
        tournamentId: arg,
        createdBy: ref.read(fixtureAccessProvider).currentUserId ?? 'local',
        teams: value.order,
        configuration: config.copyWith(arrangement: state.arrangement),
        now: _now(),
        groups: value.groups,
      ));
      state = state.copyWith(plan: plan, issues: const <FixtureIssue>[], fixtureId: fixtureId);
    } on FixtureGenerationException catch (e) {
      state = state.copyWith(plan: null, issues: e.issues, fixtureId: fixtureId);
    }
  }

  // ----------------------------------------------------------------------- saving

  Future<void> saveDraft() async {
    final value = state.arrangementValue;
    await _repo.saveDraft(FixtureDraft(
      tournamentId: arg,
      selectedTeamIds: state.selectedIds,
      orderedTeamIds: <String>[
        for (final t in value?.order ?? const <FixtureTeam>[]) t.teamId,
      ],
      format: state.format,
      configuration: state.config,
      groups: value?.groups,
      plan: state.plan,
      fixtureId: state.fixtureId,
      updatedAt: _now().toUtc(),
    ));
    state = state.copyWith(draftSaved: true);
  }

  /// Call only after the organizer pressed the confirmation dialog.
  /// Returns true when the fixture was confirmed locally.
  Future<bool> confirm({required bool replace}) async {
    final plan = state.plan;
    if (plan == null || state.busy) return false;
    final blockers = FixtureRules.checkSave(
      organizerConfirmed: true,
      hasConfirmedFixture: state.hasExisting,
      replaceConfirmed: replace,
    );
    if (blockers.isNotEmpty) {
      state = state.copyWith(issues: blockers);
      return false;
    }
    state = state.copyWith(busy: true);
    try {
      final confirmed = await _repo.confirm(plan, replace: replace);
      state = state.copyWith(
        busy: false,
        existing: confirmed,
        sync: await _repo.syncInfo(arg),
        plan: null,
        history: null,
        fixtureId: null,
        issues: const <FixtureIssue>[],
        justConfirmed: true,
      );
      return true;
    } on FixtureRuleException catch (e) {
      state = state.copyWith(busy: false, issues: e.issues);
      return false;
    } on Object {
      state = state.copyWith(
        busy: false,
        issues: const <FixtureIssue>[FixtureIssue(FixtureIssueCode.invalidFixture)],
      );
      return false;
    }
  }

  void acknowledgeConfirmed() {
    state = state.copyWith(justConfirmed: false, draftSaved: false);
  }
}
