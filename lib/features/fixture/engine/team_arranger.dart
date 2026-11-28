import 'dart:math';

import '../domain/fixture_enums.dart';
import '../domain/fixture_models.dart';
import 'seeding.dart';

/// Team ordering operations: automatic, random draw and manual edits.
/// Every method returns a NEW list and never changes the selected team set.
abstract final class TeamArranger {
  /// Deterministic: sorted by seed (selection order), then by id. Bracket
  /// formats are then placed with standard seeding so the top seeds cannot
  /// meet before the final.
  static List<FixtureTeam> automatic(
    List<FixtureTeam> teams,
    FixtureFormat format,
  ) {
    final sorted = List<FixtureTeam>.of(teams)
      ..sort((a, b) {
        final bySeed = a.seed.compareTo(b.seed);
        return bySeed != 0 ? bySeed : a.teamId.compareTo(b.teamId);
      });
    if (format.isBracket && Seeding.isPowerOfTwo(sorted.length)) {
      final order = Seeding.standardOrder(sorted.length);
      return <FixtureTeam>[for (final seed in order) sorted[seed - 1]];
    }
    return sorted;
  }

  /// Explicit random draw (Fisher-Yates). Uses [Random.secure] unless a
  /// seeded [random] is supplied (tests).
  static List<FixtureTeam> random(List<FixtureTeam> teams, {Random? random}) {
    final rng = random ?? Random.secure();
    final shuffled = List<FixtureTeam>.of(teams);
    for (var i = shuffled.length - 1; i > 0; i--) {
      final j = rng.nextInt(i + 1);
      final tmp = shuffled[i];
      shuffled[i] = shuffled[j];
      shuffled[j] = tmp;
    }
    return shuffled;
  }

  /// Move-up / move-down / drag-and-drop: moves the item at [from] to [to].
  static List<T> move<T>(List<T> items, int from, int to) {
    if (from < 0 || from >= items.length || to < 0 || to >= items.length) {
      return List<T>.of(items);
    }
    final copy = List<T>.of(items);
    final item = copy.removeAt(from);
    copy.insert(to, item);
    return copy;
  }

  /// Swap two positions (first-round pairings are changed this way).
  static List<T> swap<T>(List<T> items, int a, int b) {
    if (a < 0 || b < 0 || a >= items.length || b >= items.length) {
      return List<T>.of(items);
    }
    final copy = List<T>.of(items);
    final tmp = copy[a];
    copy[a] = copy[b];
    copy[b] = tmp;
    return copy;
  }

  /// Moves [teamId] into group [target] (optionally at [index]).
  static List<List<String>> moveToGroup(
    List<List<String>> groups,
    String teamId,
    int target, {
    int? index,
  }) {
    if (target < 0 || target >= groups.length) {
      return <List<String>>[for (final g in groups) List<String>.of(g)];
    }
    final copy = <List<String>>[
      for (final g in groups) <String>[...g.where((id) => id != teamId)],
    ];
    final at = (index ?? copy[target].length).clamp(0, copy[target].length).toInt();
    copy[target].insert(at, teamId);
    return copy;
  }
}

/// Immutable undo / reset history for a manual arrangement of any value type
/// (an ordered team list, or the list of groups).
class ArrangementHistory<T> {
  const ArrangementHistory._(this.initial, this.current, this._past);

  factory ArrangementHistory.start(T initial) =>
      ArrangementHistory<T>._(initial, initial, const <Object?>[]);

  final T initial;
  final T current;
  final List<Object?> _past;

  bool get canUndo => _past.isNotEmpty;
  bool get canReset => _past.isNotEmpty;

  ArrangementHistory<T> apply(T next) =>
      ArrangementHistory<T>._(initial, next, <Object?>[..._past, current]);

  /// Undo the latest arrangement change.
  ArrangementHistory<T> undo() {
    if (_past.isEmpty) return this;
    return ArrangementHistory<T>._(
      initial,
      _past.last as T,
      _past.sublist(0, _past.length - 1),
    );
  }

  /// Back to the arrangement the editor started with.
  ArrangementHistory<T> reset() => ArrangementHistory<T>.start(initial);
}
