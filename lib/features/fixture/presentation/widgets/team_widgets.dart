import 'package:flutter/material.dart';

import '../../data/fixture_data_models.dart';
import '../fixture_ui_kit.dart';
import '../l10n/fixture_strings.dart';

/// Round avatar with the team's initials (logo loading stays in the host app).
class TeamAvatar extends StatelessWidget {
  const TeamAvatar({super.key, required this.name, this.size = 40});

  final String name;
  final double size;

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    final first = String.fromCharCode(parts.first.runes.first);
    if (parts.length == 1) return first.toUpperCase();
    final second = String.fromCharCode(parts[1].runes.first);
    return (first + second).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: CircleAvatar(
        radius: size / 2,
        backgroundColor: scheme.secondaryContainer,
        child: Text(
          _initials,
          style: TextStyle(
            color: scheme.onSecondaryContainer,
            fontWeight: FontWeight.w700,
            fontSize: size * 0.36,
          ),
        ),
      ),
    );
  }
}

/// Selectable list of approved teams. Uses a lazy [ListView.builder] so 64+
/// teams stay smooth.
class TeamSelectionList extends StatelessWidget {
  const TeamSelectionList({
    super.key,
    required this.teams,
    required this.selectedIds,
    required this.onToggle,
  });

  final List<ApprovedTeam> teams;
  final List<String> selectedIds;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    final s = FixtureStrings.of(context);
    final selected = selectedIds.toSet();
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: teams.length,
      separatorBuilder: (_, __) => const SizedBox(height: FxSpace.sm),
      itemBuilder: (context, index) {
        final team = teams[index];
        final isSelected = selected.contains(team.teamId);
        final subtitle = <String>[
          if (team.location != null && team.location!.isNotEmpty) team.location!,
          if (team.playerCount != null) '${s.number(team.playerCount!)} ' '👤',
        ].join(' · ');
        return FxCard(
          key: ValueKey<String>('team-${team.teamId}'),
          selected: isSelected,
          onTap: () => onToggle(team.teamId),
          padding: const EdgeInsets.symmetric(horizontal: FxSpace.md, vertical: FxSpace.sm),
          semanticsLabel: s.t(
            isSelected ? 'fixture.a11y.teamSelected' : 'fixture.a11y.teamNotSelected',
            {'team': team.name},
          ),
          child: Row(
            children: <Widget>[
              TeamAvatar(name: team.name),
              const SizedBox(width: FxSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(team.name, style: Theme.of(context).textTheme.titleSmall),
                    if (subtitle.isNotEmpty)
                      Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              Icon(
                isSelected ? Icons.check_circle : Icons.circle_outlined,
                color: isSelected
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.outline,
              ),
            ],
          ),
        );
      },
    );
  }
}
