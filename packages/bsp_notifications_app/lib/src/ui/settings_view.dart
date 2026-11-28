import 'package:flutter/material.dart';

import '../controller.dart';
import '../models.dart';
import 'theme.dart';

/// The five notification switches (port of the web UI's settings screen).
class SettingsView extends StatelessWidget {
  final NotificationsController controller;
  const SettingsView({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final prefs = controller.prefs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Notification Settings', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        TextButton.icon(
          key: const ValueKey('back'),
          style: TextButton.styleFrom(foregroundColor: BspColors.blue, minimumSize: const Size(0, 44)),
          onPressed: controller.showList,
          icon: const Icon(Icons.arrow_back, size: 18),
          label: const Text('Back to notifications'),
        ),
        if (prefs == null)
          const Padding(
              padding: EdgeInsets.symmetric(vertical: 56),
              child: Center(child: CircularProgressIndicator(color: BspColors.green)))
        else ...[
          for (final s in prefSettings)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: BspColors.card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: BspColors.line),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: BspColors.iconBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: BspColors.line),
                    ),
                    child: Icon(iconForType(s.notificationType), color: BspColors.blue),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(s.description, style: const TextStyle(fontSize: 13, color: BspColors.muted)),
                      ],
                    ),
                  ),
                  Semantics(
                    label: s.title,
                    child: Switch(
                      key: ValueKey('pref-${s.key}'),
                      value: prefs[s.key] ?? true,
                      activeColor: BspColors.green,
                      onChanged: (v) => controller.setPref(s.key, v),
                    ),
                  ),
                ],
              ),
            ),
          Text(
            controller.prefsSaved
                ? 'Saved ✓'
                : 'Changes save automatically and apply to future notifications. Past notifications are kept.',
            key: const ValueKey('saved'),
            style: const TextStyle(fontSize: 12, color: BspColors.muted),
          ),
        ],
      ],
    );
  }
}
