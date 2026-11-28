import 'package:flutter/material.dart';

import '../models.dart';
import '../time_format.dart';
import 'theme.dart';

class NotificationCard extends StatelessWidget {
  final AppNotification n;
  final VoidCallback onOpen;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  const NotificationCard({
    super.key,
    required this.n,
    required this.onOpen,
    required this.onToggle,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final unread = !n.isRead;
    return Semantics(
      container: true,
      label: '${n.title}, ${unread ? 'Unread' : 'Read'}',
      child: Card(
        margin: const EdgeInsets.only(bottom: 10),
        elevation: 0,
        color: unread ? BspColors.card2 : BspColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: unread ? const Color(0x8039FF88) : BspColors.line),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: BspColors.iconBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: BspColors.line),
                  ),
                  child: Icon(iconForType(n.type), color: unread ? BspColors.green : BspColors.blue),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                              child: Text(n.title,
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                          if (unread)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                  color: BspColors.green, borderRadius: BorderRadius.circular(999)),
                              child: const Text('NEW',
                                  style: TextStyle(
                                      color: BspColors.onGreen,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: .6)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text.rich(TextSpan(children: [
                        TextSpan(
                            text: categoryLabels[n.type] ?? '',
                            style: const TextStyle(color: BspColors.blue, fontSize: 12)),
                        const TextSpan(text: ' · ', style: TextStyle(color: BspColors.blue, fontSize: 12)),
                        TextSpan(
                            text: whenLabel(n.createdAt),
                            style: const TextStyle(color: BspColors.muted, fontSize: 12)),
                      ])),
                      if (n.imageUrl != null && n.imageUrl!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.network(n.imageUrl!,
                                width: double.infinity,
                                height: 120,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(n.message,
                            style: const TextStyle(color: BspColors.bodyText, fontSize: 14, height: 1.4)),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          FilledButton(
                            key: ValueKey('open-${n.id}'),
                            style: FilledButton.styleFrom(
                              backgroundColor: BspColors.green,
                              foregroundColor: BspColors.onGreen,
                              minimumSize: const Size(0, 44),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              textStyle: const TextStyle(fontWeight: FontWeight.w800),
                            ),
                            onPressed: onOpen,
                            child: Text(actionLabels[n.actionType] ?? 'Open'),
                          ),
                          TextButton(
                            key: ValueKey('toggle-${n.id}'),
                            style: TextButton.styleFrom(
                                foregroundColor: BspColors.muted, minimumSize: const Size(0, 44)),
                            onPressed: onToggle,
                            child: Text(n.isRead ? 'Mark as unread' : 'Mark as read'),
                          ),
                          TextButton(
                            key: ValueKey('delete-${n.id}'),
                            style: TextButton.styleFrom(
                                foregroundColor: BspColors.muted, minimumSize: const Size(0, 44)),
                            onPressed: onDelete,
                            child: const Text('Delete'),
                          ),
                        ],
                      ),
                    ],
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
