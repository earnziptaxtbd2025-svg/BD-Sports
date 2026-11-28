import 'location.dart';

/// The signed-in user's public profile data used by the Home header.
class HomeUser {
  const HomeUser({required this.displayName, this.avatarUrl});

  final String displayName;
  final String? avatarUrl;
}

/// Who is looking at the Home Page: a signed-in user (with an optional saved
/// location) or a guest.
class HomeViewer {
  const HomeViewer({this.user, this.location});

  static const HomeViewer guest = HomeViewer();

  final HomeUser? user;
  final UserLocationProfile? location;

  bool get isGuest => user == null;
}
