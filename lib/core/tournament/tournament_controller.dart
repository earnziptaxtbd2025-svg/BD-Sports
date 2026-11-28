import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/access_policy.dart';
import '../auth/current_user_provider.dart';
import '../auth/permission.dart';
import '../providers/backend_provider.dart';
import '../public_links/short_id.dart';
import '../sync/outbox.dart';
import 'tournament.dart';
import 'tournament_draft.dart';
import 'tournament_enums.dart';
import 'tournament_repository.dart';
import 'tournament_sync_handler.dart';

/// Saves a new tournament. It is written on the phone first, so it works without
/// internet. When the server is connected, the change is queued and sent when online
/// (same way as the profile, see `ProfileController`).
class TournamentController {
  TournamentController(this._ref);

  final Ref _ref;

  /// [submit] true sends the tournament for review (status pending approval).
  /// false keeps it as a draft that only its organizer can see.
  Future<Tournament> create(TournamentDraft draft, {required bool submit}) async {
    final user = _ref.read(currentUserProvider);
    if (user == null || !AccessPolicy.can(user, Permission.createTournament)) {
      throw StateError('This person may not create a tournament.');
    }

    final TournamentRepository repository = _ref.read(tournamentRepositoryProvider);
    String id = ShortId.generate();
    while (repository.byId(id) != null) {
      id = ShortId.generate();
    }

    final Tournament tournament = draft.toTournament(
      id: id,
      organizerId: user.id,
      status: submit ? TournamentStatus.pendingApproval : TournamentStatus.draft,
      createdAt: DateTime.now().toUtc(),
    );

    await repository.save(
      tournament,
      photos: <TournamentPhotoKind, Uint8List>{
        if (draft.poster != null) TournamentPhotoKind.poster: draft.poster!,
        if (draft.groundPhoto != null) TournamentPhotoKind.ground: draft.groundPhoto!,
        if (draft.prizePhoto != null) TournamentPhotoKind.prize: draft.prizePhoto!,
      },
    );
    _ref.read(myTournamentsProvider.notifier).refresh();

    if (_ref.read(backendConfiguredProvider)) {
      await _ref.read(outboxProvider.notifier).enqueue(
            TournamentSyncHandler.type,
            tournament.toJson(),
          );
    }
    return tournament;
  }
}

final tournamentControllerProvider = Provider<TournamentController>(
  (ref) => TournamentController(ref),
);
