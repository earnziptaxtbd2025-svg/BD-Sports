import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth/profile_sync_handler.dart';
import '../sync/pending_operation.dart';
import '../sync/sync_handler.dart';
import 'tournament.dart';
import 'tournament_row.dart';

/// Saves a tournament on the server. Safe to send twice: it is an upsert on the
/// tournament id. The server lets the organizer save only drafts and tournaments that
/// wait for review; only an admin can publish (see 0003_tournaments.sql).
///
/// Pictures are not sent yet: uploading them to storage is part of the backend stage.
class TournamentSyncHandler implements SyncHandler {
  TournamentSyncHandler(this._client);

  static const String type = 'tournament.save';

  final SupabaseClient _client;

  @override
  Future<SyncResult> handle(PendingOperation operation) async {
    // Always the signed-in person, never an id from the queued data.
    final String? userId = _client.auth.currentUser?.id;
    if (userId == null) {
      return const SyncRetry('Not signed in yet.');
    }

    final Tournament? tournament = Tournament.fromJson(operation.payload);
    if (tournament == null) {
      return const SyncRejected('Tournament data is damaged.');
    }

    try {
      await _client
          .from('tournaments')
          .upsert(tournamentRow(tournament, userId), onConflict: 'id');
      return const SyncSuccess();
    } on PostgrestException catch (error) {
      return classifyDatabaseError(error.code, error.message);
    } catch (error) {
      return SyncRetry(error.toString());
    }
  }
}
