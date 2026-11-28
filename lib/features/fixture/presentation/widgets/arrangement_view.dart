import 'package:flutter/material.dart';

import '../../domain/fixture_enums.dart';
import '../../domain/fixture_models.dart';
import '../fixture_ui_kit.dart';
import '../l10n/fixture_strings.dart';
import 'team_widgets.dart';

/// Editable arrangement. Bracket / league formats show an ordered, draggable
/// list (slot = position). Group formats show the groups with a move-to-group
/// menu per team. Every action also has a button, so nothing needs a gesture.
class ArrangementView extends StatelessWidget {
  const ArrangementView({
    super.key,
    required this.format,
    required this.order,
    required this.groups,
    required this.onMove,
    required this.onSwap,
    required this.onMoveToGroup,
  });

  final FixtureFormat format;
  final List<FixtureTeam> order;

  /// Team ids per group; only used when [format] has groups.
  final List<List<String>> groups;
  final void Function(int from, int to) onMove;
  final void Function(int a, int b) onSwap;
  final void Function(String teamId, int group) onMoveToGroup;

  @override
  Widget build(BuildContext context) {
    return format.hasGroups ? _groupView(context) : _orderView(context);
  }

  Widget _orderView(BuildContext context) {
    final s = FixtureStrings.of(context);
    return ReorderableListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      itemCount: order.length,
      onReorder: (oldIndex, newIndex) {
        final target = newIndex > oldIndex ? newIndex - 1 : newIndex;
        if (target != oldIndex) onMove(oldIndex, target);
      },
      itemBuilder: (context, index) {
        final team = order[index];
        return Padding(
          key: ValueKey<String>('slot-${team.teamId}'),
          padding: const EdgeInsets.only(bottom: FxSpace.sm),
          child: FxCard(
            padding: const EdgeInsets.symmetric(horizontal: FxSpace.sm, vertical: FxSpace.xs),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 36,
                  child: Semantics(
                    label: s.t('fixture.arrange.slot', {'n': index + 1}),
                    child: Text(
                      s.number(index + 1),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                ),
                TeamAvatar(name: team.teamName, size: 32),
                const SizedBox(width: FxSpace.sm),
                Expanded(
                  child: Text(team.teamName, style: Theme.of(context).textTheme.titleSmall),
                ),
                _IconAction(
                  keyName: 'up-$index',
                  tooltip: s.t('fixture.arrange.moveUp', {'team': team.teamName}),
                  icon: Icons.arrow_upward,
                  onPressed: index > 0 ? () => onMove(index, index - 1) : null,
                ),
                _IconAction(
                  keyName: 'down-$index',
                  tooltip: s.t('fixture.arrange.moveDown', {'team': team.teamName}),
                  icon: Icons.arrow_downward,
                  onPressed: index < order.length - 1 ? () => onMove(index, index + 1) : null,
                ),
                _IconAction(
                  keyName: 'swap-$index',
                  tooltip: s.t('fixture.arrange.swap'),
                  icon: Icons.swap_vert,
                  onPressed: order.length > 1 ? () => _pickSwap(context, index) : null,
                ),
                ReorderableDragStartListener(
                  index: index,
                  child: const SizedBox(
                    width: FxSpace.minTouch,
                    height: FxSpace.minTouch,
                    child: Icon(Icons.drag_handle),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickSwap(BuildContext context, int index) async {
    final s = FixtureStrings.of(context);
    final picked = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: FxSpace.lg),
              child: Text(
                s.t('fixture.arrange.swapWith', {'team': order[index].teamName}),
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: order.length,
                itemBuilder: (_, i) => i == index
                    ? const SizedBox.shrink()
                    : ListTile(
                        minVerticalPadding: FxSpace.md,
                        leading: TeamAvatar(name: order[i].teamName, size: 32),
                        title: Text(order[i].teamName),
                        subtitle: Text(s.t('fixture.arrange.slot', {'n': i + 1})),
                        onTap: () => Navigator.of(ctx).pop(i),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
    if (picked != null) onSwap(index, picked);
  }

  Widget _groupView(BuildContext context) {
    final s = FixtureStrings.of(context);
    final byId = <String, FixtureTeam>{for (final t in order) t.teamId: t};
    return Column(
      children: <Widget>[
        for (var g = 0; g < groups.length; g++)
          Padding(
            padding: const EdgeInsets.only(bottom: FxSpace.md),
            child: FxCard(
              key: ValueKey<String>('group-$g'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Semantics(
                    header: true,
                    child: Text(
                      s.t('fixture.arrange.group', {'name': String.fromCharCode(0x41 + g)}),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  const SizedBox(height: FxSpace.sm),
                  for (final id in groups[g])
                    Row(
                      key: ValueKey<String>('gteam-$id'),
                      children: <Widget>[
                        TeamAvatar(name: byId[id]?.teamName ?? '', size: 32),
                        const SizedBox(width: FxSpace.sm),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: FxSpace.sm),
                            child: Text(byId[id]?.teamName ?? ''),
                          ),
                        ),
                        PopupMenuButton<int>(
                          tooltip: s.t('fixture.arrange.moveToGroup'),
                          constraints: const BoxConstraints(minWidth: 160),
                          icon: const Icon(Icons.drive_file_move_outlined),
                          onSelected: (target) => onMoveToGroup(id, target),
                          itemBuilder: (_) => <PopupMenuEntry<int>>[
                            for (var t = 0; t < groups.length; t++)
                              if (t != g)
                                PopupMenuItem<int>(
                                  value: t,
                                  height: FxSpace.minTouch,
                                  child: Text(s.t('fixture.arrange.group',
                                      {'name': String.fromCharCode(0x41 + t)})),
                                ),
                          ],
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _IconAction extends StatelessWidget {
  const _IconAction({
    required this.keyName,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String keyName;
  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: ValueKey<String>(keyName),
      tooltip: tooltip,
      constraints: const BoxConstraints(minWidth: FxSpace.minTouch, minHeight: FxSpace.minTouch),
      onPressed: onPressed,
      icon: Icon(icon),
    );
  }
}
