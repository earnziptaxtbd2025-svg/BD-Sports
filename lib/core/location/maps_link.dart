import 'map_pin.dart';

/// Checks and reads links copied from Google Maps.
///
/// Only https links to Google Maps are accepted. Anything else (other websites,
/// `javascript:` and so on) is refused, because the link is later opened for other
/// people.
class MapsLink {
  const MapsLink._();

  static const Set<String> _googleHosts = <String>{
    'google.com',
    'www.google.com',
    'maps.google.com',
    'google.com.bd',
    'www.google.com.bd',
  };

  /// The link as a [Uri] if it is an acceptable Google Maps link, otherwise null.
  static Uri? parse(String? input) {
    final text = input?.trim() ?? '';
    if (text.isEmpty || text.length > 2000) {
      return null;
    }
    final uri = Uri.tryParse(text);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      return null;
    }
    final host = uri.host.toLowerCase();

    if (host == 'maps.app.goo.gl') {
      return uri;
    }
    if (host == 'goo.gl' && uri.path.startsWith('/maps')) {
      return uri;
    }
    if (host == 'maps.google.com') {
      return uri;
    }
    if (_googleHosts.contains(host) && uri.path.startsWith('/maps')) {
      return uri;
    }
    return null;
  }

  /// true if [input] is empty or an acceptable link. For optional form fields.
  static bool isAcceptable(String? input) {
    final text = input?.trim() ?? '';
    return text.isEmpty || parse(text) != null;
  }

  static final List<RegExp> _patterns = <RegExp>[
    // https://www.google.com/maps/@25.74389,89.27522,17z
    RegExp(r'@(-?\d{1,3}\.\d+),(-?\d{1,3}\.\d+)'),
    // ...?q=25.74389,89.27522   ?ll=...   ?query=...   ?destination=...
    RegExp(r'[?&](?:q|ll|query|destination|center)=(-?\d{1,3}\.\d+)(?:,|%2C)(-?\d{1,3}\.\d+)'),
    // ...!3d25.74389!4d89.27522 (inside a place link)
    RegExp(r'!3d(-?\d{1,3}\.\d+)!4d(-?\d{1,3}\.\d+)'),
    // https://www.google.com/maps/place/25.74389,89.27522
    RegExp(r'/place/(-?\d{1,3}\.\d+),(-?\d{1,3}\.\d+)'),
  ];

  /// The point inside the link, or null. Short links (maps.app.goo.gl) hide the point,
  /// so they give null. They can still be opened.
  static MapPin? pinFrom(String? input) {
    final uri = parse(input);
    if (uri == null) {
      return null;
    }
    final text = Uri.decodeFull(uri.toString());
    for (final pattern in _patterns) {
      final match = pattern.firstMatch(text);
      if (match == null) {
        continue;
      }
      final lat = double.tryParse(match.group(1) ?? '');
      final lng = double.tryParse(match.group(2) ?? '');
      if (lat == null || lng == null) {
        continue;
      }
      final pin = MapPin.tryCreate(lat, lng);
      if (pin != null) {
        return pin;
      }
    }
    return null;
  }
}
