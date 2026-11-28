import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../theme/app_spacing.dart';
import 'empty_state_card.dart';
import 'stadium_background.dart';

/// Shown instead of a screen whose server is not set up yet (the app still starts).
class ServiceNotConnectedPage extends StatelessWidget {
  const ServiceNotConnectedPage({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: StadiumBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.screenH),
            child: Center(
              child: EmptyStateCard(
                icon: Icons.cloud_off_outlined,
                message: s.svNotConnected,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
