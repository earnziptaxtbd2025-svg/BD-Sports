import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/photo_picker.dart';
import '../../../core/auth/user_store.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/location/area_location.dart';
import '../../../core/team/registration_rules.dart';
import '../../../core/team/team_models.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/location_picker_field.dart';
import '../../../core/widgets/neon_button.dart';
import '../../../core/widgets/neon_dropdown_field.dart';
import '../../../core/widgets/neon_text_field.dart';
import '../../../core/widgets/rule_issue_text.dart';
import '../../../core/widgets/team_image.dart';

/// Values of the team form.
class TeamFormData {
  const TeamFormData({
    this.name = '',
    this.description = '',
    this.area,
    this.phone = '',
    this.logo,
    this.existingLogoPath,
  });

  final String name;
  final String description;
  final AreaLocation? area;
  final String phone;
  final Uint8List? logo;
  final String? existingLogoPath;

  bool get hasLogo => logo != null || existingLogoPath != null;
}

/// Name, logo, about, area and contact of a team.
class TeamForm extends ConsumerStatefulWidget {
  const TeamForm({
    super.key,
    required this.initial,
    required this.teamId,
    required this.onChanged,
    this.showErrors = false,
    this.sport,
    this.onSportChanged,
  });

  final TeamFormData initial;
  final String teamId;
  final ValueChanged<TeamFormData> onChanged;
  final bool showErrors;

  /// When both are given, a sport chooser is shown.
  final TeamSport? sport;
  final ValueChanged<TeamSport>? onSportChanged;

  @override
  ConsumerState<TeamForm> createState() => _TeamFormState();
}

class _TeamFormState extends ConsumerState<TeamForm> {
  late final TextEditingController _name =
      TextEditingController(text: widget.initial.name);
  late final TextEditingController _about =
      TextEditingController(text: widget.initial.description);
  late final TextEditingController _phone =
      TextEditingController(text: widget.initial.phone);
  late AreaLocation? _area = widget.initial.area;
  late Uint8List? _logo = widget.initial.logo;

  @override
  void dispose() {
    _name.dispose();
    _about.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _emit() => widget.onChanged(TeamFormData(
        name: _name.text,
        description: _about.text,
        area: _area,
        phone: _phone.text,
        logo: _logo,
        existingLogoPath: widget.initial.existingLogoPath,
      ));

  Future<void> _pickLogo() async {
    final messenger = ScaffoldMessenger.of(context);
    final tooBig = context.s.trPhotoTooBig;
    final bytes = await ref.read(photoPickerProvider).pickFromGallery();
    if (bytes == null || !mounted) return;
    if (bytes.length > UserStore.maxPhotoBytes) {
      messenger.showSnackBar(SnackBar(content: Text(tooBig)));
      return;
    }
    setState(() => _logo = bytes);
    _emit();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = context.appText;
    final s = context.s;
    final errors = widget.showErrors
        ? RegistrationRules.validateTeamStep(
            name: _name.text,
            description: _about.text,
            phone: _phone.text,
            hasLogo: _logo != null || widget.initial.existingLogoPath != null,
          )
        : const <RuleIssue>[];
    String? err(RuleIssue i, [String? raw]) =>
        errors.contains(i) ? ruleIssueText(context, i, raw: raw) : null;

    final logoWidget = _logo != null
        ? ClipRRect(
            borderRadius: AppRadius.lgAll,
            child: Image.memory(_logo!, width: 96, height: 96, fit: BoxFit.cover),
          )
        : TeamImage(
            name: _name.text.isEmpty ? '?' : _name.text,
            imageKey: TeamImageKeys.logo(widget.teamId),
            path: widget.initial.existingLogoPath,
            size: 96,
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s.trTeamLogo, style: t.title.copyWith(color: p.textPrimary)),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Semantics(label: s.trTeamLogo, image: true, child: logoWidget),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  NeonButton(
                    label: _logo == null && widget.initial.existingLogoPath == null
                        ? s.trLogoAdd
                        : s.trLogoChange,
                    icon: Icons.image_outlined,
                    style: NeonButtonStyle.outline,
                    onPressed: _pickLogo,
                  ),
                  if (err(RuleIssue.logo) != null)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xs),
                      child: Text(
                        err(RuleIssue.logo)!,
                        style: t.caption.copyWith(color: p.danger),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        if (widget.sport != null && widget.onSportChanged != null) ...[
          NeonDropdownField<TeamSport>(
            label: s.trSport,
            value: widget.sport,
            items: [
              (TeamSport.football, s.trFootball),
              (TeamSport.cricket, s.trCricket),
            ],
            onChanged: (v) {
              if (v != null) widget.onSportChanged!(v);
            },
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        NeonTextField(
          label: s.trTeamName,
          hint: s.trTeamNameHint,
          controller: _name,
          isRequired: true,
          maxLength: RegistrationRules.nameMax,
          errorText: err(RuleIssue.teamName),
          onChanged: (_) {
            setState(() {});
            _emit();
          },
        ),
        const SizedBox(height: AppSpacing.lg),
        NeonTextField(
          label: s.trTeamAbout,
          hint: s.trTeamAboutHint,
          controller: _about,
          maxLength: RegistrationRules.descriptionMax,
          maxLines: 3,
          errorText: err(RuleIssue.description),
          onChanged: (_) => _emit(),
        ),
        const SizedBox(height: AppSpacing.lg),
        LocationPickerField(
          label: s.trTeamArea,
          value: _area,
          onChanged: (v) {
            setState(() => _area = v);
            _emit();
          },
        ),
        const SizedBox(height: AppSpacing.lg),
        NeonTextField(
          label: s.trContactPhone,
          controller: _phone,
          keyboardType: TextInputType.phone,
          isRequired: true,
          errorText: err(RuleIssue.phone, _phone.text),
          onChanged: (_) => _emit(),
        ),
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: Text(s.trContactNote, style: t.caption.copyWith(color: p.textMuted)),
        ),
      ],
    );
  }
}
