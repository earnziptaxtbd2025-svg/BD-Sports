import '../../domain/fixture.dart';
import '../../domain/fixture_models.dart';
import '../../domain/fixture_enums.dart';
import '../../domain/team_source.dart';
import '../l10n/fixture_strings.dart';

/// Turns a match slot into display text: a team name, or a placeholder such
/// as "Winner of match 3" / "Group A #1" when the team is not known yet.
class SlotLabeler {
  SlotLabeler(this.plan, this.strings)
      : _teams = <String, FixtureTeam>{for (final t in plan.teams) t.teamId: t},
        _matchNumbers = <String, int>{
          for (final r in plan.rounds)
            for (final m in r.matches) m.id: m.matchNumber,
        },
        _groups = <String, FixtureGroup>{for (final g in plan.groups) g.id: g};

  final FixturePlan plan;
  final FixtureStrings strings;
  final Map<String, FixtureTeam> _teams;
  final Map<String, int> _matchNumbers;
  final Map<String, FixtureGroup> _groups;

  String teamName(String? teamId) => teamId == null ? '' : (_teams[teamId]?.teamName ?? '');

  String slot(String? teamId, TeamSource source) {
    if (teamId != null) {
      final name = _teams[teamId]?.teamName;
      if (name != null && name.isNotEmpty) return name;
    }
    switch (source.type) {
      case SourceType.team:
        final name = _teams[source.teamId]?.teamName;
        return name ?? strings.t('fixture.match.tbd');
      case SourceType.winnerOf:
        final n = _matchNumbers[source.matchId];
        return n == null
            ? strings.t('fixture.match.tbd')
            : strings.t('fixture.slot.winnerOf', {'n': n});
      case SourceType.loserOf:
        final n = _matchNumbers[source.matchId];
        return n == null
            ? strings.t('fixture.match.tbd')
            : strings.t('fixture.slot.loserOf', {'n': n});
      case SourceType.groupPosition:
        final group = _groups[source.groupId];
        return strings.t('fixture.slot.groupPosition', {
          'group': group?.name ?? '?',
          'pos': source.position ?? '?',
        });
    }
  }

  String slotA(FixtureMatch m) => slot(m.teamAId, m.teamASource);
  String slotB(FixtureMatch m) => slot(m.teamBId, m.teamBSource);

  bool isPlaceholder(String? teamId, TeamSource source) =>
      teamId == null && source.type != SourceType.team;

  String semantics(FixtureMatch m) => strings.t('fixture.a11y.match', {
        'n': m.matchNumber,
        'a': slotA(m),
        'b': slotB(m),
      });
}
