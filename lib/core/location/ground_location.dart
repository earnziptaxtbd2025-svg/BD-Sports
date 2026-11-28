import 'map_pin.dart';
import 'maps_link.dart';

/// A ground (playing field): its name and where it is on the map.
/// The map position comes from a pin on the map or from a pasted Google Maps link.
class GroundLocation {
  const GroundLocation({this.name = '', this.pin, this.mapsLink = ''});

  final String name;
  final MapPin? pin;

  /// A link copied from Google Maps. May be empty.
  final String mapsLink;

  bool get isEmpty => name.trim().isEmpty && pin == null && mapsLink.trim().isEmpty;

  /// The link to open in Google Maps: the pasted link if it is acceptable, otherwise a
  /// link made from the pin. Null if there is neither.
  String? get openUrl {
    final link = MapsLink.parse(mapsLink);
    if (link != null) {
      return link.toString();
    }
    return pin?.mapsUrl;
  }

  GroundLocation copyWith({String? name, MapPin? pin, bool clearPin = false, String? mapsLink}) {
    return GroundLocation(
      name: name ?? this.name,
      pin: clearPin ? null : (pin ?? this.pin),
      mapsLink: mapsLink ?? this.mapsLink,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'name': name,
        'pin': pin?.toJson(),
        'link': mapsLink,
      };

  static GroundLocation? fromJson(Object? json) {
    if (json is! Map) {
      return null;
    }
    final name = json['name'];
    final link = json['link'];
    final ground = GroundLocation(
      name: name is String ? name : '',
      pin: MapPin.fromJson(json['pin']),
      mapsLink: link is String && MapsLink.isAcceptable(link) ? link : '',
    );
    return ground.isEmpty ? null : ground;
  }

  @override
  bool operator ==(Object other) =>
      other is GroundLocation &&
      other.name == name &&
      other.pin == pin &&
      other.mapsLink == mapsLink;

  @override
  int get hashCode => Object.hash(name, pin, mapsLink);
}
