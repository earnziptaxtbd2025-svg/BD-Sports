import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/media/small_photo_picker.dart';
import '../../../core/security/input_validators.dart';
import '../../../core/team/registration_rules.dart';
import '../../../core/team/team_models.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/util/uuid.dart';
import '../../../core/widgets/neon_button.dart';
import '../../../core/widgets/neon_text_field.dart';
import '../../../core/widgets/position_chip.dart';
import '../../../core/widgets/rule_issue_text.dart';
import '../../../core/widgets/user_avatar.dart';

class PlayerFormResult {
  const PlayerFormResult(this.player, {this.newPhoto, this.removePhoto = false});

  final TeamPlayer player;
  final Uint8List? newPhoto;
  final bool removePhoto;
}

/// Add or edit one player. Returns null when closed.
Future<PlayerFormResult?> showPlayerFormSheet(
  BuildContext context, {
  required TeamSport sport,
  required Set<int> usedJerseys,
  required bool otherCaptainExists,
  TeamPlayer? existing,
  Uint8List? photo,
}) {
  return showModalBottomSheet<PlayerFormResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.palette.surface,
    builder: (_) => _PlayerForm(
      sport: sport,
      usedJerseys: usedJerseys,
      otherCaptainExists: otherCaptainExists,
      existing: existing,
      photo: photo,
    ),
  );
}

class _PlayerForm extends ConsumerStatefulWidget {
  const _PlayerForm({
    required this.sport,
    required this.usedJerseys,
    required this.otherCaptainExists,
    required this.existing,
    required this.photo,
  });

  final TeamSport sport;
  final Set<int> usedJerseys;
  final bool otherCaptainExists;
  final TeamPlayer? existing;
  final Uint8List? photo;

  @override
  ConsumerState<_PlayerForm> createState() => _PlayerFormState();
}

class _PlayerFormState extends ConsumerState<_PlayerForm> {
  late final TextEditingController _name =
      TextEditingController(text: widget.existing?.fullName ?? '');
  late final TextEditingController _jersey = TextEditingController(
    text: widget.existing == null ? '' : '${widget.existing!.jerseyNumber}',
  );
  late String _position =
      widget.existing?.position ?? Positions.forSport(widget.sport).first;
  late bool _captain =
      widget.existing?.isCaptain ?? !widget.otherCaptainExists;
  late Uint8List? _photo = widget.photo;
  bool _removePhoto = false;
  Uint8List? _newPhoto;
  bool _tried = false;

  @override
  void dispose() {
    _name.dispose();
    _jersey.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final messenger = ScaffoldMessenger.of(context);
    final tooBig = context.s.trPhotoTooBig;
    final bytes = await ref.read(smallPhotoPickerProvider).pickFromGallery();
    if (bytes == null || !mounted) return;
    if (bytes.length > RegistrationRules.maxPlayerPhotoBytes) {
      messenger.showSnackBar(SnackBar(content: Text(tooBig)));
      return;
    }
    setState(() {
      _photo = bytes;
      _newPhoto = bytes;
      _removePhoto = false;
    });
  }

  String? _nameError() => InputValidators.validatePersonName(_name.text) == null
      ? null
      : ruleIssueText(context, RuleIssue.playerName, raw: _name.text);

  String? _jerseyError() {
    final n = RegistrationRules.parseJersey(_jersey.text);
    if (n == null) return context.s.trJerseyInvalid;
    if (widget.usedJerseys.contains(n)) return context.s.trJerseyTaken;
    return null;
  }

  void _save() {
    setState(() => _tried = true);
    if (_nameError() != null || _jerseyError() != null) return;
    final old = widget.existing;
    final player = TeamPlayer(
      id: old?.id ?? newUuid(),
      fullName: RegistrationRules.clean(_name.text, maxLength: 60),
      jerseyNumber: RegistrationRules.parseJersey(_jersey.text)!,
      position: _position,
      photoPath: _removePhoto ? null : old?.photoPath,
      isCaptain: _captain,
      sortOrder: old?.sortOrder ?? 0,
    );
    Navigator.of(context).pop(
      PlayerFormResult(player, newPhoto: _newPhoto, removePhoto: _removePhoto),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = context.appText;
    final s = context.s;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.existing == null ? s.trAddPlayer : s.trEditPlayer,
              style: t.heading.copyWith(color: p.textPrimary),
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                UserAvatar(
                  name: _name.text.isEmpty ? '?' : _name.text,
                  photo: _removePhoto ? null : _photo,
                  size: 56,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Wrap(
                    spacing: AppSpacing.sm,
                    children: [
                      NeonButton(
                        label: s.trPlayerPhoto,
                        icon: Icons.image_outlined,
                        style: NeonButtonStyle.outline,
                        onPressed: _pickPhoto,
                      ),
                      if (_photo != null && !_removePhoto)
                        IconButton(
                          tooltip: s.trRemovePhoto,
                          onPressed: () => setState(() {
                            _removePhoto = true;
                            _newPhoto = null;
                          }),
                          icon: Icon(Icons.close, color: p.textSecondary),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            NeonTextField(
              label: s.trPlayerName,
              controller: _name,
              isRequired: true,
              maxLength: 60,
              errorText: _tried ? _nameError() : null,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AppSpacing.md),
            NeonTextField(
              label: s.trJersey,
              controller: _jersey,
              isRequired: true,
              keyboardType: TextInputType.number,
              maxLength: 2,
              errorText: _tried ? _jerseyError() : null,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(s.trPosition, style: t.title.copyWith(color: p.textPrimary)),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final code in Positions.forSport(widget.sport))
                  ChoiceChip(
                    label: Text(positionLabel(s, code)),
                    selected: _position == code,
                    selectedColor: p.accent.withAlpha(40),
                    backgroundColor: p.surfaceRaised,
                    labelStyle: t.body.copyWith(color: p.textPrimary),
                    onSelected: (_) => setState(() => _position = code),
                  ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(s.trMakeCaptain, style: t.body.copyWith(color: p.textPrimary)),
              value: _captain,
              activeColor: p.accent,
              onChanged: (v) => setState(() => _captain = v),
            ),
            const SizedBox(height: AppSpacing.md),
            NeonButton(label: s.trSavePlayer, expand: true, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
