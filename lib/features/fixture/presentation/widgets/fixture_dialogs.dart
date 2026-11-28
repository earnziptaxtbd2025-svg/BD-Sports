import 'package:flutter/material.dart';

import '../fixture_ui_kit.dart';
import '../l10n/fixture_strings.dart';

/// Returns true only when the organizer explicitly confirms.
Future<bool> showConfirmFixtureDialog(
  BuildContext context, {
  required int teams,
  required int matches,
}) async {
  final s = FixtureStrings.of(context);
  return _ask(
    context,
    title: s.t('fixture.confirm.title'),
    body: s.t('fixture.confirm.body', {'n': teams, 'm': matches}),
    yes: s.t('fixture.confirm.yes'),
    no: s.t('fixture.cancel'),
  );
}

/// Second, separate confirmation needed before a confirmed fixture is replaced.
Future<bool> showReplaceFixtureDialog(BuildContext context, {required int version}) async {
  final s = FixtureStrings.of(context);
  return _ask(
    context,
    title: s.t('fixture.replace.title'),
    body: s.t('fixture.replace.body', {'v': version}),
    yes: s.t('fixture.replace.yes'),
    no: s.t('fixture.cancel'),
    destructive: true,
  );
}

Future<bool> _ask(
  BuildContext context, {
  required String title,
  required String body,
  required String yes,
  required String no,
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(child: Text(body)),
      actions: <Widget>[
        FxButton(
          key: const ValueKey<String>('dialog-no'),
          label: no,
          kind: FxButtonKind.text,
          expand: false,
          onPressed: () => Navigator.of(ctx).pop(false),
        ),
        FxButton(
          key: const ValueKey<String>('dialog-yes'),
          label: yes,
          kind: destructive ? FxButtonKind.danger : FxButtonKind.primary,
          expand: false,
          onPressed: () => Navigator.of(ctx).pop(true),
        ),
      ],
    ),
  );
  return result ?? false;
}
