import 'package:flutter_test/flutter_test.dart';
import 'package:bd_sports/features/matches/domain/match_validators.dart';
import 'package:bd_sports/features/matches/l10n/match_strings.dart';

void main() {
  final en = matchStrings['en']!;
  final bn = matchStrings['bn']!;

  test('English and Bangla have identical keys', () {
    expect(bn.keys.toSet(), en.keys.toSet());
  });

  test('no empty translations', () {
    for (final m in [en, bn]) {
      for (final e in m.entries) {
        expect(e.value.trim().isNotEmpty, isTrue, reason: e.key);
      }
    }
  });

  test('required spec keys exist', () {
    const required = [
      'match_management', 'tournament_matches', 'all_matches', 'match_details', 'create_match',
      'edit_match', 'match_number', 'team_a', 'team_b', 'select_team', 'select_tournament',
      'match_date', 'start_time', 'end_time', 'ground_name', 'venue_address', 'view_on_map',
      'map_location', 'referee_name', 'referee_contact', 'match_status', 'scheduled', 'ongoing',
      'completed', 'cancelled', 'enter_result', 'save_result', 'edit_result', 'winner', 'draw',
      'final_score', 'goals', 'runs', 'wickets', 'overs', 'match_report', 'report_title',
      'match_summary', 'important_notes', 'save_draft', 'publish_report', 'match_history',
      'no_matches', 'no_approved_teams', 'invalid_match_details', 'select_two_different_teams',
      'invalid_match_date', 'invalid_match_time', 'invalid_score', 'match_created',
      'match_updated', 'result_saved', 'report_saved', 'permission_denied', 'offline_saved',
      'sync_pending', 'sync_failed', 'try_again', 'confirm_match_completion',
      'confirm_result_submission', 'confirm_cancellation',
    ];
    for (final k in required) {
      expect(en.containsKey(k), isTrue, reason: k);
      expect(bn.containsKey(k), isTrue, reason: k);
    }
  });

  test('every MatchError/MatchWarning maps to an existing key', () {
    // Mirrors matchErrorText / matchWarningText keys.
    for (final k in [
      'select_two_different_teams', 'err_team_required', 'err_team_not_approved',
      'err_round_required', 'invalid_match_date', 'invalid_match_time', 'err_end_before_start',
      'err_invalid_coordinates', 'err_invalid_map_url', 'invalid_score', 'err_invalid_overs',
      'err_invalid_wickets', 'err_missing_winner', 'err_draw_with_winner',
      'err_winner_not_participant', 'err_winner_mismatch', 'err_invalid_report',
      'err_status_transition', 'err_result_required', 'permission_denied', 'err_match_not_found',
      'no_approved_teams', 'err_conflict', 'warn_before_start', 'warn_after_end',
      'warn_tournament_closed',
    ]) {
      expect(en.containsKey(k) && bn.containsKey(k), isTrue, reason: k);
    }
    expect(MatchError.values.length, 23); // update the list above if this changes
  });
}
