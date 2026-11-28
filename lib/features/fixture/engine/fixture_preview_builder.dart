import '../domain/fixture.dart';
import '../domain/fixture_enums.dart';
import '../domain/fixture_models.dart';

class PreviewSection {
  const PreviewSection({required this.stage, required this.rounds});

  final FixtureStage stage;
  final List<FixtureRound> rounds;

  int get matchCount => rounds.fold<int>(0, (sum, r) => sum + r.matches.length);
}

/// Summary shown on the preview and saved-fixture screens. Pure data, so the
/// widgets only render it.
class FixturePreview {
  const FixturePreview({
    required this.format,
    required this.totalTeams,
    required this.totalMatches,
    required this.totalRounds,
    required this.groupCount,
    required this.sections,
    required this.groups,
  });

  final FixtureFormat format;
  final int totalTeams;
  final int totalMatches;
  final int totalRounds;
  final int groupCount;
  final List<PreviewSection> sections;
  final List<FixtureGroup> groups;
}

abstract final class FixturePreviewBuilder {
  /// Groups consecutive rounds of the same stage, in fixture order. A
  /// Group + Knockout plan therefore yields a group section and a knockout
  /// section; double elimination yields winners, losers and grand final.
  static FixturePreview build(FixturePlan plan) {
    final sections = <PreviewSection>[];
    var currentStage = plan.rounds.isEmpty ? null : plan.rounds.first.stage;
    var buffer = <FixtureRound>[];
    for (final round in plan.rounds) {
      if (round.stage != currentStage) {
        sections.add(PreviewSection(stage: currentStage!, rounds: buffer));
        buffer = <FixtureRound>[];
        currentStage = round.stage;
      }
      buffer.add(round);
    }
    if (currentStage != null && buffer.isNotEmpty) {
      sections.add(PreviewSection(stage: currentStage, rounds: buffer));
    }
    return FixturePreview(
      format: plan.fixture.format,
      totalTeams: plan.fixture.totalTeams,
      totalMatches: plan.fixture.totalMatches,
      totalRounds: plan.fixture.totalRounds,
      groupCount: plan.groups.length,
      sections: sections,
      groups: plan.groups,
    );
  }
}
