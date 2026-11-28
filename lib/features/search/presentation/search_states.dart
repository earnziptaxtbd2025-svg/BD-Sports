import 'package:flutter/material.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/empty_state_card.dart';
import '../../../core/widgets/neon_button.dart';
import '../data/search_repository.dart';

/// Shown before the user has typed or chosen anything.
class SearchInitialView extends StatelessWidget {
  const SearchInitialView({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: EmptyStateCard(
        icon: Icons.search,
        message: context.s.srPlaceholderHint,
      ),
    );
  }
}

class SearchEmptyView extends StatelessWidget {
  const SearchEmptyView({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: EmptyStateCard(
        icon: Icons.search_off,
        message: context.s.srNoResults,
      ),
    );
  }
}

class SearchErrorView extends StatelessWidget {
  const SearchErrorView({
    super.key,
    required this.kind,
    required this.onRetry,
  });

  final SearchFailureKind? kind;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: EmptyStateCard(
        icon: Icons.cloud_off_outlined,
        message: kind == SearchFailureKind.network
            ? s.srErrorNetwork
            : s.srErrorServer,
        footer: NeonButton(
          label: s.srRetry,
          icon: Icons.refresh,
          style: NeonButtonStyle.outline,
          onPressed: onRetry,
        ),
      ),
    );
  }
}

/// Tells the user the list is only what is saved on this phone.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: p.surfaceRaised,
          borderRadius: AppRadius.mdAll,
          border: Border.all(color: p.border),
        ),
        child: Row(
          children: [
            Icon(Icons.wifi_off, size: 18, color: p.orangeText),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                context.s.srOfflineBanner,
                style: context.appText.caption.copyWith(color: p.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Grey placeholder cards with a soft pulse while loading.
class SearchSkeletonList extends StatefulWidget {
  const SearchSkeletonList({super.key});

  @override
  State<SearchSkeletonList> createState() => _SearchSkeletonListState();
}

class _SearchSkeletonListState extends State<SearchSkeletonList>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget bar(double w, double h) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            color: p.surfaceRaised,
            borderRadius: AppRadius.smAll,
          ),
        );
    Widget card() => Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: AppRadius.lgAll,
            border: Border.all(color: p.border),
          ),
          child: Row(
            children: [
              bar(72, 72),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    bar(double.infinity, 16),
                    const SizedBox(height: AppSpacing.sm),
                    bar(120, 12),
                    const SizedBox(height: AppSpacing.sm),
                    bar(180, 12),
                  ],
                ),
              ),
            ],
          ),
        );
    return ExcludeSemantics(
      child: FadeTransition(
        opacity: Tween<double>(begin: 0.5, end: 1).animate(_c),
        child: ListView.separated(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.screenH),
          itemCount: 5,
          separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
          itemBuilder: (_, __) => card(),
        ),
      ),
    );
  }
}
