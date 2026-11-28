import 'package:flutter/material.dart';

import 'l10n/fixture_strings.dart';

/// UI kit of the Fixture feature.
///
/// Every screen and widget builds only from these wrappers. They are written
/// against the Material theme so the module works standalone. To match the BD
/// Sports design system exactly, re-implement the bodies of the wrappers below
/// with the project's own widgets (one place, nothing else changes):
///   * [FxScaffold] -> StadiumBackground + BrandAppBar
///   * [FxCard]     -> GlassCard
///   * [FxButton]   -> NeonButton
///   * [FxBadge]    -> AppBadge
/// and read colours from `context.palette` / `context.appText` instead of
/// `Theme.of(context)`; spacing/radius constants map to AppSpacing/AppRadius.
abstract final class FxSpace {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double minTouch = 48;
  static const double maxContentWidth = 720;
}

abstract final class FxRadius {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double pill = 999;
}

/// Page frame: app bar, safe area, centred max width, optional demo banner and
/// bottom action bar.
class FxScaffold extends StatelessWidget {
  const FxScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions = const <Widget>[],
    this.bottom,
    this.showDemoBanner = false,
    this.onBack,
  });

  final String title;
  final Widget body;
  final List<Widget> actions;
  final Widget? bottom;
  final bool showDemoBanner;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final s = FixtureStrings.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Semantics(header: true, child: Text(title)),
        actions: actions,
        leading: onBack == null
            ? null
            : IconButton(
                tooltip: s.t('fixture.back'),
                constraints: const BoxConstraints(
                  minWidth: FxSpace.minTouch,
                  minHeight: FxSpace.minTouch,
                ),
                icon: const Icon(Icons.arrow_back),
                onPressed: onBack,
              ),
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            if (showDemoBanner) const FxDemoBanner(),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: FxSpace.maxContentWidth),
                  child: body,
                ),
              ),
            ),
            if (bottom != null)
              Material(
                elevation: 4,
                color: Theme.of(context).colorScheme.surface,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: FxSpace.maxContentWidth),
                    child: Padding(
                      padding: const EdgeInsets.all(FxSpace.md),
                      child: bottom,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class FxDemoBanner extends StatelessWidget {
  const FxDemoBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      child: Container(
        width: double.infinity,
        color: scheme.tertiaryContainer,
        padding: const EdgeInsets.symmetric(horizontal: FxSpace.lg, vertical: FxSpace.sm),
        child: Row(
          children: <Widget>[
            Icon(Icons.science_outlined, size: 20, color: scheme.onTertiaryContainer),
            const SizedBox(width: FxSpace.sm),
            Expanded(
              child: Text(
                FixtureStrings.of(context).t('fixture.demo.banner'),
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: scheme.onTertiaryContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class FxCard extends StatelessWidget {
  const FxCard({
    super.key,
    required this.child,
    this.onTap,
    this.selected = false,
    this.padding = const EdgeInsets.all(FxSpace.lg),
    this.semanticsLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool selected;
  final EdgeInsets padding;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(FxRadius.lg),
      side: BorderSide(
        color: selected ? scheme.primary : scheme.outlineVariant,
        width: selected ? 2 : 1,
      ),
    );
    Widget content = Padding(padding: padding, child: child);
    if (onTap != null) {
      content = InkWell(
        customBorder: shape,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: FxSpace.minTouch),
          child: content,
        ),
      );
    }
    final card = Material(
      color: selected ? scheme.primaryContainer.withValues(alpha: 0.35) : scheme.surface,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: content,
    );
    if (semanticsLabel == null) return card;
    return Semantics(
      label: semanticsLabel,
      button: onTap != null,
      selected: selected,
      container: true,
      child: ExcludeSemantics(child: card),
    );
  }
}

enum FxButtonKind { primary, secondary, text, danger }

class FxButton extends StatelessWidget {
  const FxButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.kind = FxButtonKind.primary,
    this.busy = false,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final FxButtonKind kind;
  final bool busy;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = onPressed != null && !busy;
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (busy)
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        else if (icon != null)
          Icon(icon, size: 20),
        if (busy || icon != null) const SizedBox(width: FxSpace.sm),
        Flexible(child: Text(label, textAlign: TextAlign.center, softWrap: true)),
      ],
    );
    const min = Size(FxSpace.minTouch, FxSpace.minTouch);
    const pad = EdgeInsets.symmetric(horizontal: FxSpace.lg, vertical: FxSpace.md);
    final Widget button;
    switch (kind) {
      case FxButtonKind.primary:
        button = FilledButton(
          onPressed: enabled ? onPressed : null,
          style: FilledButton.styleFrom(minimumSize: min, padding: pad),
          child: child,
        );
      case FxButtonKind.danger:
        button = FilledButton(
          onPressed: enabled ? onPressed : null,
          style: FilledButton.styleFrom(
            minimumSize: min,
            padding: pad,
            backgroundColor: scheme.error,
            foregroundColor: scheme.onError,
          ),
          child: child,
        );
      case FxButtonKind.secondary:
        button = OutlinedButton(
          onPressed: enabled ? onPressed : null,
          style: OutlinedButton.styleFrom(minimumSize: min, padding: pad),
          child: child,
        );
      case FxButtonKind.text:
        button = TextButton(
          onPressed: enabled ? onPressed : null,
          style: TextButton.styleFrom(minimumSize: min, padding: pad),
          child: child,
        );
    }
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: expand ? SizedBox(width: double.infinity, child: button) : button,
    );
  }
}

enum FxBadgeTone { neutral, success, warning, danger, info }

class FxBadge extends StatelessWidget {
  const FxBadge({super.key, required this.label, this.tone = FxBadgeTone.neutral, this.icon});

  final String label;
  final FxBadgeTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (Color bg, Color fg) = switch (tone) {
      FxBadgeTone.success => (scheme.primaryContainer, scheme.onPrimaryContainer),
      FxBadgeTone.warning => (scheme.tertiaryContainer, scheme.onTertiaryContainer),
      FxBadgeTone.danger => (scheme.errorContainer, scheme.onErrorContainer),
      FxBadgeTone.info => (scheme.secondaryContainer, scheme.onSecondaryContainer),
      FxBadgeTone.neutral => (scheme.surfaceContainerHighest, scheme.onSurfaceVariant),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: FxSpace.sm + 2, vertical: FxSpace.xs + 1),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(FxRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: FxSpace.xs),
          ],
          Flexible(
            child: Text(
              label,
              style: Theme.of(context)
                  .textTheme
                  .labelMedium
                  ?.copyWith(color: fg, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class FxSectionTitle extends StatelessWidget {
  const FxSectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: FxSpace.lg, bottom: FxSpace.sm),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Semantics(
              header: true,
              child: Text(text, style: Theme.of(context).textTheme.titleMedium),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Centred loading / error / empty state with an optional action.
class FxStateView extends StatelessWidget {
  const FxStateView.loading({super.key})
      : icon = null,
        title = null,
        message = null,
        actionLabel = null,
        onAction = null,
        loading = true;

  const FxStateView({
    super.key,
    required IconData this.icon,
    required String this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  }) : loading = false;

  final bool loading;
  final IconData? icon;
  final String? title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (loading) {
      return Center(
        child: Semantics(
          label: FixtureStrings.of(context).t('fixture.loading'),
          child: const CircularProgressIndicator(),
        ),
      );
    }
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(FxSpace.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 48, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: FxSpace.md),
            Text(title!, style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
            if (message != null) ...<Widget>[
              const SizedBox(height: FxSpace.sm),
              Text(message!, style: theme.textTheme.bodyMedium, textAlign: TextAlign.center),
            ],
            if (actionLabel != null && onAction != null) ...<Widget>[
              const SizedBox(height: FxSpace.lg),
              FxButton(label: actionLabel!, onPressed: onAction, expand: false),
            ],
          ],
        ),
      ),
    );
  }
}

/// Inline list of rule/validation messages.
class FxIssueBanner extends StatelessWidget {
  const FxIssueBanner({super.key, required this.messages});

  final List<String> messages;

  @override
  Widget build(BuildContext context) {
    if (messages.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: FxSpace.md),
        padding: const EdgeInsets.all(FxSpace.md),
        decoration: BoxDecoration(
          color: scheme.errorContainer,
          borderRadius: BorderRadius.circular(FxRadius.md),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (final m in messages)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(Icons.error_outline, size: 18, color: scheme.onErrorContainer),
                    const SizedBox(width: FxSpace.sm),
                    Expanded(
                      child: Text(m, style: TextStyle(color: scheme.onErrorContainer)),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
