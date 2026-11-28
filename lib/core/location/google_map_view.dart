import 'package:flutter/widgets.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'map_pin.dart';
import 'map_view_factory.dart';

/// The Google map inside the app. It needs a Google Maps key in the build (see
/// docs/LOCATION.md). Without the key the map stays blank.
class GoogleMapViewFactory implements MapViewFactory {
  const GoogleMapViewFactory();

  /// The middle of Bangladesh.
  static const LatLng _bangladesh = LatLng(23.685, 90.3563);

  @override
  Widget preview(MapPin pin) {
    final target = LatLng(pin.latitude, pin.longitude);
    return GoogleMap(
      initialCameraPosition: CameraPosition(target: target, zoom: 15),
      markers: <Marker>{
        Marker(markerId: const MarkerId('ground'), position: target),
      },
      liteModeEnabled: true,
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
      myLocationButtonEnabled: false,
      compassEnabled: false,
    );
  }

  @override
  Widget picker({
    required MapPin? start,
    required void Function(double latitude, double longitude) onMoved,
  }) {
    final target = start == null
        ? _bangladesh
        : LatLng(start.latitude, start.longitude);
    return GoogleMap(
      initialCameraPosition: CameraPosition(
        target: target,
        zoom: start == null ? 6.8 : 16,
      ),
      onCameraMove: (position) =>
          onMoved(position.target.latitude, position.target.longitude),
      mapToolbarEnabled: false,
      myLocationButtonEnabled: false,
      rotateGesturesEnabled: false,
      tiltGesturesEnabled: false,
    );
  }
}
