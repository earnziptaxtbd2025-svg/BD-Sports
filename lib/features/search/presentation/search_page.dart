import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_badge.dart';
import '../application/search_notifier.dart';
import '../application/search_state.dart';
import '../domain/search_filters.dart';
import '../domain/search_models.dart';
import 'result_cards.dart';
import 'search_field.dart';
import 'search_filter_sheet.dart';
import 'search_format.dart';
import 'search_states.dart';

/// Search & Filter screen (Step 1.6).
/// [onOpenTournament] and [onOpenTeam] open the existing detail pages.
/// When they are null the cards are not tappable.
class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key, this.onOpenTournament, this.onOpenTeam});

  final void Function(TournamentSearchItem item)? onOpenTournament;
  final void Function(TeamSearchItem item)? onOpenTeam;

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final pos = _scroll.position;
    if (pos.pixels >= pos.maxScrollExtent - 320) {
      ref.read(searchProvider.notifier).loadMore();
    }
  }

  Future<void> _openFilters() async {
    FocusScope.of(context).unfocus();
    final state = ref.read(searchProvider);
    final result = await showSearchFilterSheet(
      context,
      initial: state.filters,
      category: state.category,
    );
    if (result == null || !mounted) return;
    ref.read(searchProvider.notifier).applyFilters(result);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final notifier = ref.read(searchProvider.notifier);
    return Scaffold(
      backgroundColor: p.bgBase,
      appBar: AppBar(
        backgroundColor: p.bgBase,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: p.textPrimary),
        title: Text(
          context.s.srTitle,
          style: context.appText.heading.copyWith(color: p.textPrimary),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenH,
              ),
              child: _TopBar(
                onFilters: _openFilters,
                onChanged: notifier.setQuery,
                onSubmitted: notifier.submit,
                onCleared: () {
                  notifier.setQuery('');
                  notifier.submit();
                },
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            const _CategoryTabs(),
            const _ActiveChips(),
            Expanded(
              child: _Results(
                controller: _scroll,
                onOpenTournament: widget.onOpenTournament,
                onOpenTeam: widget.onOpenTeam,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends ConsumerWidget {
  const _TopBar({
    required this.onFilters,
    required this.onChanged,
    required this.onSubmitted,
    required this.onCleared,
  });

  final VoidCallback onFilters;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmitted;
  final VoidCallback onCleared;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final s = context.s;
    final bn = isBangla(context);
    final loading = ref.watch(
      searchProvider.select(
        (st) => (st.category == SearchCategory.tournaments
                ? st.tournaments.phase
                : st.teams.phase) ==
            SearchPhase.loading,
      ),
    );
    final count = ref.watch(
      searchProvider.select((st) => st.filters.activeCount(st.category)),
    );
    final initialText = ref.read(searchProvider).query;

    return Row(
      children: [
        Expanded(
          child: SearchField(
            initialText: initialText,
            isLoading: loading,
            onChanged: onChanged,
            onSubmitted: onSubmitted,
            onCleared: onCleared,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Semantics(
          button: true,
          label: s.srFiltersWithCount(localizeDigits('$count', bangla: bn)),
          child: ExcludeSemantics(
            child: InkWell(
              borderRadius: AppRadius.pillAll,
              onTap: onFilters,
              child: SizedBox(
                width: AppSpacing.minTap + 4,
                height: AppSpacing.minTap + 4,
                child: Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: AppSpacing.minTap,
                      height: AppSpacing.minTap,
                      decoration: BoxDecoration(
                        color: count > 0 ? p.accent.withAlpha(40) : p.surface,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: count > 0 ? p.accent : p.border,
                        ),
                      ),
                      child: Icon(Icons.tune, color: p.textPrimary),
                    ),
                    if (count > 0)
                      Positioned(
                        top: -2,
                        right: -2,
                        child: AppBadge(
                          label: localizeDigits('$count', bangla: bn),
                          tone: AppBadgeTone.success,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CategoryTabs extends ConsumerWidget {
  const _CategoryTabs();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final current = ref.watch(searchProvider.select((st) => st.category));
    final notifier = ref.read(searchProvider.notifier);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
      child: Row(
        children: [
          Expanded(
            child: _Tab(
              label: s.srTournaments,
              icon: Icons.emoji_events_outlined,
              selected: current == SearchCategory.tournaments,
              onTap: () => notifier.setCategory(SearchCategory.tournaments),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: _Tab(
              label: s.srTeams,
              icon: Icons.groups_outlined,
              selected: current == SearchCategory.teams,
              onTap: () => notifier.setCategory(SearchCategory.teams),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: ExcludeSemantics(
        child: InkWell(
          borderRadius: AppRadius.pillAll,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            constraints: const BoxConstraints(minHeight: AppSpacing.minTap),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            decoration: BoxDecoration(
              color: selected ? p.accent.withAlpha(40) : p.surface,
              borderRadius: AppRadius.pillAll,
              border: Border.all(color: selected ? p.accent : p.border),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: selected ? p.textPrimary : p.textSecondary,
                ),
                const SizedBox(width: AppSpacing.xs),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.appText.button.copyWith(
                      color: selected ? p.textPrimary : p.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Removable chips for the filters that are on.
class _ActiveChips extends ConsumerWidget {
  const _ActiveChips();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final s = context.s;
    final filters = ref.watch(searchProvider.select((st) => st.filters));
    final category = ref.watch(searchProvider.select((st) => st.category));
    final tokens = filters.tokens(category);
    if (tokens.isEmpty) return const SizedBox(height: AppSpacing.sm);
    final notifier = ref.read(searchProvider.notifier);

    return SizedBox(
      height: AppSpacing.minTap + AppSpacing.sm,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenH,
          vertical: AppSpacing.sm,
        ),
        itemCount: tokens.length + 1,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, i) {
          if (i == tokens.length) {
            return TextButton(
              onPressed: notifier.clearFilters,
              child: Text(
                s.srClearAll,
                style: context.appText.button.copyWith(color: p.textSecondary),
              ),
            );
          }
          final token = tokens[i];
          final label = filterTokenLabel(context, token, filters);
          return Semantics(
            button: true,
            label: s.srRemoveFilter(label),
            child: ExcludeSemantics(
              child: InkWell(
                borderRadius: AppRadius.pillAll,
                onTap: () => notifier.removeFilter(token),
                child: Container(
                  constraints:
                      const BoxConstraints(minHeight: AppSpacing.minTap - 8),
                  padding: const EdgeInsets.only(
                    left: AppSpacing.md,
                    right: AppSpacing.sm,
                  ),
                  decoration: BoxDecoration(
                    color: p.accent.withAlpha(30),
                    borderRadius: AppRadius.pillAll,
                    border: Border.all(color: p.accent),
                  ),
                  child: Row(
                    children: [
                      Text(
                        label,
                        style: context.appText.caption
                            .copyWith(color: p.textPrimary),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Icon(Icons.close, size: 16, color: p.textSecondary),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Results extends ConsumerWidget {
  const _Results({
    required this.controller,
    required this.onOpenTournament,
    required this.onOpenTeam,
  });

  final ScrollController controller;
  final void Function(TournamentSearchItem item)? onOpenTournament;
  final void Function(TeamSearchItem item)? onOpenTeam;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final category = ref.watch(searchProvider.select((st) => st.category));
    final notifier = ref.read(searchProvider.notifier);
    if (category == SearchCategory.tournaments) {
      final bucket = ref.watch(searchProvider.select((st) => st.tournaments));
      return _BucketList<TournamentSearchItem>(
        bucket: bucket,
        controller: controller,
        onRetry: notifier.retry,
        onLoadMore: notifier.retryLoadMore,
        itemBuilder: (item) => TournamentResultCard(
          item: item,
          onTap: onOpenTournament == null ? null : () => onOpenTournament!(item),
        ),
      );
    }
    final bucket = ref.watch(searchProvider.select((st) => st.teams));
    return _BucketList<TeamSearchItem>(
      bucket: bucket,
      controller: controller,
      onRetry: notifier.retry,
      onLoadMore: notifier.retryLoadMore,
      itemBuilder: (item) => TeamResultCard(
        item: item,
        onTap: onOpenTeam == null ? null : () => onOpenTeam!(item),
      ),
    );
  }
}

class _BucketList<T extends SearchItem> extends StatelessWidget {
  const _BucketList({
    required this.bucket,
    required this.controller,
    required this.onRetry,
    required this.onLoadMore,
    required this.itemBuilder,
  });

  final ResultBucket<T> bucket;
  final ScrollController controller;
  final VoidCallback onRetry;
  final VoidCallback onLoadMore;
  final Widget Function(T item) itemBuilder;

  @override
  Widget build(BuildContext context) {
    switch (bucket.phase) {
      case SearchPhase.initial:
        return const SearchInitialView();
      case SearchPhase.loading:
        return const SearchSkeletonList();
      case SearchPhase.error:
        return SearchErrorView(kind: bucket.failure, onRetry: onRetry);
      case SearchPhase.loaded:
        break;
    }
    final banner = bucket.fromCache ? 1 : 0;
    if (bucket.items.isEmpty) {
      return ListView(
        controller: controller,
        padding: const EdgeInsets.all(AppSpacing.screenH),
        children: [
          if (bucket.fromCache) const OfflineBanner(),
          const SearchEmptyView(),
        ],
      );
    }
    final footer = (bucket.loadingMore || bucket.loadMoreFailed) ? 1 : 0;
    final p = context.palette;
    return ListView.separated(
      controller: controller,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.all(AppSpacing.screenH),
      itemCount: banner + bucket.items.length + footer,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (context, i) {
        if (i < banner) return const OfflineBanner();
        final index = i - banner;
        if (index < bucket.items.length) {
          return itemBuilder(bucket.items[index]);
        }
        if (bucket.loadMoreFailed) {
          return Center(
            child: TextButton.icon(
              onPressed: onLoadMore,
              icon: Icon(Icons.refresh, color: p.textSecondary),
              label: Text(
                '${context.s.srLoadMoreFailed} ${context.s.srRetry}',
                style: context.appText.button.copyWith(color: p.textSecondary),
              ),
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Center(
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2, color: p.accent),
            ),
          ),
        );
      },
    );
  }
}
