import 'package:flutter/material.dart';

import '../../application/home_controller.dart';
import '../l10n/home_strings.dart';
import '../theme/home_tokens.dart';

/// Shown only when at least one section actually failed for lack of network.
/// It reports a real failure; it never guesses at connectivity or shows stale
/// data as current.
class ConnectionBanner extends StatelessWidget {
  const ConnectionBanner({super.key, required this.controller});

  final HomeController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller.sectionChanges,
      builder: (context, _) {
        if (!controller.isOfflineAffected) return const SizedBox.shrink();
        final s = HomeStrings.of(context);
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            HomeSpacing.l,
            HomeSpacing.m,
            HomeSpacing.l,
            0,
          ),
          child: Semantics(
            liveRegion: true,
            child: Container(
              padding: const EdgeInsets.all(HomeSpacing.m),
              decoration: BoxDecoration(
                color: HomeColors.warning.withAlpha(30),
                borderRadius: BorderRadius.circular(HomeRadius.m),
                border: Border.all(color: HomeColors.warning.withAlpha(120)),
              ),
              child: Row(
                children: <Widget>[
                  const Icon(
                    Icons.wifi_off_rounded,
                    size: 20,
                    color: HomeColors.warning,
                  ),
                  const SizedBox(width: HomeSpacing.m),
                  Expanded(
                    child: Text(
                      s.connectionBanner,
                      style: HomeText.meta.copyWith(
                        color: HomeColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
