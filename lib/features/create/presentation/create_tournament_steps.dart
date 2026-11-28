import 'package:flutter/material.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/location/area_location.dart';
import '../../../core/security/input_validators.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/tournament/tournament.dart';
import '../../../core/tournament/tournament_dates.dart';
import '../../../core/tournament/tournament_draft.dart';
import '../../../core/tournament/tournament_enums.dart';
import '../../../core/tournament/tournament_validators.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/ground_location_field.dart';
import '../../../core/widgets/location_picker_field.dart';
import '../../../core/widgets/neon_choice_chips.dart';
import '../../../core/widgets/neon_counter.dart';
import '../../../core/widgets/neon_date_field.dart';
import '../../../core/widgets/neon_dropdown_field.dart';
import '../../../core/widgets/neon_text_field.dart';
import '../../../core/widgets/photo_slot.dart';
import '../../../core/widgets/role_option_card.dart';
import '../../../core/widgets/section_header.dart';
import '../../tournament/presentation/tournament_summary.dart';

const SizedBox _gap = SizedBox(height: AppSpacing.md);

typedef _PhotoPicker = Future<void> Function(TournamentPhotoKind kind);

/// A card that holds the fields of one part of a step.
Widget _card(List<Widget> children) {
  return GlassCard(
    padding: const EdgeInsets.all(AppSpacing.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

// ---------------------------------------------------------------------------
// Step 1: basic info
// ---------------------------------------------------------------------------

class BasicInfoStep extends StatefulWidget {
  const BasicInfoStep({
    super.key,
    required this.draft,
    required this.formKey,
    required this.onChanged,
    required this.pickPhoto,
  });

  final TournamentDraft draft;
  final GlobalKey<FormState> formKey;
  final VoidCallback onChanged;
  final _PhotoPicker pickPhoto;

  @override
  State<BasicInfoStep> createState() => _BasicInfoStepState();
}

class _BasicInfoStepState extends State<BasicInfoStep> {
  late final TextEditingController _name;
  late final TextEditingController _description;

  static const List<int> _teamCounts = <int>[4, 6, 8, 10, 12, 16, 20, 24, 32, 48, 64];

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.draft.name);
    _description = TextEditingController(text: widget.draft.description);
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final TournamentDraft d = widget.draft;
    final DateTime today = TournamentDates.today();
    final DateTime lastDay = DateTime.utc(today.year + 3, 12, 31, 12);

    return Form(
      key: widget.formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _card(<Widget>[
            NeonTextField(
              label: s.tcName,
              hint: s.tcNameHint,
              controller: _name,
              prefixIcon: Icons.emoji_events_outlined,
              isRequired: true,
              maxLength: 80,
              textInputAction: TextInputAction.next,
              onChanged: (String value) => d.name = value,
              validator: (String? value) {
                final issue = TournamentValidators.name(value);
                return issue == null ? null : s.validation(issue);
              },
            ),
            _gap,
            NeonChoiceChips<TournamentSport>(
              label: s.tcSport,
              isRequired: true,
              value: d.sport,
              items: <NeonChoice<TournamentSport>>[
                NeonChoice<TournamentSport>(
                  TournamentSport.football,
                  s.tcFootball,
                  icon: Icons.sports_soccer,
                ),
                NeonChoice<TournamentSport>(
                  TournamentSport.cricket,
                  s.tcCricket,
                  icon: Icons.sports_cricket,
                ),
              ],
              onChanged: (TournamentSport value) {
                setState(() => d.changeSport(value));
                widget.onChanged();
              },
            ),
            _gap,
            NeonDateField(
              label: s.tcStartDate,
              hint: s.tcDateHint,
              isRequired: true,
              value: d.startDate,
              firstDate: today,
              lastDate: lastDay,
              initialPickDate: today.add(const Duration(days: 7)),
              onChanged: (DateTime value) {
                setState(() => d.startDate = value);
                widget.onChanged();
              },
              validator: (DateTime? value) {
                final issue = TournamentValidators.startDate(value, today: today);
                return issue == null ? null : s.validation(issue);
              },
            ),
            _gap,
            NeonDateField(
              label: s.tcEndDate,
              hint: s.tcDateHint,
              isRequired: true,
              value: d.endDate,
              firstDate: d.startDate ?? today,
              lastDate: lastDay,
              initialPickDate: d.startDate,
              onChanged: (DateTime value) {
                setState(() => d.endDate = value);
                widget.onChanged();
              },
              validator: (DateTime? value) {
                final issue = TournamentValidators.endDate(value, start: d.startDate);
                return issue == null ? null : s.validation(issue);
              },
            ),
            _gap,
            NeonDropdownField<int>(
              label: s.tcMaxTeams,
              prefixIcon: Icons.groups_outlined,
              isRequired: true,
              value: d.maxTeams,
              items: <(int, String)>[
                for (final int count in _teamCounts) (count, s.formats.number(count)),
              ],
              onChanged: (int? value) {
                if (value != null) {
                  setState(() => d.maxTeams = value);
                }
              },
            ),
            _gap,
            NeonTextField(
              label: s.tcDescription,
              hint: s.tcDescriptionHint,
              controller: _description,
              maxLines: 4,
              maxLength: TournamentValidators.maxDescriptionLength,
              onChanged: (String value) => d.description = value,
            ),
          ]),
          _gap,
          PhotoSlot(
            label: s.tcPoster,
            hint: s.tcPosterHint,
            bytes: d.poster,
            removeLabel: s.tcPhotoRemove,
            icon: Icons.image_outlined,
            onPick: () => widget.pickPhoto(TournamentPhotoKind.poster),
            onRemove: () {
              setState(() => d.poster = null);
              widget.onChanged();
            },
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Step 2: rules and registration
// ---------------------------------------------------------------------------

class RulesStep extends StatefulWidget {
  const RulesStep({
    super.key,
    required this.draft,
    required this.formKey,
    required this.onChanged,
  });

  final TournamentDraft draft;
  final GlobalKey<FormState> formKey;
  final VoidCallback onChanged;

  @override
  State<RulesStep> createState() => _RulesStepState();
}

class _RulesStepState extends State<RulesStep> {
  late final TextEditingController _rules;
  late final TextEditingController _minAge;
  late final TextEditingController _maxAge;

  static const List<int> _matchMinutes = <int>[20, 30, 40, 50, 60, 70, 90];

  @override
  void initState() {
    super.initState();
    final TournamentDraft d = widget.draft;
    _rules = TextEditingController(text: d.rules);
    _minAge = TextEditingController(text: d.minAge?.toString() ?? '');
    _maxAge = TextEditingController(text: d.maxAge?.toString() ?? '');
  }

  @override
  void dispose() {
    _rules.dispose();
    _minAge.dispose();
    _maxAge.dispose();
    super.dispose();
  }

  void _setMinPlayers(int value) {
    final TournamentDraft d = widget.draft;
    setState(() {
      d.minPlayers = value;
      if (d.maxPlayers < value) {
        d.maxPlayers = value;
      }
    });
  }

  void _setMaxPlayers(int value) {
    final TournamentDraft d = widget.draft;
    setState(() {
      d.maxPlayers = value;
      if (d.minPlayers > value) {
        d.minPlayers = value;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final AppText t = context.appText;
    final TournamentDraft d = widget.draft;
    final DateTime today = TournamentDates.today();
    final DateTime lastDay = DateTime.utc(today.year + 3, 12, 31, 12);
    final bool squad = d.entryMode == TeamEntryMode.fullSquad;

    return Form(
      key: widget.formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _card(<Widget>[
            NeonChoiceChips<TournamentFormat>(
              label: s.tcFormat,
              isRequired: true,
              value: d.format,
              items: <NeonChoice<TournamentFormat>>[
                for (final TournamentFormat format in TournamentFormat.values)
                  NeonChoice<TournamentFormat>(format, s.tcFormatName(format)),
              ],
              onChanged: (TournamentFormat value) => setState(() => d.format = value),
            ),
            _gap,
            if (d.isCricket) ...<Widget>[
              NeonChoiceChips<CricketFormat>(
                label: s.tcCricketFormat,
                isRequired: true,
                value: d.cricketFormat,
                items: <NeonChoice<CricketFormat>>[
                  for (final CricketFormat format in CricketFormat.values)
                    NeonChoice<CricketFormat>(format, format.label),
                ],
                onChanged: (CricketFormat value) =>
                    setState(() => d.changeCricketFormat(value)),
              ),
              _gap,
              NeonCounter(
                label: s.tcOvers,
                value: d.overs,
                min: 1,
                max: 50,
                unit: s.tcOversUnit,
                onChanged: (int value) => setState(() => d.overs = value),
              ),
            ] else
              NeonDropdownField<int>(
                label: s.tcMatchTime,
                prefixIcon: Icons.timer_outlined,
                value: d.matchMinutes,
                items: <(int, String)>[
                  for (final int minutes in _matchMinutes) (minutes, s.tcMinutes(minutes)),
                ],
                onChanged: (int? value) {
                  if (value != null) {
                    setState(() => d.matchMinutes = value);
                  }
                },
              ),
          ]),
          _gap,
          _card(<Widget>[
            Text(s.tcAgeTitle, style: t.heading),
            const SizedBox(height: AppSpacing.xs),
            Text(s.tcAgeHint, style: t.caption),
            _gap,
            NeonTextField(
              label: s.tcAgeMin,
              controller: _minAge,
              prefixIcon: Icons.cake_outlined,
              keyboardType: TextInputType.number,
              maxLength: 2,
              onChanged: (String value) => d.minAge = TournamentValidators.readAge(value),
              validator: (String? value) {
                final issue = TournamentValidators.optionalAge(value);
                return issue == null ? null : s.validation(issue);
              },
            ),
            const SizedBox(height: AppSpacing.xs),
            NeonTextField(
              label: s.tcAgeMax,
              controller: _maxAge,
              prefixIcon: Icons.cake_outlined,
              keyboardType: TextInputType.number,
              maxLength: 2,
              onChanged: (String value) => d.maxAge = TournamentValidators.readAge(value),
              validator: (String? value) {
                final issue = TournamentValidators.optionalAge(value) ??
                    TournamentValidators.ageRange(
                      TournamentValidators.readAge(_minAge.text),
                      TournamentValidators.readAge(value),
                    );
                return issue == null ? null : s.validation(issue);
              },
            ),
          ]),
          _gap,
          _card(<Widget>[
            NeonTextField(
              label: s.tcRules,
              hint: s.tcRulesHint,
              controller: _rules,
              isRequired: true,
              maxLines: 5,
              maxLength: TournamentValidators.maxRulesLength,
              onChanged: (String value) => d.rules = value,
              validator: (String? value) {
                final issue = TournamentValidators.rules(value);
                return issue == null ? null : s.validation(issue);
              },
            ),
            _gap,
            NeonDateField(
              label: s.tcDeadline,
              hint: s.tcDateHint,
              value: d.registrationDeadline,
              firstDate: today,
              lastDate: d.startDate ?? lastDay,
              initialPickDate: today.add(const Duration(days: 3)),
              clearLabel: s.tcClear,
              onChanged: (DateTime value) => setState(() => d.registrationDeadline = value),
              onCleared: () => setState(() => d.registrationDeadline = null),
              validator: (DateTime? value) {
                final issue = TournamentValidators.registrationDeadline(
                  value,
                  start: d.startDate,
                  today: today,
                );
                return issue == null ? null : s.validation(issue);
              },
            ),
          ]),
          _gap,
          Text(s.tcEntryTitle, style: t.heading),
          const SizedBox(height: AppSpacing.sm),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(
                  child: RoleOptionCard(
                    icon: Icons.person_outline,
                    title: s.tcEntryCaptainTitle,
                    body: s.tcEntryCaptainBody,
                    selected: !squad,
                    onTap: () => setState(() => d.entryMode = TeamEntryMode.captainOnly),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: RoleOptionCard(
                    icon: Icons.groups_outlined,
                    title: s.tcEntrySquadTitle,
                    body: s.tcEntrySquadBody,
                    selected: squad,
                    onTap: () => setState(() => d.entryMode = TeamEntryMode.fullSquad),
                  ),
                ),
              ],
            ),
          ),
          if (squad) ...<Widget>[
            _gap,
            _card(<Widget>[
              NeonCounter(
                label: s.tcPlayersMin,
                value: d.minPlayers,
                min: 1,
                max: TournamentValidators.maxSquadSize,
                onChanged: _setMinPlayers,
              ),
              _gap,
              NeonCounter(
                label: s.tcPlayersMax,
                value: d.maxPlayers,
                min: 1,
                max: TournamentValidators.maxSquadSize,
                onChanged: _setMaxPlayers,
              ),
            ]),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Step 3: prize and fee
// ---------------------------------------------------------------------------

class PrizeStep extends StatefulWidget {
  const PrizeStep({
    super.key,
    required this.draft,
    required this.formKey,
    required this.onChanged,
    required this.pickPhoto,
  });

  final TournamentDraft draft;
  final GlobalKey<FormState> formKey;
  final VoidCallback onChanged;
  final _PhotoPicker pickPhoto;

  @override
  State<PrizeStep> createState() => _PrizeStepState();
}

class _PrizeStepState extends State<PrizeStep> {
  late final TextEditingController _fee;
  late final TextEditingController _champion;
  late final TextEditingController _runnerUp;
  late final TextEditingController _third;
  late final TextEditingController _note;

  static String _amount(int? value) => value == null || value == 0 ? '' : '$value';

  @override
  void initState() {
    super.initState();
    final TournamentDraft d = widget.draft;
    _fee = TextEditingController(text: _amount(d.entryFee));
    _champion = TextEditingController(text: _amount(d.championPrize));
    _runnerUp = TextEditingController(text: _amount(d.runnerUpPrize));
    _third = TextEditingController(text: _amount(d.thirdPrize));
    _note = TextEditingController(text: d.prizeNote);
  }

  @override
  void dispose() {
    _fee.dispose();
    _champion.dispose();
    _runnerUp.dispose();
    _third.dispose();
    _note.dispose();
    super.dispose();
  }

  Widget _amountField({
    required String label,
    required TextEditingController controller,
    required ValueChanged<int?> onValue,
    String? hint,
  }) {
    final s = context.s;
    return NeonTextField(
      label: label,
      hint: hint ?? s.tcPrizeHint,
      controller: controller,
      prefixIcon: Icons.payments_outlined,
      keyboardType: TextInputType.number,
      maxLength: 9,
      onChanged: (String value) => onValue(TournamentValidators.readAmount(value)),
      validator: (String? value) {
        final issue = TournamentValidators.optionalAmount(value);
        return issue == null ? null : s.validation(issue);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final AppText t = context.appText;
    final AppPalette p = context.palette;
    final TournamentDraft d = widget.draft;

    return Form(
      key: widget.formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _card(<Widget>[
            _amountField(
              label: s.tcFee,
              hint: s.tcFeeHint,
              controller: _fee,
              onValue: (int? value) => d.entryFee = value ?? 0,
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(Icons.info_outline, size: 18, color: p.textMuted),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: Text(s.tcFeeNote, style: t.caption)),
              ],
            ),
          ]),
          _gap,
          SectionHeader(title: s.tcPrizesTitle, icon: Icons.emoji_events_outlined),
          _card(<Widget>[
            _amountField(
              label: s.tcPrizeChampion,
              controller: _champion,
              onValue: (int? value) => d.championPrize = value,
            ),
            _gap,
            _amountField(
              label: s.tcPrizeRunnerUp,
              controller: _runnerUp,
              onValue: (int? value) => d.runnerUpPrize = value,
            ),
            _gap,
            _amountField(
              label: s.tcPrizeThird,
              controller: _third,
              onValue: (int? value) => d.thirdPrize = value,
            ),
            _gap,
            NeonMultiChips<TournamentAward>(
              label: s.tcAwardsTitle,
              values: d.awards,
              items: <NeonChoice<TournamentAward>>[
                for (final TournamentAward award in TournamentAward.forSport(d.sport))
                  NeonChoice<TournamentAward>(award, s.tcAward(award)),
              ],
              onChanged: (Set<TournamentAward> value) => setState(() => d.awards = value),
            ),
            _gap,
            NeonTextField(
              label: s.tcPrizeNote,
              hint: s.tcPrizeNoteHint,
              controller: _note,
              maxLines: 2,
              maxLength: 200,
              onChanged: (String value) => d.prizeNote = value,
            ),
          ]),
          _gap,
          PhotoSlot(
            label: s.tcPrizePhoto,
            hint: s.tcPosterHint,
            bytes: d.prizePhoto,
            removeLabel: s.tcPhotoRemove,
            icon: Icons.emoji_events_outlined,
            onPick: () => widget.pickPhoto(TournamentPhotoKind.prize),
            onRemove: () {
              setState(() => d.prizePhoto = null);
              widget.onChanged();
            },
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Step 4: location and organizer
// ---------------------------------------------------------------------------

class PlaceStep extends StatefulWidget {
  const PlaceStep({
    super.key,
    required this.draft,
    required this.formKey,
    required this.onChanged,
    required this.pickPhoto,
  });

  final TournamentDraft draft;
  final GlobalKey<FormState> formKey;
  final VoidCallback onChanged;
  final _PhotoPicker pickPhoto;

  @override
  State<PlaceStep> createState() => _PlaceStepState();
}

class _PlaceStepState extends State<PlaceStep> {
  late final TextEditingController _organizer;
  late final TextEditingController _organization;
  late final TextEditingController _phone;

  @override
  void initState() {
    super.initState();
    final TournamentDraft d = widget.draft;
    _organizer = TextEditingController(text: d.organizerName);
    _organization = TextEditingController(text: d.organizationName);
    _phone = TextEditingController(text: d.contactPhone);
  }

  @override
  void dispose() {
    _organizer.dispose();
    _organization.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final AppText t = context.appText;
    final AppPalette p = context.palette;
    final TournamentDraft d = widget.draft;

    return Form(
      key: widget.formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _card(<Widget>[
            FormField<AreaLocation>(
              initialValue: d.area,
              validator: (AreaLocation? value) {
                final issue = TournamentValidators.area(d.area);
                return issue == null ? null : s.validation(issue);
              },
              builder: (FormFieldState<AreaLocation> state) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    LocationPickerField(
                      label: s.tcPlaceTitle,
                      isRequired: true,
                      value: d.area,
                      onChanged: (AreaLocation? value) {
                        setState(() => d.area = value);
                        state.didChange(value);
                      },
                    ),
                    if (state.hasError)
                      Padding(
                        padding: const EdgeInsets.only(
                          left: AppSpacing.lg,
                          top: AppSpacing.xs + 2,
                        ),
                        child: Text(
                          state.errorText ?? '',
                          style: t.caption.copyWith(color: p.danger),
                        ),
                      ),
                  ],
                );
              },
            ),
          ]),
          _gap,
          SectionHeader(title: s.tcGroundTitle, icon: Icons.stadium_outlined),
          _card(<Widget>[
            GroundLocationField(
              value: d.ground,
              onChanged: (ground) => d.ground = ground,
            ),
          ]),
          _gap,
          PhotoSlot(
            label: s.tcGroundPhoto,
            hint: s.tcPosterHint,
            bytes: d.groundPhoto,
            removeLabel: s.tcPhotoRemove,
            icon: Icons.stadium_outlined,
            onPick: () => widget.pickPhoto(TournamentPhotoKind.ground),
            onRemove: () {
              setState(() => d.groundPhoto = null);
              widget.onChanged();
            },
          ),
          _gap,
          SectionHeader(title: s.tcOrganizerTitle, icon: Icons.person_outline),
          _card(<Widget>[
            NeonTextField(
              label: s.tcOrganizerName,
              controller: _organizer,
              prefixIcon: Icons.person_outline,
              isRequired: true,
              maxLength: 60,
              textInputAction: TextInputAction.next,
              onChanged: (String value) => d.organizerName = value,
              validator: (String? value) {
                final issue = InputValidators.validatePersonName(value);
                return issue == null ? null : s.validation(issue);
              },
            ),
            _gap,
            NeonTextField(
              label: s.tcOrganization,
              hint: s.tcOrganizationHint,
              controller: _organization,
              prefixIcon: Icons.shield_outlined,
              maxLength: TournamentValidators.maxOrganizationLength,
              textInputAction: TextInputAction.next,
              onChanged: (String value) => d.organizationName = value,
              validator: (String? value) {
                final issue = TournamentValidators.organizationName(value);
                return issue == null ? null : s.validation(issue);
              },
            ),
            _gap,
            NeonTextField(
              label: s.tcContactPhone,
              controller: _phone,
              prefixIcon: Icons.phone_outlined,
              isRequired: true,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              onChanged: (String value) => d.contactPhone = value,
              validator: (String? value) {
                final issue = InputValidators.validatePhone(value);
                return issue == null ? null : s.validation(issue);
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(s.tcContactNote, style: t.caption),
          ]),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Step 5: review
// ---------------------------------------------------------------------------

class ReviewStep extends StatelessWidget {
  const ReviewStep({super.key, required this.draft});

  final TournamentDraft draft;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final AppText t = context.appText;
    final AppPalette p = context.palette;

    // Only used to show the answers. The real id is made when it is saved.
    final Tournament preview = draft.toTournament(
      id: 'preview',
      organizerId: '',
      status: TournamentStatus.pendingApproval,
      createdAt: DateTime.now().toUtc(),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(s.tcReviewTitle, style: t.heading),
        const SizedBox(height: AppSpacing.sm),
        TournamentSummaryView(
          tournament: preview,
          poster: draft.poster,
          groundPhoto: draft.groundPhoto,
          prizePhoto: draft.prizePhoto,
        ),
        _gap,
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(Icons.verified_user_outlined, size: 20, color: p.accent),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: Text(s.tcReviewNote, style: t.caption)),
          ],
        ),
      ],
    );
  }
}
