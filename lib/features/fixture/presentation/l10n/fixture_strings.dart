import 'package:flutter/widgets.dart';

import '../../domain/fixture_enums.dart';
import '../../domain/fixture_models.dart';
import '../../data/fixture_data_models.dart';
import '../../engine/fixture_rules.dart';
import 'fixture_strings_bn.dart';
import 'fixture_strings_en.dart';

/// All user-visible text of Step 1.8. Bangla is the default language.
///
/// Integration: either keep using this class, or copy [fixtureStringsEn] /
/// [fixtureStringsBn] into `strings_en.dart` / `strings_bn.dart` and make [t]
/// delegate to AppStrings. [debugAllTexts] feeds the app's `debugAllTexts`.
class FixtureStrings {
  const FixtureStrings(this.languageCode);

  final String languageCode;

  static const FixtureStrings bn = FixtureStrings('bn');
  static const FixtureStrings en = FixtureStrings('en');

  static FixtureStrings of(BuildContext context) {
    final locale = Localizations.maybeLocaleOf(context);
    return locale?.languageCode == 'en' ? en : bn;
  }

  bool get isBangla => languageCode != 'en';

  Map<String, String> get _table => isBangla ? fixtureStringsBn : fixtureStringsEn;

  /// Looks up [key] and fills `{name}` placeholders. Falls back to English,
  /// then to the key itself (visible in debug, never throws).
  String t(String key, [Map<String, Object?> args = const <String, Object?>{}]) {
    var text = _table[key] ?? fixtureStringsEn[key] ?? key;
    args.forEach((name, value) {
      text = text.replaceAll('{$name}', _digits(value?.toString() ?? ''));
    });
    return text;
  }

  /// Bangla digits for numbers in Bangla mode.
  String _digits(String input) {
    if (!isBangla) return input;
    const bnDigits = '০১২৩৪৫৬৭৮৯';
    final out = StringBuffer();
    for (final unit in input.runes) {
      if (unit >= 0x30 && unit <= 0x39) {
        out.write(bnDigits[unit - 0x30]);
      } else {
        out.writeCharCode(unit);
      }
    }
    return out.toString();
  }

  String number(int n) => _digits('$n');

  // ---- enums ---------------------------------------------------------------

  String formatName(FixtureFormat f) => t(switch (f) {
        FixtureFormat.knockout => 'fixture.format.knockout',
        FixtureFormat.league => 'fixture.format.league',
        FixtureFormat.groupStage => 'fixture.format.groupStage',
        FixtureFormat.groupKnockout => 'fixture.format.groupKnockout',
        FixtureFormat.doubleElimination => 'fixture.format.doubleElimination',
      });

  String formatDescription(FixtureFormat f) => t('${_formatKey(f)}.desc');

  String _formatKey(FixtureFormat f) => switch (f) {
        FixtureFormat.knockout => 'fixture.format.knockout',
        FixtureFormat.league => 'fixture.format.league',
        FixtureFormat.groupStage => 'fixture.format.groupStage',
        FixtureFormat.groupKnockout => 'fixture.format.groupKnockout',
        FixtureFormat.doubleElimination => 'fixture.format.doubleElimination',
      };

  String methodName(ArrangementMethod m) => t('fixture.config.method.${m.name}');
  String methodDescription(ArrangementMethod m) => t('fixture.config.method.${m.name}.desc');

  String stageName(FixtureStage s) => t(switch (s) {
        FixtureStage.league => 'fixture.stage.league',
        FixtureStage.group => 'fixture.stage.group',
        FixtureStage.knockout => 'fixture.stage.knockout',
        FixtureStage.winners => 'fixture.stage.winners',
        FixtureStage.losers => 'fixture.stage.losers',
        FixtureStage.grandFinal => 'fixture.stage.grandFinal',
      });

  String statusName(FixtureStatus s) => t('fixture.status.${s.name}');

  String syncName(FixtureSyncState s) => t('fixture.sync.${s.name}');

  // ---- rounds --------------------------------------------------------------

  /// Round names are stable keys from the engine (`quarter_final`, `wb_final`,
  /// `lb_r2`, `matchday_3`, `grand_final`, `reset_final` …).
  String roundLabel(FixtureRound round) => roundKeyLabel(round.name);

  String roundKeyLabel(String key) {
    if (key.startsWith('wb_')) {
      return t('fixture.round.winnersPrefix', {'name': roundKeyLabel(key.substring(3))});
    }
    if (key == 'lb_final') return t('fixture.round.losersFinal');
    if (key.startsWith('lb_r')) {
      return t('fixture.round.losersRound', {'n': key.substring(4)});
    }
    if (key.startsWith('matchday_')) {
      return t('fixture.round.matchday', {'n': key.substring(9)});
    }
    if (key.startsWith('round_of_')) {
      return t('fixture.round.roundOf', {'n': key.substring(9)});
    }
    switch (key) {
      case 'final':
        return t('fixture.round.final');
      case 'semi_final':
        return t('fixture.round.semiFinal');
      case 'quarter_final':
        return t('fixture.round.quarterFinal');
      case 'grand_final':
        return t('fixture.round.grandFinal');
      case 'reset_final':
        return t('fixture.round.resetFinal');
    }
    return key;
  }

  // ---- issues --------------------------------------------------------------

  String issue(FixtureIssue issue) {
    final key = 'fixture.issue.${issue.code.name}';
    final known = fixtureStringsEn.containsKey(key);
    return t(known ? key : 'fixture.issue.generic', issue.params);
  }

  List<String> issues(Iterable<FixtureIssue> list) => <String>[
        for (final i in list) issue(i),
      ];

  // ---- debug ---------------------------------------------------------------

  /// Every string of this feature, for the app-wide `debugAllTexts` check.
  static Map<String, String> debugAllTexts({bool bangla = true}) =>
      Map<String, String>.unmodifiable(bangla ? fixtureStringsBn : fixtureStringsEn);
}

/// Stable key for [FixtureIssueCode] used by tests and the string table.
String fixtureIssueKey(FixtureIssueCode code) => 'fixture.issue.${code.name}';
