/// Enumerations of the Fixture Generator (Step 1.8).
///
/// Every enum has a stable `wire` value used in JSON, local storage and SQL.
library;

enum FixtureFormat {
  knockout('knockout'),
  league('league'),
  groupStage('group_stage'),
  groupKnockout('group_knockout'),
  doubleElimination('double_elimination');

  const FixtureFormat(this.wire);
  final String wire;

  bool get hasGroups =>
      this == FixtureFormat.groupStage || this == FixtureFormat.groupKnockout;

  bool get isBracket =>
      this == FixtureFormat.knockout || this == FixtureFormat.doubleElimination;

  static FixtureFormat? tryParse(Object? value) {
    for (final v in values) {
      if (v.wire == value) return v;
    }
    return null;
  }
}

enum FixtureStatus {
  draft('draft'),
  confirmed('confirmed'),
  superseded('superseded');

  const FixtureStatus(this.wire);
  final String wire;

  static FixtureStatus? tryParse(Object? value) {
    for (final v in values) {
      if (v.wire == value) return v;
    }
    return null;
  }
}

/// Stage a round belongs to. Used to build the preview sections.
enum FixtureStage {
  league('league'),
  group('group'),
  knockout('knockout'),
  winners('winners'),
  losers('losers'),
  grandFinal('grand_final');

  const FixtureStage(this.wire);
  final String wire;

  static FixtureStage? tryParse(Object? value) {
    for (final v in values) {
      if (v.wire == value) return v;
    }
    return null;
  }
}

enum BracketType {
  none('none'),
  knockout('knockout'),
  winners('winners'),
  losers('losers'),
  grandFinal('grand_final'),

  /// Optional second grand final. Only generated when the tournament rule
  /// `enableResetFinal` is explicitly configured.
  resetFinal('reset_final');

  const BracketType(this.wire);
  final String wire;

  static BracketType? tryParse(Object? value) {
    for (final v in values) {
      if (v.wire == value) return v;
    }
    return null;
  }
}

enum SourceType {
  team('team'),
  winnerOf('winner_of'),
  loserOf('loser_of'),
  groupPosition('group_position');

  const SourceType(this.wire);
  final String wire;

  static SourceType? tryParse(Object? value) {
    for (final v in values) {
      if (v.wire == value) return v;
    }
    return null;
  }
}

enum RoundRobinType {
  single('single', 1),
  double('double', 2);

  const RoundRobinType(this.wire, this.cycles);
  final String wire;

  /// How many times every pair of teams meets.
  final int cycles;

  static RoundRobinType? tryParse(Object? value) {
    for (final v in values) {
      if (v.wire == value) return v;
    }
    return null;
  }
}

enum ArrangementMethod {
  automatic('automatic'),
  random('random'),
  manual('manual');

  const ArrangementMethod(this.wire);
  final String wire;

  static ArrangementMethod? tryParse(Object? value) {
    for (final v in values) {
      if (v.wire == value) return v;
    }
    return null;
  }
}
