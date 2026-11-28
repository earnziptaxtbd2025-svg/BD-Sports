import 'package:flutter/material.dart';

import '../l10n/admin_strings.dart';
import '../models/admin_exceptions.dart';
import '../models/admin_models.dart';
import '../state/admin_controller.dart';

String _2(int n) => n.toString().padLeft(2, '0');
String fmtDate(DateTime? d) => d == null ? '—' : '${_2(d.day)}/${_2(d.month)}/${d.year}';
String fmtDateTime(DateTime? d) => d == null ? '—' : '${fmtDate(d)} ${_2(d.hour)}:${_2(d.minute)}';
String fmtMoney(S s, int v) => v == 0 ? s('free') : '৳$v';

/// Localises a stored raw status string (e.g. from the action log).
String localizeStatus(S s, String raw) {
  for (final p in ['ts_', 'acct_']) {
    if (s.has('$p$raw')) return s('$p$raw');
  }
  return raw;
}

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.label, this.color, {super.key});
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(0.4)),
        ),
        child: Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
      );
}

StatusBadge tournamentBadge(S s, TournamentStatus st) {
  const colors = {
    TournamentStatus.draft: Colors.blueGrey,
    TournamentStatus.pendingApproval: Colors.orange,
    TournamentStatus.published: Colors.green,
    TournamentStatus.rejected: Colors.red,
    TournamentStatus.cancelled: Colors.grey,
  };
  return StatusBadge(s('ts_${st.name}'), colors[st]!);
}

StatusBadge accountBadge(S s, AccountStatus st) =>
    StatusBadge(s('acct_${st.name}'), st == AccountStatus.active ? Colors.green : Colors.red);

StatusBadge reportBadge(S s, ReportStatus st) {
  const colors = {
    ReportStatus.pending: Colors.orange,
    ReportStatus.reviewed: Colors.green,
    ReportStatus.dismissed: Colors.grey,
  };
  return StatusBadge(s('rs_${st.name}'), colors[st]!);
}

class StateMessage extends StatelessWidget {
  const StateMessage({super.key, required this.icon, required this.text, this.actionLabel, this.onAction});
  final IconData icon;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 48, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center),
            if (onAction != null) ...[
              const SizedBox(height: 12),
              FilledButton.tonal(onPressed: onAction, child: Text(actionLabel ?? '')),
            ],
          ]),
        ),
      );
}

void showSnack(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg), backgroundColor: error ? Colors.red.shade700 : Colors.green.shade700));
}

String errorText(S s, AdminException e) => e.detail == null ? s(e.messageKey) : '${s(e.messageKey)} (${e.detail})';

class SearchBox extends StatefulWidget {
  const SearchBox({super.key, required this.hint, required this.initial, required this.onChanged});
  final String hint;
  final String initial;
  final ValueChanged<String> onChanged;
  @override
  State<SearchBox> createState() => _SearchBoxState();
}

class _SearchBoxState extends State<SearchBox> {
  late final TextEditingController _c = TextEditingController(text: widget.initial);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: _c,
        onChanged: (v) {
          setState(() {});
          widget.onChanged(v);
        },
        decoration: InputDecoration(
          hintText: widget.hint,
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _c.text.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _c.clear();
                    setState(() {});
                    widget.onChanged('');
                  }),
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
}

class ChipFilter extends StatelessWidget {
  const ChipFilter({super.key, required this.options, required this.selected, required this.onSelected});
  final Map<String, String> options; // value -> label
  final String selected;
  final ValueChanged<String> onSelected;
  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final e in options.entries)
            ChoiceChip(label: Text(e.value), selected: selected == e.key, onSelected: (_) => onSelected(e.key)),
        ],
      );
}

class DropFilter extends StatelessWidget {
  const DropFilter({super.key, required this.label, required this.options, required this.selected, required this.onSelected});
  final String label;
  final Map<String, String> options;
  final String selected;
  final ValueChanged<String> onSelected;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 180,
        child: DropdownButtonFormField<String>(
          value: options.containsKey(selected) ? selected : options.keys.first,
          isExpanded: true,
          decoration: InputDecoration(labelText: label, isDense: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
          items: [for (final e in options.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))],
          onChanged: (v) {
            if (v != null) onSelected(v);
          },
        ),
      );
}

class Toolbar extends StatelessWidget {
  const Toolbar({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: children),
      );
}

class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.name, this.url, this.radius = 18});
  final String name;
  final String? url;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty ? '?' : name.trim().substring(0, 1);
    if (url != null && url!.isNotEmpty) {
      return CircleAvatar(radius: radius, backgroundImage: NetworkImage(url!), onBackgroundImageError: (_, __) {});
    }
    return CircleAvatar(radius: radius, child: Text(initial));
  }
}

class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key});
  final String label;
  final String? value;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 140, child: Text(label, style: TextStyle(color: Theme.of(context).colorScheme.outline))),
          Expanded(child: Text((value == null || value!.isEmpty) ? '—' : value!)),
        ]),
      );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 6),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      );
}

class Pager extends StatelessWidget {
  const Pager({super.key, required this.controller});
  final PagedController controller;
  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        IconButton(
            onPressed: controller.page > 1 ? () => controller.goTo(controller.page - 1) : null,
            icon: const Icon(Icons.chevron_left)),
        Flexible(
            child: Text('${s('page')} ${controller.page}/${controller.totalPages} · ${s('total')}: ${controller.total}',
                overflow: TextOverflow.ellipsis)),
        IconButton(
            onPressed: controller.page < controller.totalPages ? () => controller.goTo(controller.page + 1) : null,
            icon: const Icon(Icons.chevron_right)),
      ]),
    );
  }
}

/// Table on wide screens, card list on phones. Handles loading / empty /
/// error / network-error / data states.
class PagedView<T> extends StatelessWidget {
  const PagedView({super.key, required this.controller, required this.columns, required this.cells, required this.card});
  final PagedController<T> controller;
  final List<String> columns;
  final List<Widget> Function(T) cells;
  final Widget Function(T) card;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        Widget body;
        if (controller.status == LoadStatus.loading && controller.items.isEmpty) {
          body = const Center(child: CircularProgressIndicator());
        } else if (controller.status == LoadStatus.error) {
          final net = controller.error is NetworkAdminException;
          body = StateMessage(
            icon: net ? Icons.wifi_off : Icons.error_outline,
            text: s(controller.error?.messageKey ?? 'err_server'),
            actionLabel: s('retry'),
            onAction: controller.load,
          );
        } else if (controller.status == LoadStatus.empty) {
          body = StateMessage(icon: Icons.inbox_outlined, text: s('empty'));
        } else {
          body = LayoutBuilder(builder: (context, c) {
            if (c.maxWidth >= 900) {
              return ListView(children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: c.maxWidth),
                    child: DataTable(
                      dataRowMinHeight: 48,
                      dataRowMaxHeight: 64,
                      columns: [for (final col in columns) DataColumn(label: Text(col))],
                      rows: [for (final it in controller.items) DataRow(cells: [for (final w in cells(it)) DataCell(w)])],
                    ),
                  ),
                ),
              ]);
            }
            return ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: controller.items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, i) => card(controller.items[i]),
            );
          });
        }
        return Column(children: [
          if (controller.status == LoadStatus.loading && controller.items.isNotEmpty) const LinearProgressIndicator(minHeight: 2),
          Expanded(child: body),
          if (controller.total > 0) Pager(controller: controller),
        ]);
      },
    );
  }
}

class ConfirmResult {
  const ConfirmResult(this.reason);
  final String reason;
}

Future<ConfirmResult?> showConfirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
  bool askReason = false,
  bool reasonRequired = false,
  String? reasonLabel,
  List<String> quickReasons = const [],
}) =>
    showDialog<ConfirmResult>(
      context: context,
      builder: (_) => _ConfirmDialog(
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        destructive: destructive,
        askReason: askReason,
        reasonRequired: reasonRequired,
        reasonLabel: reasonLabel,
        quickReasons: quickReasons,
      ),
    );

class _ConfirmDialog extends StatefulWidget {
  const _ConfirmDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.destructive,
    required this.askReason,
    required this.reasonRequired,
    required this.reasonLabel,
    required this.quickReasons,
  });
  final String title;
  final String message;
  final String confirmLabel;
  final bool destructive;
  final bool askReason;
  final bool reasonRequired;
  final String? reasonLabel;
  final List<String> quickReasons;
  @override
  State<_ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<_ConfirmDialog> {
  final _c = TextEditingController();
  String? _error;
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.message),
          if (widget.askReason) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _c,
              maxLines: 3,
              decoration: InputDecoration(labelText: widget.reasonLabel, errorText: _error, border: const OutlineInputBorder()),
            ),
            if (widget.quickReasons.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 0, children: [
                for (final q in widget.quickReasons)
                  ActionChip(label: Text(q, style: const TextStyle(fontSize: 12)), onPressed: () => setState(() => _c.text = q)),
              ]),
            ],
          ],
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s('cancel'))),
        FilledButton(
          style: widget.destructive ? FilledButton.styleFrom(backgroundColor: Colors.red.shade700) : null,
          onPressed: () {
            final r = _c.text.trim();
            if (widget.reasonRequired && r.length < 5) {
              setState(() => _error = s('err_reason_required'));
              return;
            }
            Navigator.pop(context, ConfirmResult(r));
          },
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

Future<void> showDetailDialog(BuildContext context, {required String title, required Widget child}) => showDialog<void>(
      context: context,
      builder: (ctx) {
        final h = MediaQuery.of(ctx).size.height;
        return Dialog(
          insetPadding: const EdgeInsets.all(12),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 680, maxHeight: h * 0.88),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
                child: Row(children: [
                  Expanded(child: Text(title, style: Theme.of(ctx).textTheme.titleLarge)),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                ]),
              ),
              const Divider(height: 1),
              Flexible(child: SingleChildScrollView(padding: const EdgeInsets.all(20), child: child)),
            ]),
          ),
        );
      },
    );

/// Loads a detail object and rebuilds on [reload] (used after block/unblock).
class DetailLoader<T> extends StatefulWidget {
  const DetailLoader({super.key, required this.load, required this.builder});
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, VoidCallback reload) builder;
  @override
  State<DetailLoader<T>> createState() => _DetailLoaderState<T>();
}

class _DetailLoaderState<T> extends State<DetailLoader<T>> {
  late Future<T> _f = widget.load();
  void _reload() => setState(() => _f = widget.load());

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return FutureBuilder<T>(
      future: _f,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
        }
        if (snap.hasError) {
          final e = snap.error;
          final key = e is AdminException ? e.messageKey : 'err_network';
          return SizedBox(height: 200, child: StateMessage(icon: Icons.error_outline, text: s(key), actionLabel: s('retry'), onAction: _reload));
        }
        return widget.builder(context, snap.data as T, _reload);
      },
    );
  }
}

class PosterBox extends StatelessWidget {
  const PosterBox({super.key, this.url, this.height = 160});
  final String? url;
  final double height;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: height,
        width: double.infinity,
        color: scheme.surfaceVariant,
        child: (url == null || url!.isEmpty)
            ? Icon(Icons.image_outlined, size: 48, color: scheme.outline)
            : Image.network(url!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(Icons.broken_image_outlined, size: 48, color: scheme.outline)),
      ),
    );
  }
}
