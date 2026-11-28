import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../application/section_state.dart';
import '../l10n/home_strings.dart';
import '../theme/home_tokens.dart';

/// Header + body of one Home Page section, driven by its own [SectionState].
/// Handles loading skeleton, empty, error (with retry) and "needs location"
/// uniformly so every dynamic section behaves the same.
class SectionBlock<T> extends StatelessWidget {
  const SectionBlock({
    super.key,
    required this.title,
    required this.state,
    required this.builder,
    required this.skeleton,
    required this.emptyMessage,
    required this.emptyIcon,
    required this.onRetry,
    this.onViewAll,
    this.needsLocation,
    this.hideWhenEmpty = false,
  });

  final String title;
  final ValueListenable<SectionState<T>> state;
  final Widget Function(BuildContext context, List<T> items) builder;
  final WidgetBuilder skeleton;
  final String emptyMessage;
  final IconData emptyIcon;
  final VoidCallback onRetry;
  final VoidCallback? onViewAll;
  final WidgetBuilder? needsLocation;

  /// Hide the whole section (header included) when there is nothing to show.
  final bool hideWhenEmpty;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<SectionState<T>>(
      valueListenable: state,
      builder: (context, value, _) {
        if (value.status == SectionStatus.unavailable) {
          return const SizedBox.shrink();
        }
        if (hideWhenEmpty && value.isEmpty) return const SizedBox.shrink();
        final showViewAll = onViewAll != null &&
            value.status == SectionStatus.ready &&
            value.items.isNotEmpty;
        return Padding(
          padding: const EdgeInsets.only(top: HomeSpacing.xxl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SectionHeader(
                title: title,
                onViewAll: showViewAll ? onViewAll : null,
              ),
              const SizedBox(height: HomeSpacing.m),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.topCenter,
                  children: <Widget>[...previous, if (current != null) current],
                ),
                child: KeyedSubtree(
                  key: ValueKey<SectionStatus>(value.status),
                  child: _body(context, value),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _body(BuildContext context, SectionState<T> value) {
    switch (value.status) {
      case SectionStatus.loading:
        return skeleton(context);
      case SectionStatus.ready:
        if (value.items.isEmpty) {
          return EmptyPanel(icon: emptyIcon, message: emptyMessage);
        }
        return builder(context, value.items);
      case SectionStatus.error:
        return ErrorPanel(
          message: HomeStrings.of(context).errorMessage(value.failure),
          onRetry: onRetry,
        );
      case SectionStatus.needsLocation:
        return needsLocation?.call(context) ??
            EmptyPanel(icon: emptyIcon, message: emptyMessage);
      case SectionStatus.unavailable:
        return const SizedBox.shrink();
    }
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.onViewAll});

  final String title;
  final VoidCallback? onViewAll;

  @override
  Widget build(BuildContext context) {
    final strings = HomeStrings.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: HomeSpacing.l),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: HomeText.section,
              ),
            ),
          ),
          if (onViewAll != null)
            TextButton(
              onPressed: onViewAll,
              style: TextButton.styleFrom(
                foregroundColor: HomeColors.accent,
                minimumSize: const Size(48, 48),
              ),
              child: Text(strings.viewAll, style: HomeText.button),
            ),
        ],
      ),
    );
  }
}

class _PanelFrame extends StatelessWidget {
  const _PanelFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: HomeSpacing.l),
      child: SizedBox(
        width: double.infinity,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: HomeColors.card,
            borderRadius: BorderRadius.circular(HomeRadius.m),
            border: Border.all(color: HomeColors.border),
          ),
          child: Padding(
            padding: const EdgeInsets.all(HomeSpacing.l),
            child: child,
          ),
        ),
      ),
    );
  }
}

class EmptyPanel extends StatelessWidget {
  const EmptyPanel({super.key, required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return _PanelFrame(
      child: Row(
        children: <Widget>[
          Icon(icon, size: 28, color: HomeColors.textSecondary),
          const SizedBox(width: HomeSpacing.m),
          Expanded(child: Text(message, style: HomeText.body)),
        ],
      ),
    );
  }
}

class ErrorPanel extends StatelessWidget {
  const ErrorPanel({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final strings = HomeStrings.of(context);
    return _PanelFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Icon(Icons.error_outline_rounded,
                  size: 24, color: HomeColors.error),
              const SizedBox(width: HomeSpacing.m),
              Expanded(child: Text(message, style: HomeText.body)),
            ],
          ),
          const SizedBox(height: HomeSpacing.s),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: Text(strings.retry, style: HomeText.button),
            style: OutlinedButton.styleFrom(
              foregroundColor: HomeColors.accent,
              side: const BorderSide(color: HomeColors.border),
              minimumSize: const Size(48, 44),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown when an area-based scope has no matching area on the profile.
class NeedsLocationPanel extends StatelessWidget {
  const NeedsLocationPanel({
    super.key,
    required this.message,
    required this.onShowAll,
    this.onSetLocation,
  });

  final String message;
  final VoidCallback onShowAll;
  final VoidCallback? onSetLocation;

  @override
  Widget build(BuildContext context) {
    final strings = HomeStrings.of(context);
    return _PanelFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Icon(Icons.location_off_outlined,
                  size: 24, color: HomeColors.warning),
              const SizedBox(width: HomeSpacing.m),
              Expanded(child: Text(message, style: HomeText.body)),
            ],
          ),
          const SizedBox(height: HomeSpacing.m),
          Wrap(
            spacing: HomeSpacing.s,
            runSpacing: HomeSpacing.s,
            children: <Widget>[
              FilledButton(
                onPressed: onShowAll,
                style: FilledButton.styleFrom(
                  backgroundColor: HomeColors.accent,
                  foregroundColor: HomeColors.onAccent,
                  minimumSize: const Size(48, 44),
                ),
                child: Text(strings.showAllBangladesh, style: HomeText.button),
              ),
              if (onSetLocation != null)
                OutlinedButton(
                  onPressed: onSetLocation,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: HomeColors.accent,
                    side: const BorderSide(color: HomeColors.border),
                    minimumSize: const Size(48, 44),
                  ),
                  child: Text(strings.setLocation, style: HomeText.button),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Pulses all its (static) skeleton children together with one controller.
class PulseGroup extends StatefulWidget {
  const PulseGroup({super.key, required this.child});

  final Widget child;

  @override
  State<PulseGroup> createState() => _PulseGroupState();
}

class _PulseGroupState extends State<PulseGroup>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );
  late final Animation<double> _opacity =
      Tween<double>(begin: 0.45, end: 1).animate(
    CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce) {
      _controller.stop();
      _started = false;
    } else if (!_started) {
      _controller.repeat(reverse: true);
      _started = true;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: _opacity, child: widget.child);
}

class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.width, required this.height});

  final double? width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: HomeColors.card,
        borderRadius: BorderRadius.circular(HomeRadius.m),
      ),
    );
  }
}

/// Skeleton for a horizontal strip of cards.
class HorizontalSkeleton extends StatelessWidget {
  const HorizontalSkeleton({
    super.key,
    required this.height,
    required this.itemWidth,
  });

  final double height;
  final double itemWidth;

  @override
  Widget build(BuildContext context) {
    return PulseGroup(
      child: SizedBox(
        height: height,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: HomeSpacing.l),
          child: Row(
            children: <Widget>[
              SkeletonBox(width: itemWidth, height: height),
              const SizedBox(width: HomeSpacing.m),
              SkeletonBox(width: itemWidth, height: height),
              const SizedBox(width: HomeSpacing.m),
              SkeletonBox(width: itemWidth, height: height),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lazily built horizontal list used by the card sections.
class HorizontalCardList<T> extends StatelessWidget {
  const HorizontalCardList({
    super.key,
    required this.items,
    required this.height,
    required this.itemBuilder,
  });

  final List<T> items;
  final double height;
  final Widget Function(BuildContext context, T item) itemBuilder;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: HomeSpacing.l),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: HomeSpacing.m),
        itemBuilder: (context, index) => itemBuilder(context, items[index]),
      ),
    );
  }
}
