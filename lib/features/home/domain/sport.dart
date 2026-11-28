/// Sports supported in Phase 1A. Badminton, Volleyball and Kabaddi belong to
/// the later expansion roadmap and are intentionally absent.
enum Sport { football, cricket }

/// Category selection on the Home Page: "All" or one concrete [Sport].
enum SportFilter {
  all,
  football,
  cricket;

  /// The concrete sport, or `null` when every supported sport is wanted.
  Sport? get sport {
    switch (this) {
      case SportFilter.all:
        return null;
      case SportFilter.football:
        return Sport.football;
      case SportFilter.cricket:
        return Sport.cricket;
    }
  }
}
