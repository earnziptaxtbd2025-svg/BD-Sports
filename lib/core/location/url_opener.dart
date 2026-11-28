import 'package:url_launcher/url_launcher.dart';

/// Opens a web address outside the app, for example Google Maps.
abstract interface class UrlOpener {
  /// Returns true if it was opened.
  Future<bool> open(String url);
}

/// Opens the address in the phone's own app (Google Maps if it is installed, otherwise
/// the browser). Only https addresses are opened.
class ExternalUrlOpener implements UrlOpener {
  const ExternalUrlOpener();

  @override
  Future<bool> open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      return false;
    }
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
