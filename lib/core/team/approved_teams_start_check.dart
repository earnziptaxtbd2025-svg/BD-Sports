import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'registration_repository.dart';

/// Same type as StartCheck of Step 1.4 (written out to avoid an import cycle).
typedef ApprovedTeamsCheck = Future<String?> Function(String tournamentId);

/// A tournament needs at least 2 approved teams to start.
final approvedTeamsStartCheckProvider = Provider<ApprovedTeamsCheck>((ref) {
  return (String tournamentId) async {
    try {
      final teams =
          await ref.read(registrationRepositoryProvider).approvedTeams(tournamentId);
      if (teams.length < 2) return 'At least 2 approved teams are needed.';
      return null;
    } catch (_) {
      return 'Could not check the approved teams.';
    }
  };
});
