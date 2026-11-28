import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../providers/backend_provider.dart';
import '../team/team_image_store.dart';
import '../theme/app_palette.dart';
import 'user_avatar.dart';
import 'team_crest.dart';

String? _publicUrl(String bucket, String path) {
  try {
    return Supabase.instance.client.storage.from(bucket).getPublicUrl(path);
  } catch (_) {
    return null;
  }
}

/// A team logo. Order: picture on this phone, picture on the server, initials.
class TeamImage extends ConsumerWidget {
  const TeamImage({
    super.key,
    required this.name,
    required this.imageKey,
    this.path,
    this.bucket = 'team-logos',
    this.size = 56,
    this.person = false,
  });

  final String name;
  final String imageKey;
  final String? path;
  final String bucket;
  final double size;

  /// Use a person avatar instead of a team crest as fallback.
  final bool person;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Uint8List? bytes = ref.watch(teamImageStoreProvider).get(imageKey);
    final fallback = person
        ? UserAvatar(name: name, size: size)
        : TeamCrest(name: name, size: size, color: context.palette.accent);
    if (bytes != null) {
      return ClipOval(
        child: Image.memory(
          bytes,
          width: size,
          height: size,
          fit: BoxFit.cover,
          excludeFromSemantics: true,
          errorBuilder: (_, __, ___) => fallback,
        ),
      );
    }
    final p = path;
    if (p != null && ref.watch(backendConfiguredProvider)) {
      final url = _publicUrl(bucket, p);
      if (url != null) {
        return ClipOval(
          child: Image.network(
            url,
            width: size,
            height: size,
            fit: BoxFit.cover,
            excludeFromSemantics: true,
            errorBuilder: (_, __, ___) => fallback,
            loadingBuilder: (_, child, progress) =>
                progress == null ? child : fallback,
          ),
        );
      }
    }
    return fallback;
  }
}
