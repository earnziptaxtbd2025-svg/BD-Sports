import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

/// Picks a small picture (player photos). Tests replace it.
abstract interface class SmallPhotoPicker {
  Future<Uint8List?> pickFromGallery();
}

/// 256 x 256, quality 70.
class ImagePickerSmallPhotoPicker implements SmallPhotoPicker {
  @override
  Future<Uint8List?> pickFromGallery() async {
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 256,
        maxHeight: 256,
        imageQuality: 70,
      );
      return file == null ? null : await file.readAsBytes();
    } catch (_) {
      return null;
    }
  }
}

final smallPhotoPickerProvider = Provider<SmallPhotoPicker>(
  (ref) => ImagePickerSmallPhotoPicker(),
);
