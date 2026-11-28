import 'package:flutter/material.dart';

import '../../domain/viewer.dart';
import '../l10n/home_strings.dart';
import '../theme/home_tokens.dart';
import 'poster_image.dart';

/// Compact header: brand mark, greeting, optional notification bell, avatar.
///
/// The bell and the avatar tap are only active when the host app passes the
/// corresponding callback (i.e. when the existing notification / profile
/// destinations exist), so there are no dead buttons.
class HomeHeader extends StatelessWidget {
  const HomeHeader({
    super.key,
    required this.viewer,
    this.brand,
    this.onProfileTap,
    this.onNotificationsTap,
  });

  final HomeViewer viewer;

  /// The app's existing logo / brand mark. Falls back to a neutral icon.
  final Widget? brand;
  final VoidCallback? onProfileTap;
  final VoidCallback? onNotificationsTap;

  @override
  Widget build(BuildContext context) {
    final s = HomeStrings.of(context);
    final user = viewer.user;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        HomeSpacing.l,
        HomeSpacing.m,
        HomeSpacing.s,
        0,
      ),
      child: Row(
        children: <Widget>[
          SizedBox(width: 40, height: 40, child: brand ?? const _DefaultBrand()),
          const SizedBox(width: HomeSpacing.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(s.welcome, style: HomeText.caption),
                Text(
                  user?.displayName ?? s.guestSubtitle,
                  maxLines: user == null ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: user == null
                      ? HomeText.meta.copyWith(color: HomeColors.textPrimary)
                      : HomeText.cardTitle,
                ),
              ],
            ),
          ),
          if (onNotificationsTap != null)
            IconButton(
              onPressed: onNotificationsTap,
              tooltip: s.notifications,
              icon: const Icon(
                Icons.notifications_none_rounded,
                color: HomeColors.textPrimary,
              ),
            ),
          _Avatar(
            url: user?.avatarUrl,
            label: s.profile,
            onTap: onProfileTap,
          ),
          const SizedBox(width: HomeSpacing.s),
        ],
      ),
    );
  }
}

class _DefaultBrand extends StatelessWidget {
  const _DefaultBrand();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: HomeColors.accent,
        borderRadius: BorderRadius.circular(HomeRadius.s),
      ),
      child: const Icon(Icons.sports_soccer, color: HomeColors.onAccent),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.url, required this.label, required this.onTap});

  final String? url;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final avatar = Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: HomeColors.border, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: PosterImage(url: url, fallbackIcon: Icons.person_rounded),
    );
    if (onTap == null) return avatar;
    return Semantics(
      button: true,
      label: label,
      child: InkResponse(
        onTap: onTap,
        radius: 28,
        // 48dp touch target around the 40dp avatar.
        child: SizedBox(width: 48, height: 48, child: Center(child: avatar)),
      ),
    );
  }
}
