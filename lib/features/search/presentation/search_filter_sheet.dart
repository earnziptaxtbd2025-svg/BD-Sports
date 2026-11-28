import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/neon_button.dart';
import '../application/search_providers.dart';
import '../domain/search_filters.dart';
import 'search_format.dart';

/// Opens the filter sheet. Returns the new filters, or null when closed
/// without pressing Apply.
Future<SearchFilters?> showSearchFilterSheet(
  BuildContext context, {
  required SearchFilters initial,
  required SearchCategory category,
}) {
  return showModalBottomSheet<SearchFilters>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.palette.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => SearchFilterSheet(initial: initial, category: category),
  );
}

class SearchFilterSheet extends ConsumerStatefulWidget {
  const SearchFilterSheet({
    super.key,
    required this.initial,
    required this.category,
  });

  final SearchFilters initial;
  final SearchCategory category;

  @override
  ConsumerState<SearchFilterSheet> createState() => _SearchFilterSheetState();
}

class _SearchFilterSheetState extends ConsumerState<SearchFilterSheet> {
  late SearchFilters _draft = widget.initial;
  late final TextEditingController _min = TextEditingController(
    text: widget.initial.minPrize?.toString() ?? '',
  );
  late final TextEditingController _max = TextEditingController(
    text: widget.initial.maxPrize?.toString() ?? '',
  );

  bool get _tournaments => widget.category == SearchCategory.tournaments;

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  Set<T> _toggle<T>(Set<T> set, T value) =>
      set.contains(value) ? ({...set}..remove(value)) : {...set, value};

  Future<void> _pickDate({required bool start}) async {
    final current = start ? _draft.startDate : _draft.endDate;
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? today,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    final d = DateUtils.dateOnly(picked);
    setState(() {
      _draft = start ? _draft.copyWith(startDate: d) : _draft.copyWith(endDate: d);
    });
  }

  Future<void> _pickLocation(LocationLevel level) async {
    final parent = level.parent;
    final parentId = parent == null ? null : _draft.location[parent]?.id;
    final option = await showModalBottomSheet<LocationOption>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.palette.surface,
      builder: (_) => _LocationPicker(level: level, parentId: parentId),
    );
    if (option == null || !mounted) return;
    setState(() => _draft = _draft.copyWith(
          location: _draft.location.select(level, option),
        ));
  }

  void _clearAll() {
    _min.clear();
    _max.clear();
    setState(() => _draft = const SearchFilters());
  }

  String? _issueText(AppStrings s, FilterIssue? issue) => switch (issue) {
        FilterIssue.dateRange => s.srDateRangeInvalid,
        FilterIssue.prizeRange => s.srPrizeRangeInvalid,
        FilterIssue.prizeConflict => s.srPrizeConflict,
        null => null,
      };

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = context.appText;
    final s = context.s;
    final bn = isBangla(context);
    final issue = _draft.validate(widget.category);
    final issueText = _issueText(s, issue);
    final count = _draft.activeCount(widget.category);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.sm,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    s.srFiltersWithCount(localizeDigits('$count', bangla: bn)),
                    style: t.heading.copyWith(color: p.textPrimary),
                  ),
                ),
                TextButton(
                  onPressed: _clearAll,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(AppSpacing.minTap, AppSpacing.minTap),
                  ),
                  child: Text(
                    s.srClearAll,
                    style: t.button.copyWith(color: p.textSecondary),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: p.divider),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Section(
                    title: s.srSport,
                    child: _Chips<SearchSport>(
                      values: SearchSport.values,
                      selected: _draft.sports,
                      label: (v) => sportLabel(s, v),
                      onTap: (v) => setState(() => _draft =
                          _draft.copyWith(sports: _toggle(_draft.sports, v))),
                    ),
                  ),
                  if (_tournaments) ...[
                    _Section(
                      title: s.srStatus,
                      child: _Chips<StatusGroup>(
                        values: StatusGroup.values,
                        selected: _draft.statuses,
                        label: (v) => statusGroupLabel(s, v),
                        onTap: (v) => setState(() => _draft = _draft.copyWith(
                              statuses: _toggle(_draft.statuses, v),
                            )),
                      ),
                    ),
                    _Section(
                      title: s.srEntryFee,
                      child: _Chips<FeeFilter>(
                        values: FeeFilter.values,
                        selected: {_draft.fee},
                        label: (v) => switch (v) {
                          FeeFilter.all => s.srAll,
                          FeeFilter.free => s.srFree,
                          FeeFilter.paid => s.srPaid,
                        },
                        onTap: (v) =>
                            setState(() => _draft = _draft.copyWith(fee: v)),
                      ),
                    ),
                    _Section(
                      title: s.srFormat,
                      child: _Chips<TournamentFormat>(
                        values: TournamentFormat.values,
                        selected: _draft.formats,
                        label: (v) => formatLabel(s, v),
                        onTap: (v) => setState(() => _draft = _draft.copyWith(
                              formats: _toggle(_draft.formats, v),
                            )),
                      ),
                    ),
                    _Section(
                      title: s.srPrize,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Chips<PrizeFilter>(
                            values: PrizeFilter.values,
                            selected: {_draft.prize},
                            label: (v) => switch (v) {
                              PrizeFilter.any => s.srPrizeAny,
                              PrizeFilter.available => s.srPrizeAvailable,
                              PrizeFilter.notSpecified => s.srPrizeNone,
                            },
                            onTap: (v) {
                              if (v == PrizeFilter.notSpecified) {
                                _min.clear();
                                _max.clear();
                                setState(() => _draft = _draft.copyWith(
                                      prize: v,
                                      minPrize: null,
                                      maxPrize: null,
                                    ));
                              } else {
                                setState(
                                  () => _draft = _draft.copyWith(prize: v),
                                );
                              }
                            },
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Row(
                            children: [
                              Expanded(
                                child: _AmountField(
                                  controller: _min,
                                  label: s.srMinPrize,
                                  enabled:
                                      _draft.prize != PrizeFilter.notSpecified,
                                  onChanged: (v) => setState(() => _draft =
                                      _draft.copyWith(minPrize: parseAmount(v))),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: _AmountField(
                                  controller: _max,
                                  label: s.srMaxPrize,
                                  enabled:
                                      _draft.prize != PrizeFilter.notSpecified,
                                  onChanged: (v) => setState(() => _draft =
                                      _draft.copyWith(maxPrize: parseAmount(v))),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    _Section(
                      title: s.srDate,
                      child: Row(
                        children: [
                          Expanded(
                            child: _ValueTile(
                              label: s.srStartDate,
                              value: _draft.startDate == null
                                  ? null
                                  : formatDate(_draft.startDate!, bangla: bn),
                              placeholder: s.srPickDate,
                              onTap: () => _pickDate(start: true),
                              onClear: () => setState(() =>
                                  _draft = _draft.copyWith(startDate: null)),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: _ValueTile(
                              label: s.srEndDate,
                              value: _draft.endDate == null
                                  ? null
                                  : formatDate(_draft.endDate!, bangla: bn),
                              placeholder: s.srPickDate,
                              onTap: () => _pickDate(start: false),
                              onClear: () => setState(
                                  () => _draft = _draft.copyWith(endDate: null)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  _Section(
                    title: s.srLocation,
                    child: Column(
                      children: [
                        for (final level in LocationLevel.values)
                          Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                            child: _ValueTile(
                              label: levelLabel(s, level),
                              value:
                                  _draft.location[level]?.label(bangla: bn),
                              placeholder: level.parent != null &&
                                      _draft.location[level.parent!] == null
                                  ? s.srSelectParentFirst
                                  : s.srSelect,
                              enabled: level.parent == null ||
                                  _draft.location[level.parent!] != null,
                              onTap: () => _pickLocation(level),
                              onClear: () => setState(() => _draft =
                                  _draft.copyWith(
                                    location: _draft.location.clearFrom(level),
                                  )),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Divider(height: 1, color: p.divider),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (issueText != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Semantics(
                      liveRegion: true,
                      child: Row(
                        children: [
                          Icon(Icons.error_outline, size: 18, color: p.danger),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              issueText,
                              style: t.caption.copyWith(color: p.danger),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                NeonButton(
                  label: s.srApply,
                  expand: true,
                  onPressed: issue == null
                      ? () => Navigator.of(context).pop(_draft)
                      : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: context.appText.title
                .copyWith(color: context.palette.textPrimary),
          ),
          const SizedBox(height: AppSpacing.sm),
          child,
        ],
      ),
    );
  }
}

class _Chips<T> extends StatelessWidget {
  const _Chips({
    required this.values,
    required this.selected,
    required this.label,
    required this.onTap,
  });

  final List<T> values;
  final Set<T> selected;
  final String Function(T) label;
  final void Function(T) onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final v in values)
          Semantics(
            button: true,
            selected: selected.contains(v),
            label: label(v),
            child: ExcludeSemantics(
              child: InkWell(
                borderRadius: AppRadius.pillAll,
                onTap: () => onTap(v),
                child: Container(
                  constraints:
                      const BoxConstraints(minHeight: AppSpacing.minTap),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.sm,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected.contains(v)
                        ? p.accent.withAlpha(40)
                        : p.surfaceRaised,
                    borderRadius: AppRadius.pillAll,
                    border: Border.all(
                      color: selected.contains(v) ? p.accent : p.border,
                    ),
                  ),
                  child: Text(
                    label(v),
                    style: context.appText.body
                        .copyWith(color: p.textPrimary),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _AmountField extends StatelessWidget {
  const _AmountField({
    required this.controller,
    required this.label,
    required this.enabled,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TextField(
      controller: controller,
      enabled: enabled,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9০-৯]')),
        LengthLimitingTextInputFormatter(9),
      ],
      onChanged: onChanged,
      style: context.appText.body.copyWith(color: p.textPrimary),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: context.appText.caption.copyWith(color: p.textMuted),
        filled: true,
        fillColor: p.surfaceRaised,
        border: OutlineInputBorder(
          borderRadius: AppRadius.mdAll,
          borderSide: BorderSide(color: p.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadius.mdAll,
          borderSide: BorderSide(color: p.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadius.mdAll,
          borderSide: BorderSide(color: p.accent),
        ),
      ),
    );
  }
}

/// A tappable row that shows the chosen value, with a clear button.
class _ValueTile extends StatelessWidget {
  const _ValueTile({
    required this.label,
    required this.value,
    required this.placeholder,
    required this.onTap,
    required this.onClear,
    this.enabled = true,
  });

  final String label;
  final String? value;
  final String placeholder;
  final VoidCallback onTap;
  final VoidCallback onClear;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = context.appText;
    return Semantics(
      button: true,
      enabled: enabled,
      label: '$label ${value ?? placeholder}',
      child: ExcludeSemantics(
        child: InkWell(
          borderRadius: AppRadius.mdAll,
          onTap: enabled ? onTap : null,
          child: Container(
            constraints: const BoxConstraints(minHeight: AppSpacing.minTap),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: p.surfaceRaised,
              borderRadius: AppRadius.mdAll,
              border: Border.all(color: value == null ? p.border : p.accent),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: t.caption.copyWith(color: p.textMuted)),
                      Text(
                        value ?? placeholder,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: t.body.copyWith(
                          color: value == null
                              ? (enabled ? p.textSecondary : p.textMuted)
                              : p.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (value != null)
                  IconButton(
                    onPressed: onClear,
                    icon: Icon(Icons.close, color: p.textSecondary),
                    constraints: const BoxConstraints(
                      minWidth: AppSpacing.minTap,
                      minHeight: AppSpacing.minTap,
                    ),
                  )
                else
                  Icon(Icons.chevron_right, color: p.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// List of places that belong to the chosen parent (real parent-child tree).
class _LocationPicker extends ConsumerStatefulWidget {
  const _LocationPicker({required this.level, required this.parentId});

  final LocationLevel level;
  final String? parentId;

  @override
  ConsumerState<_LocationPicker> createState() => _LocationPickerState();
}

class _LocationPickerState extends ConsumerState<_LocationPicker> {
  final TextEditingController _filter = TextEditingController();

  @override
  void dispose() {
    _filter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = context.appText;
    final s = context.s;
    final bn = isBangla(context);
    final query =
        (level: widget.level, parentId: widget.parentId);
    final async = ref.watch(locationChildrenProvider(query));
    final needle = _filter.text.trim().toLowerCase();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  levelLabel(s, widget.level),
                  style: t.heading.copyWith(color: p.textPrimary),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _filter,
                  onChanged: (_) => setState(() {}),
                  style: t.body.copyWith(color: p.textPrimary),
                  decoration: InputDecoration(
                    hintText: s.srFilterOptions,
                    prefixIcon: Icon(Icons.search, color: p.textMuted),
                    filled: true,
                    fillColor: p.surfaceRaised,
                    border: OutlineInputBorder(
                      borderRadius: AppRadius.mdAll,
                      borderSide: BorderSide(color: p.border),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: async.when(
              loading: () => Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: CircularProgressIndicator(color: p.accent),
              ),
              error: (_, __) => Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      s.srErrorServer,
                      style: t.body.copyWith(color: p.textSecondary),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    NeonButton(
                      label: s.srRetry,
                      style: NeonButtonStyle.outline,
                      onPressed: () =>
                          ref.invalidate(locationChildrenProvider(query)),
                    ),
                  ],
                ),
              ),
              data: (options) {
                final shown = [
                  for (final o in options)
                    if (needle.isEmpty ||
                        o.nameBn.toLowerCase().contains(needle) ||
                        o.nameEn.toLowerCase().contains(needle))
                      o,
                ];
                if (shown.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Text(
                      s.srNoOptions,
                      style: t.body.copyWith(color: p.textMuted),
                    ),
                  );
                }
                return ListView.builder(
                  shrinkWrap: true,
                  itemCount: shown.length,
                  itemBuilder: (context, i) => ListTile(
                    minTileHeight: AppSpacing.minTap,
                    title: Text(
                      shown[i].label(bangla: bn),
                      style: t.body.copyWith(color: p.textPrimary),
                    ),
                    onTap: () => Navigator.of(context).pop(shown[i]),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
