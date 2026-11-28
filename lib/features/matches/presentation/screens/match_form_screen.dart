import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../domain/match_models.dart';
import '../../domain/match_validators.dart';
import '../../l10n/match_strings.dart';
import '../providers/match_providers.dart';
import '../widgets/match_widgets.dart';

/// Create (matchId == null) or edit a match.
class MatchFormScreen extends ConsumerWidget {
  const MatchFormScreen({super.key, required this.tournamentId, this.matchId});
  final String tournamentId;
  final String? matchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final teams = ref.watch(approvedTeamsProvider(tournamentId));
    final tour = ref.watch(tournamentLiteProvider(tournamentId));
    final match = matchId == null ? const AsyncData<MatchEntity?>(null) : ref.watch(matchDetailsProvider(matchId!));
    final canManage = ref.watch(canManageMatchesProvider(tournamentId));

    Widget shell(Widget body) => Scaffold(
        appBar: AppBar(title: Text(context.ms(matchId == null ? 'create_match' : 'edit_match'))),
        body: body);

    if (teams.isLoading || tour.isLoading || match.isLoading || canManage.isLoading) {
      return shell(const Center(child: CircularProgressIndicator()));
    }
    if (teams.hasError || match.hasError) {
      return shell(ErrorRetry(
        message: context.ms('generic_error'),
        onRetry: () {
          ref.invalidate(approvedTeamsProvider(tournamentId));
          if (matchId != null) ref.invalidate(matchDetailsProvider(matchId!));
        },
      ));
    }
    if (canManage.valueOrNull != true) {
      return shell(Center(child: Text(context.ms('permission_denied'))));
    }
    if (matchId != null && match.value == null) {
      return shell(Center(child: Text(context.ms('not_found'))));
    }
    final list = teams.value ?? const <TeamLite>[];
    if (matchId == null && list.length < 2) {
      return shell(Center(
          child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(context.ms('no_approved_teams'), textAlign: TextAlign.center))));
    }
    return shell(_MatchForm(
      tournamentId: tournamentId,
      tournament: tour.valueOrNull,
      teams: list,
      existing: match.value,
    ));
  }
}

class _MatchForm extends ConsumerStatefulWidget {
  const _MatchForm({
    required this.tournamentId,
    required this.tournament,
    required this.teams,
    required this.existing,
  });
  final String tournamentId;
  final TournamentLite? tournament;
  final List<TeamLite> teams;
  final MatchEntity? existing;

  @override
  ConsumerState<_MatchForm> createState() => _MatchFormState();
}

class _MatchFormState extends ConsumerState<_MatchForm> {
  final _key = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _c;
  String? _home, _away;
  DateTime? _date;
  TimeOfDay? _start, _end;
  List<String> _errors = const [];
  bool _busy = false;

  MatchEntity? get _m => widget.existing;
  bool get _lockRound => _m != null && _m!.isFixtureMatch;

  @override
  void initState() {
    super.initState();
    final m = _m;
    String v(String? s) => s ?? '';
    _c = {
      'round': TextEditingController(text: v(m?.roundName)),
      'group': TextEditingController(text: v(m?.groupName)),
      'venue': TextEditingController(text: v(m?.venueName)),
      'address': TextEditingController(text: v(m?.venueAddress)),
      'area': TextEditingController(text: v(m?.area)),
      'district': TextEditingController(text: v(m?.district)),
      'desc': TextEditingController(text: v(m?.venueDescription)),
      'mapUrl': TextEditingController(text: v(m?.mapUrl)),
      'lat': TextEditingController(text: m?.latitude?.toString() ?? ''),
      'lng': TextEditingController(text: m?.longitude?.toString() ?? ''),
      'ref': TextEditingController(text: v(m?.refereeName)),
      'refContact': TextEditingController(text: v(m?.refereeContact)),
      'refNote': TextEditingController(text: v(m?.refereeNote)),
    };
    _home = m?.homeTeamId;
    _away = m?.awayTeamId;
    _date = m?.scheduledDate;
    _start = m?.startTime;
    _end = m?.endTime;
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  double? _num(String k) => double.tryParse(_c[k]!.text.trim().replaceAll(',', '.'));

  MatchEdit _edit() {
    final latText = _c['lat']!.text.trim();
    final lngText = _c['lng']!.text.trim();
    return MatchEdit(
      homeTeamId: _home,
      awayTeamId: _away,
      roundName: _c['round']!.text,
      groupName: _c['group']!.text,
      date: _date,
      start: _start,
      end: _end,
      venueName: _c['venue']!.text,
      venueAddress: _c['address']!.text,
      area: _c['area']!.text,
      district: _c['district']!.text,
      venueDescription: _c['desc']!.text,
      latitude: latText.isEmpty ? null : (_num('lat') ?? double.nan),
      longitude: lngText.isEmpty ? null : (_num('lng') ?? double.nan),
      mapUrl: _c['mapUrl']!.text,
      refereeName: _c['ref']!.text,
      refereeContact: _c['refContact']!.text,
      refereeNote: _c['refNote']!.text,
    );
  }

  Future<void> _submit() async {
    if (_busy) return;
    final edit = _edit();
    final tour = widget.tournament;
    final isCreate = _m == null;

    final v = MatchValidators.schedule(
      date: edit.date,
      start: edit.start,
      end: edit.end,
      required: isCreate,
      tournamentStart: tour?.startDate,
      tournamentEnd: tour?.endDate,
      tournamentClosed: tour?.isClosed ?? false,
    );
    final errors = <MatchError>[
      ...MatchValidators.teams(
        homeId: edit.homeTeamId,
        awayId: edit.awayTeamId,
        approvedIds: widget.teams.map((t) => t.id).toSet(),
        allowPlaceholders: !isCreate && _m!.isFixtureMatch,
      ),
      if (isCreate && (edit.roundName ?? '').trim().isEmpty) MatchError.roundRequired,
      ...v.errors,
      ...MatchValidators.venue(
          latitude: edit.latitude, longitude: edit.longitude, mapUrl: edit.mapUrl),
    ];
    if (errors.isNotEmpty) {
      setState(() => _errors = {
            for (final e in errors) matchErrorText(context, e)
          }.toList());
      return;
    }
    setState(() => _errors = const []);

    if (v.warnings.isNotEmpty) {
      final ok = await confirmDialog(context,
          title: context.ms('warnings'),
          body: v.warnings.map((w) => matchWarningText(context, w)).join('\n'),
          okLabel: context.ms('continue_anyway'));
      if (!ok) return;
    }
    final teamsChanged = !isCreate &&
        _m!.isFixtureMatch &&
        (_m!.homeTeamId != _home || _m!.awayTeamId != _away);
    if (teamsChanged) {
      if (!mounted) return;
      final ok = await confirmDialog(context,
          title: context.ms('warnings'),
          body: context.ms('warn_team_change'),
          okLabel: context.ms('continue_anyway'));
      if (!ok) return;
    }

    setState(() => _busy = true);
    final actions = ref.read(matchActionsProvider);
    final r = isCreate
        ? await actions.create(widget.tournamentId, edit)
        : await actions.update(_m!, edit);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) {
      setState(() => _errors = r.errors.map((e) => matchErrorText(context, e)).toList());
      return;
    }
    final synced = r.match?.syncState == SyncState.synced;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(context.ms(synced
            ? (isCreate ? 'match_created' : 'match_updated')
            : 'offline_saved'))));
    context.pop();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _pickTime(bool start) async {
    final t = await showTimePicker(
        context: context,
        initialTime: (start ? _start : _end) ?? const TimeOfDay(hour: 15, minute: 30));
    if (t != null) setState(() => start ? _start = t : _end = t);
  }

  Widget _tf(String key, String label,
      {TextInputType? type, int maxLines = 1, bool enabled = true, String? helper}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: _c[key],
        enabled: enabled,
        keyboardType: type,
        maxLines: maxLines,
        textInputAction: maxLines == 1 ? TextInputAction.next : TextInputAction.newline,
        decoration: InputDecoration(
            labelText: label, helperText: helper, border: const OutlineInputBorder()),
      ),
    );
  }

  Widget _teamDropdown(String label, String? value, String? other, ValueChanged<String?> onChanged) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<String>(
        value: widget.teams.any((t) => t.id == value) ? value : null,
        isExpanded: true,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        hint: Text(context.ms('select_team')),
        items: [
          for (final t in widget.teams)
            DropdownMenuItem(value: t.id, enabled: t.id != other, child: Text(t.name, overflow: TextOverflow.ellipsis)),
        ],
        onChanged: onChanged,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final number = _m == null ? null : matchNumberLabel(context, _m!.matchNumber);
    return Form(
      key: _key,
      child: ListView(
        padding: const EdgeInsets.all(16),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          ErrorList(_errors),
          if (widget.tournament != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(widget.tournament!.name, style: Theme.of(context).textTheme.titleMedium),
            ),
          if (number != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: InputDecorator(
                decoration: InputDecoration(
                    labelText: context.ms('match_number'), border: const OutlineInputBorder()),
                child: Text(number),
              ),
            ),
          _tf('round', context.ms('round'), enabled: !_lockRound),
          _tf('group', context.ms('group'), enabled: !_lockRound),
          _teamDropdown(context.ms('team_a'), _home, _away, (v) => setState(() => _home = v)),
          _teamDropdown(context.ms('team_b'), _away, _home, (v) => setState(() => _away = v)),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.event),
                onPressed: _pickDate,
                label: Text(_date == null ? context.ms('match_date') : formatMatchDate(context, _date!),
                    overflow: TextOverflow.ellipsis),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.schedule),
                onPressed: () => _pickTime(true),
                label: Text(_start == null ? context.ms('start_time') : formatMatchTime(context, _start!)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.schedule_outlined),
                onPressed: () => _pickTime(false),
                label: Text(_end == null ? context.ms('end_time') : formatMatchTime(context, _end!)),
              ),
            ),
            if (_end != null)
              IconButton(icon: const Icon(Icons.clear), onPressed: () => setState(() => _end = null)),
          ]),
          const SizedBox(height: 16),
          _tf('venue', context.ms('ground_name')),
          _tf('address', context.ms('venue_address')),
          Row(children: [
            Expanded(child: _tf('area', context.ms('area'))),
            const SizedBox(width: 8),
            Expanded(child: _tf('district', context.ms('district'))),
          ]),
          _tf('desc', context.ms('venue_description'), maxLines: 2),
          _tf('mapUrl', context.ms('map_url'), type: TextInputType.url),
          Row(children: [
            Expanded(child: _tf('lat', context.ms('latitude'),
                type: const TextInputType.numberWithOptions(decimal: true, signed: true))),
            const SizedBox(width: 8),
            Expanded(child: _tf('lng', context.ms('longitude'),
                type: const TextInputType.numberWithOptions(decimal: true, signed: true))),
          ]),
          _tf('ref', context.ms('referee_name')),
          _tf('refContact', context.ms('referee_contact'),
              type: TextInputType.phone, helper: context.ms('private_info')),
          _tf('refNote', context.ms('referee_note'), maxLines: 2),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(context.ms('save')),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
