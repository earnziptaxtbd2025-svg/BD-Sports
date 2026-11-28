import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/env.dart';
import 'google_map_view.dart';
import 'map_view_factory.dart';
import 'url_opener.dart';

/// The map drawer, or null while the Google Maps key is not set up in the build. When
/// null, the screens fall back to a Maps link and an "Open in Maps" button.
final mapViewFactoryProvider = Provider<MapViewFactory?>(
  (ref) => Env.mapsEnabled ? const GoogleMapViewFactory() : null,
);

/// Opens links outside the app. Replaced in tests.
final urlOpenerProvider = Provider<UrlOpener>((ref) => const ExternalUrlOpener());
