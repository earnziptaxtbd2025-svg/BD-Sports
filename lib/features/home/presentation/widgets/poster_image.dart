import 'package:flutter/material.dart';

import '../theme/home_tokens.dart';

/// Effective text scale (already clamped by the Home Page).
double textScaleOf(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(16) / 16;

/// Network poster with a loading placeholder, error fallback, validated URL
/// and decode size capped to the real layout size (cheap on budget phones).
///
/// Must be placed under bounded constraints (e.g. inside a sized box/stack).
class PosterImage extends StatelessWidget {
  const PosterImage({
    super.key,
    required this.url,
    this.fallbackIcon = Icons.emoji_events_rounded,
  });

  final String? url;
  final IconData fallbackIcon;

  static bool isLoadable(String? url) {
    if (url == null || url.trim().isEmpty) return false;
    final uri = Uri.tryParse(url.trim());
    return uri != null &&
        uri.hasAuthority &&
        (uri.scheme == 'https' || uri.scheme == 'http');
  }

  @override
  Widget build(BuildContext context) {
    final value = url?.trim();
    if (value == null || !isLoadable(value)) {
      return PosterFallback(icon: fallbackIcon);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.hasBoundedWidth ? constraints.maxWidth : 480.0;
        final dpr = MediaQuery.devicePixelRatioOf(context);
        final cacheWidth = (width * dpr).round().clamp(96, 1080).toInt();
        return SizedBox.expand(
          child: Image.network(
            value,
            fit: BoxFit.cover,
            cacheWidth: cacheWidth,
            gaplessPlayback: true,
            excludeFromSemantics: true,
            loadingBuilder: (context, child, progress) {
              if (progress == null) return child;
              return const ColoredBox(color: HomeColors.elevated);
            },
            errorBuilder: (context, error, stack) =>
                PosterFallback(icon: fallbackIcon),
          ),
        );
      },
    );
  }
}

class PosterFallback extends StatelessWidget {
  const PosterFallback({super.key, required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[HomeColors.elevated, HomeColors.backgroundSecondary],
        ),
      ),
      child: Center(
        child: Icon(icon, size: 40, color: HomeColors.textMuted),
      ),
    );
  }
}

/// Circular team logo with an initial-letter fallback.
class TeamLogo extends StatelessWidget {
  const TeamLogo({super.key, required this.name, required this.url, this.size = 44});

  final String name;
  final String? url;
  final double size;

  String get _initial {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    return String.fromCharCode(trimmed.runes.first).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final fallback = Center(
      child: Text(
        _initial,
        style: HomeText.cardTitle.copyWith(color: HomeColors.accent),
      ),
    );
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: HomeColors.elevated,
      ),
      clipBehavior: Clip.antiAlias,
      child: PosterImage.isLoadable(url)
          ? Image.network(
              url!.trim(),
              fit: BoxFit.cover,
              cacheWidth: 128,
              excludeFromSemantics: true,
              errorBuilder: (context, error, stack) => fallback,
              loadingBuilder: (context, child, progress) =>
                  progress == null ? child : fallback,
            )
          : fallback,
    );
  }
}
