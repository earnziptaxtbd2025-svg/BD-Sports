import 'fixture_enums.dart';
import 'json_read.dart';

/// Format-specific settings. Fields that do not apply to [format] stay null /
/// default and are ignored (and never shown by the UI).
///
/// Semantic validation (e.g. "qualifiers must fit the bracket") lives in
/// `FixtureRules.checkConfiguration`; parsing here only guarantees types.
class FixtureConfiguration {
  const FixtureConfiguration({
    required this.format,
    this.arrangement = ArrangementMethod.automatic,
    this.roundRobin = RoundRobinType.single,
    this.groupCount,
    this.qualifiersPerGroup,
    this.enableResetFinal = false,
  });

  final FixtureFormat format;
  final ArrangementMethod arrangement;

  /// League and group formats.
  final RoundRobinType roundRobin;

  /// Group Stage / Group + Knockout.
  final int? groupCount;

  /// Group + Knockout only.
  final int? qualifiersPerGroup;

  /// Double elimination only. Stays false unless the tournament rules ask for
  /// a reset final; the data model is ready, the generator never turns it on.
  final bool enableResetFinal;

  FixtureConfiguration copyWith({
    ArrangementMethod? arrangement,
    RoundRobinType? roundRobin,
    int? groupCount,
    int? qualifiersPerGroup,
    bool? enableResetFinal,
  }) {
    return FixtureConfiguration(
      format: format,
      arrangement: arrangement ?? this.arrangement,
      roundRobin: roundRobin ?? this.roundRobin,
      groupCount: groupCount ?? this.groupCount,
      qualifiersPerGroup: qualifiersPerGroup ?? this.qualifiersPerGroup,
      enableResetFinal: enableResetFinal ?? this.enableResetFinal,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'format': format.wire,
        'arrangement': arrangement.wire,
        'roundRobin': roundRobin.wire,
        if (groupCount != null) 'groupCount': groupCount,
        if (qualifiersPerGroup != null) 'qualifiersPerGroup': qualifiersPerGroup,
        'enableResetFinal': enableResetFinal,
      };

  factory FixtureConfiguration.fromJson(Object? raw) {
    final json = JsonRead.map(raw, 'configuration');
    return FixtureConfiguration(
      format: JsonRead.enumValue(json, 'format', FixtureFormat.tryParse),
      arrangement: json['arrangement'] == null
          ? ArrangementMethod.automatic
          : JsonRead.enumValue(json, 'arrangement', ArrangementMethod.tryParse),
      roundRobin: json['roundRobin'] == null
          ? RoundRobinType.single
          : JsonRead.enumValue(json, 'roundRobin', RoundRobinType.tryParse),
      groupCount: JsonRead.integerOrNull(json, 'groupCount'),
      qualifiersPerGroup: JsonRead.integerOrNull(json, 'qualifiersPerGroup'),
      enableResetFinal: JsonRead.boolOr(json, 'enableResetFinal', false),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is FixtureConfiguration &&
      other.format == format &&
      other.arrangement == arrangement &&
      other.roundRobin == roundRobin &&
      other.groupCount == groupCount &&
      other.qualifiersPerGroup == qualifiersPerGroup &&
      other.enableResetFinal == enableResetFinal;

  @override
  int get hashCode => Object.hash(
        format,
        arrangement,
        roundRobin,
        groupCount,
        qualifiersPerGroup,
        enableResetFinal,
      );
}
