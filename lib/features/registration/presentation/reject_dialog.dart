import 'package:flutter/material.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/team/registration_rules.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/widgets/neon_button.dart';
import '../../../core/widgets/neon_text_field.dart';

/// Asks for the reason of a rejection. Returns the cleaned reason or null.
Future<String?> showRejectDialog(BuildContext context) =>
    showDialog<String>(context: context, builder: (_) => const _RejectDialog());

class _RejectDialog extends StatefulWidget {
  const _RejectDialog();

  @override
  State<_RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends State<_RejectDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onText);
  }

  void _onText() => setState(() {});

  @override
  void dispose() {
    _controller
      ..removeListener(_onText)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final valid = RegistrationRules.isValidReason(_controller.text);
    return AlertDialog(
      backgroundColor: context.palette.surface,
      title: Text(s.trRejectTitle),
      content: SingleChildScrollView(
        child: NeonTextField(
          label: s.trRejectionReason,
          hint: s.trRejectReasonHint,
          controller: _controller,
          maxLength: RegistrationRules.reasonMax,
          maxLines: 3,
          errorText: _controller.text.isNotEmpty && !valid ? s.trReasonTooShort : null,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(s.trCancel),
        ),
        NeonButton(
          label: s.trReject,
          style: NeonButtonStyle.red,
          onPressed: valid
              ? () => Navigator.of(context).pop(RegistrationRules.cleanReason(_controller.text))
              : null,
        ),
      ],
    );
  }
}
