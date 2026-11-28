/// A point on the map (a ground). Only points inside Bangladesh are accepted, which
/// also catches a wrong number or a link from another country.
class MapPin {
  const MapPin(this.latitude, this.longitude);

  final double latitude;
  final double longitude;

  // A box around Bangladesh with a small margin.
  static const double minLatitude = 20.5;
  static const double maxLatitude = 26.7;
  static const double minLongitude = 88.0;
  static const double maxLongitude = 92.8;

  /// A pin at these numbers, or null if they are not a real point inside Bangladesh.
  static MapPin? tryCreate(double latitude, double longitude) {
    if (!latitude.isFinite || !longitude.isFinite) {
      return null;
    }
    if (latitude < minLatitude ||
        latitude > maxLatitude ||
        longitude < minLongitude ||
        longitude > maxLongitude) {
      return null;
    }
    return MapPin(latitude, longitude);
  }

  /// A link that opens this point in Google Maps (the official Maps URL form).
  String get mapsUrl =>
      'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude';

  /// For showing to people, for example "25.74389, 89.27522".
  String get coordinatesText =>
      '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';

  Map<String, Object?> toJson() => <String, Object?>{'lat': latitude, 'lng': longitude};

  static MapPin? fromJson(Object? json) {
    if (json is! Map) {
      return null;
    }
    final lat = json['lat'];
    final lng = json['lng'];
    if (lat is! num || lng is! num) {
      return null;
    }
    return tryCreate(lat.toDouble(), lng.toDouble());
  }

  @override
  bool operator ==(Object other) =>
      other is MapPin &&
      other.latitude == latitude &&
      other.longitude == longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude);
}
