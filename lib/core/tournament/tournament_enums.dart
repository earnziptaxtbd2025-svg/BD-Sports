// TournamentStatus (the life of a tournament, Step 1.4) lives in tournament_status.dart.
export 'tournament_status.dart';

/// The sports the app starts with. Badminton, volleyball and kabaddi come in Step 5.6.
enum TournamentSport { football, cricket }

/// How the matches of a tournament are arranged. The fixture generator (Step 1.8)
/// builds the matches from this choice.
enum TournamentFormat {
  knockout,
  league,
  groupStage,
  groupKnockout,
  doubleElimination,
}

/// Cricket match type. The overs can still be changed after choosing one.
enum CricketFormat {
  t10('T10', 10),
  t20('T20', 20),
  odi('ODI', 50);

  const CricketFormat(this.label, this.defaultOvers);

  /// Short name used by cricket people in every language, so it is not translated.
  final String label;
  final int defaultOvers;
}

/// What a team must give when it registers. The organizer chooses this when creating
/// the tournament.
enum TeamEntryMode {
  /// Team name and captain only. Quick for small village tournaments.
  captainOnly,

  /// Team name, captain and the names of the players (a squad list between a
  /// minimum and a maximum). Needed for age checks and squad lock later.
  fullSquad,
}

/// Awards for single players. The organizer ticks the ones that will be given.
enum TournamentAward {
  manOfTournament,
  bestPlayer,
  topScorer,
  bestGoalkeeper,
  topBatsman,
  topBowler;

  /// The awards that make sense for a sport, in the order they are shown.
  static List<TournamentAward> forSport(TournamentSport sport) {
    switch (sport) {
      case TournamentSport.football:
        return const <TournamentAward>[
          manOfTournament,
          bestPlayer,
          topScorer,
          bestGoalkeeper,
        ];
      case TournamentSport.cricket:
        return const <TournamentAward>[
          manOfTournament,
          bestPlayer,
          topBatsman,
          topBowler,
        ];
    }
  }
}

/// Pictures that belong to a tournament. They are kept apart from the tournament data.
enum TournamentPhotoKind { poster, ground, prize }

/// Finds an enum value by its name. Returns null for anything unknown, so damaged or
/// newer saved data never crashes the app.
T? enumByName<T extends Enum>(List<T> values, Object? name) {
  if (name is! String) {
    return null;
  }
  for (final T value in values) {
    if (value.name == name) {
      return value;
    }
  }
  return null;
}
