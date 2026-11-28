import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../application/fixture_providers.dart';
import '../../application/fixture_wizard_controller.dart';
import '../../application/fixture_wizard_state.dart';
import '../../routes/fixture_route_paths.dart';
import '../fixture_ui_kit.dart';
import '../l10n/fixture_strings.dart';

typedef FixtureBodyBuilder = Widget Function(
  BuildContext context,
  FixtureWizardState state,
  FixtureWizardController controller,
);

/// Shared frame of all wizard screens. Shows loading, "no permission",
/// "not found" and "failed" states before the real content.
class FixtureGate extends ConsumerWidget {
  const FixtureGate({
    super.key,
    required this.tournamentId,
    required this.title,
    required this.body,
    this.bottom,
    this.actions = const <Widget>[],
    this.fallbackPath,
  });

  final String tournamentId;
  final String title;
  final FixtureBodyBuilder body;
  final FixtureBodyBuilder? bottom;
  final List<Widget> actions;

  /// Where "back" goes when there is nothing to pop (deep link).
  final String? fallbackPath;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = FixtureStrings.of(context);
    final state = ref.watch(fixtureWizardProvider(tournamentId));
    final controller = ref.read(fixtureWizardProvider(tournamentId).notifier);
    final demo = ref.watch(fixtureDemoModeProvider);

    void back() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(fallbackPath ?? FixturePaths.select);
      }
    }

    Widget content;
    Widget? bottomBar;
    if (state.loading) {
      content = const FxStateView.loading();
    } else if (state.loadError == FixtureLoadError.unauthorized) {
      content = FxStateView(
        icon: Icons.lock_outline,
        title: s.t('fixture.error.unauthorized.title'),
        message: s.t('fixture.error.unauthorized.body'),
        actionLabel: s.t('fixture.back'),
        onAction: back,
      );
    } else if (state.loadError == FixtureLoadError.notFound) {
      content = FxStateView(
        icon: Icons.search_off,
        title: s.t('fixture.error.notFound.title'),
        message: s.t('fixture.error.notFound.body'),
        actionLabel: s.t('fixture.back'),
        onAction: back,
      );
    } else if (state.loadError == FixtureLoadError.failed) {
      content = FxStateView(
        icon: Icons.cloud_off_outlined,
        title: s.t('fixture.error.failed.title'),
        message: s.t('fixture.error.failed.body'),
        actionLabel: s.t('fixture.retry'),
        onAction: controller.load,
      );
    } else {
      content = body(context, state, controller);
      bottomBar = bottom?.call(context, state, controller);
    }

    return FxScaffold(
      title: title,
      showDemoBanner: demo,
      actions: actions,
      onBack: back,
      bottom: bottomBar,
      body: content,
    );
  }
}
