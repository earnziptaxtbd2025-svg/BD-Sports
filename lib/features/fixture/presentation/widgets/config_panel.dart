import 'package:flutter/material.dart';

import '../../domain/fixture_configuration.dart';
import '../../domain/fixture_enums.dart';
import '../../engine/fixture_rules.dart';
import '../fixture_ui_kit.dart';
import '../l10n/fixture_strings.dart';

/// Shows only the settings that exist for the chosen format.
class ConfigPanel extends StatelessWidget {
  const ConfigPanel({
    super.key,
    required this.config,
    required this.teamCount,
    required this.onChanged,
    required this.onMethodChanged,
  });

  final FixtureConfiguration config;
  final int teamCount;
  final ValueChanged<FixtureConfiguration> onChanged;
  final ValueChanged<ArrangementMethod> onMethodChanged;

  @override
  Widget build(BuildContext context) {
    final s = FixtureStrings.of(context);
    final format = config.format;
    final children = <Widget>[];

    if (format == FixtureFormat.league) {
      children
        ..add(FxSectionTitle(s.t('fixture.config.roundRobin')))
        ..add(_choice<RoundRobinType>(
          context,
          values: RoundRobinType.values,
          current: config.roundRobin,
          label: (v) => s.t(v == RoundRobinType.single
              ? 'fixture.config.single'
              : 'fixture.config.double'),
          onSelected: (v) => onChanged(config.copyWith(roundRobin: v)),
        ));
      if (teamCount.isOdd) {
        children.add(Padding(
          padding: const EdgeInsets.only(top: FxSpace.sm),
          child: Text(s.t('fixture.config.byeNote'), style: Theme.of(context).textTheme.bodySmall),
        ));
      }
    }

    if (format.hasGroups) {
      final maxGroups = (teamCount ~/ 2).clamp(2, FixtureRules.maxGroups).toInt();
      final groups = (config.groupCount ?? 2).clamp(2, maxGroups).toInt();
      children
        ..add(FxSectionTitle(s.t('fixture.config.groups')))
        ..add(_Stepper(
          keyPrefix: 'groups',
          value: groups,
          min: 2,
          max: maxGroups,
          display: s.number(groups),
          onChanged: (v) => onChanged(config.copyWith(groupCount: v)),
        ))
        ..add(Padding(
          padding: const EdgeInsets.only(top: FxSpace.sm),
          child: Text(
            s.t('fixture.config.groupSizes', {'sizes': _sizes(teamCount, groups, s)}),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ));
    }

    if (format == FixtureFormat.groupKnockout) {
      final groups = config.groupCount ?? 2;
      final smallest = groups == 0 ? 0 : teamCount ~/ groups;
      final maxQ = (smallest - 1).clamp(1, 8).toInt();
      final q = (config.qualifiersPerGroup ?? 1).clamp(1, maxQ).toInt();
      children
        ..add(FxSectionTitle(s.t('fixture.config.qualifiers')))
        ..add(_Stepper(
          keyPrefix: 'qualifiers',
          value: q,
          min: 1,
          max: maxQ,
          display: s.number(q),
          onChanged: (v) => onChanged(config.copyWith(qualifiersPerGroup: v)),
        ));
    }

    if (format == FixtureFormat.doubleElimination) {
      children.add(Padding(
        padding: const EdgeInsets.only(top: FxSpace.lg),
        child: FxCard(
          child: Row(
            children: <Widget>[
              const Icon(Icons.info_outline),
              const SizedBox(width: FxSpace.md),
              Expanded(child: Text(s.t('fixture.config.deInfo'))),
            ],
          ),
        ),
      ));
    }

    children
      ..add(FxSectionTitle(s.t('fixture.config.arrangement')))
      ..add(Column(
        children: <Widget>[
          for (final m in ArrangementMethod.values)
            Padding(
              padding: const EdgeInsets.only(bottom: FxSpace.sm),
              child: FxCard(
                key: ValueKey<String>('method-${m.wire}'),
                selected: config.arrangement == m,
                onTap: () => onMethodChanged(m),
                semanticsLabel: s.methodName(m),
                child: Row(
                  children: <Widget>[
                    Icon(config.arrangement == m
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off),
                    const SizedBox(width: FxSpace.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(s.methodName(m), style: Theme.of(context).textTheme.titleSmall),
                          Text(s.methodDescription(m),
                              style: Theme.of(context).textTheme.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ));

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
  }

  static String _sizes(int teams, int groups, FixtureStrings s) {
    if (groups < 1) return '';
    final base = teams ~/ groups, extra = teams % groups;
    return <String>[
      for (var i = 0; i < groups; i++) s.number(base + (i < extra ? 1 : 0)),
    ].join(' / ');
  }

  Widget _choice<T>(
    BuildContext context, {
    required List<T> values,
    required T current,
    required String Function(T) label,
    required ValueChanged<T> onSelected,
  }) {
    return Column(
      children: <Widget>[
        for (final v in values)
          Padding(
            padding: const EdgeInsets.only(bottom: FxSpace.sm),
            child: FxCard(
              key: ValueKey<String>('choice-$v'),
              selected: v == current,
              onTap: () => onSelected(v),
              semanticsLabel: label(v),
              child: Row(
                children: <Widget>[
                  Icon(v == current ? Icons.radio_button_checked : Icons.radio_button_off),
                  const SizedBox(width: FxSpace.md),
                  Expanded(child: Text(label(v))),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.keyPrefix,
    required this.value,
    required this.min,
    required this.max,
    required this.display,
    required this.onChanged,
  });

  final String keyPrefix;
  final int value;
  final int min;
  final int max;
  final String display;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        IconButton.filledTonal(
          key: ValueKey<String>('$keyPrefix-minus'),
          tooltip: '−',
          constraints: const BoxConstraints(minWidth: FxSpace.minTouch, minHeight: FxSpace.minTouch),
          onPressed: value > min ? () => onChanged(value - 1) : null,
          icon: const Icon(Icons.remove),
        ),
        Expanded(
          child: Semantics(
            liveRegion: true,
            child: Text(
              display,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
        ),
        IconButton.filledTonal(
          key: ValueKey<String>('$keyPrefix-plus'),
          tooltip: '+',
          constraints: const BoxConstraints(minWidth: FxSpace.minTouch, minHeight: FxSpace.minTouch),
          onPressed: value < max ? () => onChanged(value + 1) : null,
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}
