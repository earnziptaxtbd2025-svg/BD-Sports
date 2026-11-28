import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../application/home_controller.dart';
import '../application/home_filters.dart';
import '../domain/location.dart';
import '../domain/match_summary.dart';
import '../domain/tournament.dart';
import 'l10n/home_strings.dart';
import 'theme/home_tokens.dart';
import 'widgets/connection_banner.dart';
import 'widgets/home_header.dart';
import 'widgets/location_selector.dart';
import 'widgets/match_card.dart';
import 'widgets/poster_image.dart';
import 'widgets/section_block.dart';
import 'widgets/sport_selector.dart';
import 'widgets/tournament_cards.dart';

/// The Step 1.5 sections of the Home tab (sport selector, location selector, featured,
/// matches, nearby, new, upcoming, popular). The Home tab (`home_page.dart`) shows this
/// view below its banner and quick actions.
///
/// Navigation is injected so the page reuses the host app's existing routes:
/// * [onTournamentTap] is required (existing tournament-details screen).
/// * Every other callback is optional. A control is rendered only when its
///   destination exists, so the page never shows a button that does nothing.
class HomeSectionsView extends StatefulWidget {
  const HomeSectionsView({
    super.key,
    required this.controller,
    required this.onTournamentTap,
    this.onMatchTap,
    this.onSetLocation,
    this.onViewAllTournaments,
    this.onViewAllMatches,
  });

  /// Owned by the caller (app shell / DI) so state survives navigation.
  final HomeController controller;
  final ValueChanged<Tournament> onTournamentTap;
  final ValueChanged<MatchSummary>? onMatchTap;

  /// Opens the existing profile/location settings (Step 1.2).
  final VoidCallback? onSetLocation;
  final VoidCallback? onViewAllTournaments;
  final VoidCallback? onViewAllMatches;

  @override
  State<HomeSectionsView> createState() => _HomeSectionsViewState();
}

class _HomeSectionsViewState extends State<HomeSectionsView>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.load();
  }

  @override
  void didUpdateWidget(HomeSectionsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      widget.controller.load();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.controller.onAppResumed();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _openLocationSheet() async {
    final controller = widget.controller;
    final picked = await showLocationSheet(
      context,
      selected: controller.location.value.scope,
      profile: controller.viewer.value.location,
    );
    if (picked != null) controller.selectScope(picked);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // Respect system text size, but cap it so fixed-height cards stay intact.
    final clamped = media.textScaler.clamp(
      minScaleFactor: 0.9,
      maxScaleFactor: 1.3,
    );
    return Theme(
      data: HomeTheme.extend(Theme.of(context)),
      child: MediaQuery(
        data: media.copyWith(textScaler: clamped),
        child: Builder(builder: _buildContent),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final controller = widget.controller;
    final s = HomeStrings.of(context);
    final scale = textScaleOf(context);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final cardWidth = math.min(280.0, screenWidth * 0.78);
    final matchWidth = math.min(320.0, screenWidth * 0.86);
    final tournamentHeight = TournamentCard.heightFor(scale);
    final matchHeight = MatchCard.heightFor(scale);

    Widget tournamentStrip(BuildContext context, List<Tournament> items) {
      return HorizontalCardList<Tournament>(
        items: items,
        height: tournamentHeight,
        itemBuilder: (context, t) => TournamentCard(
          tournament: t,
          width: cardWidth,
          onTap: () => widget.onTournamentTap(t),
        ),
      );
    }

    Widget tournamentSkeleton(BuildContext context) =>
        HorizontalSkeleton(height: tournamentHeight, itemWidth: cardWidth);

    Widget matchStrip(BuildContext context, List<MatchSummary> items) {
      final onMatchTap = widget.onMatchTap;
      return HorizontalCardList<MatchSummary>(
        items: items,
        height: matchHeight,
        itemBuilder: (context, m) => MatchCard(
          match: m,
          width: matchWidth,
          onTap: onMatchTap == null ? null : () => onMatchTap(m),
        ),
      );
    }

    Widget matchSkeleton(BuildContext context) =>
        HorizontalSkeleton(height: matchHeight, itemWidth: matchWidth);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: HomeColors.background,
        borderRadius: BorderRadius.circular(HomeRadius.l),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: HomeSpacing.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
                      ValueListenableBuilder<ResolvedLocation>(
                        valueListenable: controller.location,
                        builder: (context, location, _) =>
                            LocationSelectorButton(
                          key: const Key('home.locationSelector'),
                          location: location,
                          onTap: _openLocationSheet,
                        ),
                      ),
                      ConnectionBanner(controller: controller),
                      ValueListenableBuilder<HomeFilters>(
                        valueListenable: controller.filters,
                        builder: (context, filters, _) => SportSelector(
                          selected: filters.sport,
                          onSelected: controller.selectSport,
                        ),
                      ),
                      SectionBlock<Tournament>(
                        title: s.featuredTournament,
                        state: controller.featured,
                        hideWhenEmpty: true,
                        emptyMessage: s.noTournaments,
                        emptyIcon: Icons.emoji_events_outlined,
                        onRetry: () =>
                            controller.retry(HomeSectionId.featured),
                        skeleton: (context) => Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: HomeSpacing.l,
                          ),
                          child: PulseGroup(
                            child: SkeletonBox(
                              height: FeaturedTournamentCard.heightFor(scale),
                            ),
                          ),
                        ),
                        builder: (context, items) => _FeaturedCarousel(
                          items: items,
                          onTap: widget.onTournamentTap,
                        ),
                      ),
                      SectionBlock<MatchSummary>(
                        title: s.todayMatches,
                        state: controller.today,
                        emptyMessage: s.noMatchesToday,
                        emptyIcon: Icons.event_busy_outlined,
                        onViewAll: widget.onViewAllMatches,
                        onRetry: () => controller.retry(HomeSectionId.matches),
                        skeleton: matchSkeleton,
                        builder: matchStrip,
                      ),
                      SectionBlock<MatchSummary>(
                        title: s.tomorrowMatches,
                        state: controller.tomorrow,
                        emptyMessage: s.noMatchesTomorrow,
                        emptyIcon: Icons.event_busy_outlined,
                        onViewAll: widget.onViewAllMatches,
                        onRetry: () => controller.retry(HomeSectionId.matches),
                        skeleton: matchSkeleton,
                        builder: matchStrip,
                      ),
                      ValueListenableBuilder<ResolvedLocation>(
                        valueListenable: controller.location,
                        builder: (context, location, _) =>
                            SectionBlock<Tournament>(
                          title: s.locationSectionTitle(location),
                          state: controller.nearby,
                          emptyMessage: s.noTournaments,
                          emptyIcon: Icons.search_off_rounded,
                          onViewAll: widget.onViewAllTournaments,
                          onRetry: () =>
                              controller.retry(HomeSectionId.nearby),
                          skeleton: tournamentSkeleton,
                          builder: tournamentStrip,
                          needsLocation: (context) => NeedsLocationPanel(
                            message: s.locationNotSet(location.scope),
                            onShowAll: () => controller
                                .selectScope(LocationScope.country),
                            onSetLocation: widget.onSetLocation,
                          ),
                        ),
                      ),
                      SectionBlock<Tournament>(
                        title: s.newTournaments,
                        state: controller.newest,
                        emptyMessage: s.noNewTournaments,
                        emptyIcon: Icons.fiber_new_rounded,
                        onViewAll: widget.onViewAllTournaments,
                        onRetry: () => controller.retry(HomeSectionId.newest),
                        skeleton: tournamentSkeleton,
                        builder: tournamentStrip,
                      ),
                      SectionBlock<Tournament>(
                        title: s.upcomingTournaments,
                        state: controller.upcoming,
                        emptyMessage: s.noUpcomingTournaments,
                        emptyIcon: Icons.event_available_outlined,
                        onViewAll: widget.onViewAllTournaments,
                        onRetry: () =>
                            controller.retry(HomeSectionId.upcoming),
                        skeleton: tournamentSkeleton,
                        builder: tournamentStrip,
                      ),
                      // Hidden when the backend has no real popularity signal
                      // (status `unavailable`) or returns nothing.
                      SectionBlock<Tournament>(
                        title: s.popularTournaments,
                        state: controller.popular,
                        hideWhenEmpty: true,
                        emptyMessage: s.noPopularTournaments,
                        emptyIcon: Icons.trending_up_rounded,
                        onViewAll: widget.onViewAllTournaments,
                        onRetry: () => controller.retry(HomeSectionId.popular),
                        skeleton: (context) => PulseGroup(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: HomeSpacing.l,
                            ),
                            child: Column(
                              children: const <Widget>[
                                SkeletonBox(height: 96),
                                SizedBox(height: HomeSpacing.s),
                                SkeletonBox(height: 96),
                              ],
                            ),
                          ),
                        ),
                        builder: (context, items) => Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: HomeSpacing.l,
                          ),
                          child: Column(
                            children: <Widget>[
                              for (var i = 0; i < items.length; i++) ...<Widget>[
                                if (i > 0) const SizedBox(height: HomeSpacing.s),
                                CompactTournamentCard(
                                  tournament: items[i],
                                  rank: i + 1,
                                  onTap: () => widget.onTournamentTap(items[i]),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: HomeSpacing.m),
          ],
        ),
      ),
    );
  }
}

/// One card, or a swipeable pager when several tournaments are featured.
class _FeaturedCarousel extends StatefulWidget {
  const _FeaturedCarousel({required this.items, required this.onTap});

  final List<Tournament> items;
  final ValueChanged<Tournament> onTap;

  @override
  State<_FeaturedCarousel> createState() => _FeaturedCarouselState();
}

class _FeaturedCarouselState extends State<_FeaturedCarousel> {
  PageController? _pageController;

  PageController get _controller =>
      _pageController ??= PageController(viewportFraction: 0.92);

  @override
  void dispose() {
    _pageController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final height = FeaturedTournamentCard.heightFor(textScaleOf(context));
    if (widget.items.length == 1) {
      final t = widget.items.first;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: HomeSpacing.l),
        child: FeaturedTournamentCard(
          key: Key('home.featured.${t.id}'),
          tournament: t,
          onTap: () => widget.onTap(t),
        ),
      );
    }
    return SizedBox(
      height: height,
      child: PageView.builder(
        controller: _controller,
        padEnds: false,
        itemCount: widget.items.length,
        itemBuilder: (context, index) {
          final t = widget.items[index];
          return Padding(
            padding: EdgeInsets.only(
              left: index == 0 ? HomeSpacing.l : HomeSpacing.xs,
              right: HomeSpacing.xs,
            ),
            child: FeaturedTournamentCard(
              key: Key('home.featured.${t.id}'),
              tournament: t,
              onTap: () => widget.onTap(t),
            ),
          );
        },
      ),
    );
  }
}
