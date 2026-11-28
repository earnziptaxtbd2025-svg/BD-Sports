import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'tournament_enums.dart';

/// Lets the person choose a picture for a tournament. A separate class so tests can
/// replace it, like `PhotoPicker` for profile photos.
abstract interface class TournamentPhotoPicker {
  /// Returns the chosen picture as JPEG bytes, or null if nothing was chosen.
  Future<Uint8List?> pick(TournamentPhotoKind kind);
}

/// Opens the phone's gallery. Pictures are shrunk (posters to 1024 pixels, the others
/// to 800) so they stay small on the phone and are quick to upload on a slow line.
class GalleryTournamentPhotoPicker implements TournamentPhotoPicker {
  const GalleryTournamentPhotoPicker();

  @override
  Future<Uint8List?> pick(TournamentPhotoKind kind) async {
    final double size = kind == TournamentPhotoKind.poster ? 1024 : 800;
    final XFile? file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: size,
      maxHeight: size,
      imageQuality: 70,
    );
    if (file == null) {
      return null;
    }
    return file.readAsBytes();
  }
}

final tournamentPhotoPickerProvider = Provider<TournamentPhotoPicker>(
  (ref) => const GalleryTournamentPhotoPicker(),
);
