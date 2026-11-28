/// The five location options of the Home Page Location Selector.
enum LocationScope { nearby, union, upazila, district, country }

/// Administrative level used when asking the backend for area-scoped data.
enum AreaLevel { union, upazila, district }

/// A reference to an administrative area coming from the Step 1.2 location
/// data (id is whatever identifier the backend uses).
class AreaRef {
  const AreaRef({required this.id, required this.name});

  final String id;
  final String name;
}

/// Location information saved on the user's profile (Step 1.2).
class UserLocationProfile {
  const UserLocationProfile({this.union, this.upazila, this.district});

  final AreaRef? union;
  final AreaRef? upazila;
  final AreaRef? district;
}

/// What the repository receives: either nationwide or one concrete area.
class LocationQuery {
  const LocationQuery({this.level, this.areaId});

  static const LocationQuery nationwide = LocationQuery();

  final AreaLevel? level;
  final String? areaId;

  bool get isNationwide => level == null || areaId == null;

  @override
  bool operator ==(Object other) =>
      other is LocationQuery && other.level == level && other.areaId == areaId;

  @override
  int get hashCode => Object.hash(level, areaId);
}

/// A [LocationScope] resolved against the user's profile.
///
/// There is deliberately no GPS here: "Nearby" is *profile-based* (the most
/// specific area saved on the profile). Precise GPS nearby belongs to Phase 3.
class ResolvedLocation {
  const ResolvedLocation({required this.scope, this.level, this.area});

  final LocationScope scope;
  final AreaLevel? level;
  final AreaRef? area;

  bool get isNationwide => scope == LocationScope.country;

  /// True when an area-based scope was chosen but the profile has no such area.
  bool get isMissing => !isNationwide && area == null;

  /// Only valid when [isMissing] is false.
  LocationQuery get query {
    final a = area;
    final l = level;
    if (isNationwide || a == null || l == null) {
      return LocationQuery.nationwide;
    }
    return LocationQuery(level: l, areaId: a.id);
  }

  static ResolvedLocation resolve(
    LocationScope scope,
    UserLocationProfile? profile,
  ) {
    switch (scope) {
      case LocationScope.country:
        return const ResolvedLocation(scope: LocationScope.country);
      case LocationScope.union:
        return ResolvedLocation(
          scope: scope,
          level: AreaLevel.union,
          area: profile?.union,
        );
      case LocationScope.upazila:
        return ResolvedLocation(
          scope: scope,
          level: AreaLevel.upazila,
          area: profile?.upazila,
        );
      case LocationScope.district:
        return ResolvedLocation(
          scope: scope,
          level: AreaLevel.district,
          area: profile?.district,
        );
      case LocationScope.nearby:
        final union = profile?.union;
        if (union != null) {
          return ResolvedLocation(
            scope: scope,
            level: AreaLevel.union,
            area: union,
          );
        }
        final upazila = profile?.upazila;
        if (upazila != null) {
          return ResolvedLocation(
            scope: scope,
            level: AreaLevel.upazila,
            area: upazila,
          );
        }
        final district = profile?.district;
        if (district != null) {
          return ResolvedLocation(
            scope: scope,
            level: AreaLevel.district,
            area: district,
          );
        }
        return const ResolvedLocation(scope: LocationScope.nearby);
    }
  }
}
