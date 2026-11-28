import 'package:flutter/widgets.dart';

import 'map_pin.dart';

/// Draws maps. A separate class so the rest of the app (and the tests) never depend on
/// Google's map code directly.
abstract interface class MapViewFactory {
  /// A small map that shows [pin]. It cannot be moved by the person.
  Widget preview(MapPin pin);

  /// A map the person can move. [onMoved] is called with the point in the middle of the
  /// map every time the map moves. [start] is where the map opens (null: all of
  /// Bangladesh).
  Widget picker({
    required MapPin? start,
    required void Function(double latitude, double longitude) onMoved,
  });
}
