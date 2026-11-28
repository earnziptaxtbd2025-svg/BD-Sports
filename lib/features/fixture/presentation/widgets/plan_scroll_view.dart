import 'package:flutter/material.dart';

import '../../domain/fixture.dart';
import '../../domain/fixture_enums.dart';
import '../fixture_ui_kit.dart';
import '../l10n/fixture_strings.dart';
import 'plan_views.dart';

enum PlanTab { bracket, rounds, groups }

/// Scrollable plan with Bracket / Rounds / Groups tabs. [header] and [footer]
/// scroll with the content. Rounds are lazy slivers.
class PlanScrollView extends StatefulWidget {
  const PlanScrollView({
    super.key,
    required this.plan,
    this.header = const <Widget>[],
    this.footer = const <Widget>[],
  });

  final FixturePlan plan;
  final List<Widget> header;
  final List<Widget> footer;

  static List<PlanTab> tabsFor(FixtureFormat format) => switch (format) {
        FixtureFormat.knockout || FixtureFormat.doubleElimination => const <PlanTab>[
            PlanTab.bracket,
            PlanTab.rounds,
          ],
        FixtureFormat.league => const <PlanTab>[PlanTab.rounds],
        FixtureFormat.groupStage => const <PlanTab>[PlanTab.groups, PlanTab.rounds],
        FixtureFormat.groupKnockout => const <PlanTab>[
            PlanTab.groups,
            PlanTab.rounds,
            PlanTab.bracket,
          ],
      };

  @override
  State<PlanScrollView> createState() => _PlanScrollViewState();
}

class _PlanScrollViewState extends State<PlanScrollView> {
  PlanTab? _tab;

  @override
  Widget build(BuildContext context) {
    final s = FixtureStrings.of(context);
    final tabs = PlanScrollView.tabsFor(widget.plan.fixture.format);
    final tab = tabs.contains(_tab) ? _tab! : tabs.first;
    String label(PlanTab t) => switch (t) {
          PlanTab.bracket => s.t('fixture.preview.bracketTab'),
          PlanTab.rounds => s.t('fixture.preview.roundsTab'),
          PlanTab.groups => s.t('fixture.preview.groupsTab'),
        };
    final Widget content = switch (tab) {
      PlanTab.rounds => RoundsSliver(plan: widget.plan),
      PlanTab.bracket => SliverToBoxAdapter(child: BracketView(plan: widget.plan)),
      PlanTab.groups => SliverToBoxAdapter(child: GroupsView(plan: widget.plan)),
    };
    return CustomScrollView(
      slivers: <Widget>[
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(FxSpace.lg, FxSpace.lg, FxSpace.lg, 0),
          sliver: SliverList(delegate: SliverChildListDelegate(widget.header)),
        ),
        if (tabs.length > 1)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(FxSpace.lg, FxSpace.md, FxSpace.lg, 0),
            sliver: SliverToBoxAdapter(
              child: Wrap(
                spacing: FxSpace.sm,
                runSpacing: FxSpace.sm,
                children: <Widget>[
                  for (final t in tabs)
                    ChoiceChip(
                      key: ValueKey<String>('tab-${t.name}'),
                      label: Text(label(t)),
                      selected: t == tab,
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      onSelected: (_) => setState(() => _tab = t),
                    ),
                ],
              ),
            ),
          ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: FxSpace.lg),
          sliver: content is SliverToBoxAdapter || content is RoundsSliver
              ? content
              : SliverToBoxAdapter(child: content),
        ),
        SliverPadding(
          padding: const EdgeInsets.all(FxSpace.lg),
          sliver: SliverList(delegate: SliverChildListDelegate(widget.footer)),
        ),
      ],
    );
  }
}
