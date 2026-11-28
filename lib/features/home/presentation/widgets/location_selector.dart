import 'package:flutter/material.dart';

import '../../domain/location.dart';
import '../l10n/home_strings.dart';
import '../theme/home_tokens.dart';

IconData _scopeIcon(LocationScope scope) {
  switch (scope) {
    case LocationScope.nearby:
      return Icons.near_me_outlined;
    case LocationScope.union:
      return Icons.home_work_outlined;
    case LocationScope.upazila:
      return Icons.location_city_outlined;
    case LocationScope.district:
      return Icons.map_outlined;
    case LocationScope.country:
      return Icons.public_rounded;
  }
}

/// The pill under the header showing the active location; opens the sheet.
class LocationSelectorButton extends StatelessWidget {
  const LocationSelectorButton({
    super.key,
    required this.location,
    required this.onTap,
  });

  final ResolvedLocation location;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = HomeStrings.of(context);
    final scopeText = s.scopeLabel(location.scope);
    final String value;
    if (location.isNationwide) {
      value = scopeText;
    } else {
      value = '$scopeText · ${location.area?.name ?? s.notSetInProfile}';
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(HomeSpacing.l, HomeSpacing.l, HomeSpacing.l, 0),
      child: Semantics(
        button: true,
        label: '${s.locationLabel}: $value. ${s.selectLocation}',
        child: ExcludeSemantics(
          child: Material(
            color: HomeColors.card,
            borderRadius: BorderRadius.circular(HomeRadius.m),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Container(
                constraints: const BoxConstraints(minHeight: 56),
                padding: const EdgeInsets.symmetric(
                  horizontal: HomeSpacing.m,
                  vertical: HomeSpacing.s,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(HomeRadius.m),
                  border: Border.all(color: HomeColors.border),
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.location_on_rounded,
                      color: HomeColors.accent,
                      size: 22,
                    ),
                    const SizedBox(width: HomeSpacing.m),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(s.locationLabel, style: HomeText.caption),
                          Text(
                            value,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: HomeText.cardTitle,
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.expand_more_rounded,
                      color: HomeColors.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens the location bottom sheet and returns the picked scope (or null).
Future<LocationScope?> showLocationSheet(
  BuildContext context, {
  required LocationScope selected,
  required UserLocationProfile? profile,
}) {
  return showModalBottomSheet<LocationScope>(
    context: context,
    isScrollControlled: true,
    backgroundColor: HomeColors.card,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(HomeRadius.l)),
    ),
    builder: (sheetContext) => _LocationSheet(selected: selected, profile: profile),
  );
}

class _LocationSheet extends StatelessWidget {
  const _LocationSheet({required this.selected, required this.profile});

  final LocationScope selected;
  final UserLocationProfile? profile;

  @override
  Widget build(BuildContext context) {
    final s = HomeStrings.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          HomeSpacing.l,
          0,
          HomeSpacing.l,
          HomeSpacing.l,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(s.selectLocation, style: HomeText.section),
            const SizedBox(height: HomeSpacing.m),
            for (final scope in LocationScope.values)
              Padding(
                padding: const EdgeInsets.only(bottom: HomeSpacing.s),
                child: _ScopeOption(
                  key: Key('home.location.${scope.name}'),
                  scope: scope,
                  selected: scope == selected,
                  subtitle: _subtitle(s, scope),
                  onTap: () => Navigator.of(context).pop(scope),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _subtitle(HomeStrings s, LocationScope scope) {
    if (scope == LocationScope.country) return s.scopeDescription(scope);
    final resolved = ResolvedLocation.resolve(scope, profile);
    final name = resolved.area?.name;
    if (name == null) return s.notSetInProfile;
    return scope == LocationScope.nearby
        ? '${s.scopeDescription(scope)} · $name'
        : name;
  }
}

class _ScopeOption extends StatelessWidget {
  const _ScopeOption({
    super.key,
    required this.scope,
    required this.selected,
    required this.subtitle,
    required this.onTap,
  });

  final LocationScope scope;
  final bool selected;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = HomeStrings.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: '${s.scopeLabel(scope)}. $subtitle',
      child: ExcludeSemantics(
        child: Material(
          color: selected
              ? HomeColors.accent.withAlpha(30)
              : HomeColors.elevated,
          borderRadius: BorderRadius.circular(HomeRadius.m),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 60),
              padding: const EdgeInsets.symmetric(
                horizontal: HomeSpacing.m,
                vertical: HomeSpacing.s,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(HomeRadius.m),
                border: Border.all(
                  color: selected ? HomeColors.accent : HomeColors.border,
                ),
              ),
              child: Row(
                children: <Widget>[
                  Icon(
                    _scopeIcon(scope),
                    color: selected
                        ? HomeColors.accent
                        : HomeColors.textSecondary,
                  ),
                  const SizedBox(width: HomeSpacing.m),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(s.scopeLabel(scope), style: HomeText.cardTitle),
                        Text(
                          subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: HomeText.meta,
                        ),
                      ],
                    ),
                  ),
                  if (selected)
                    const Icon(
                      Icons.check_circle_rounded,
                      color: HomeColors.accent,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
