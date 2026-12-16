import 'room.dart';

/// Invite links. A friend taps https://ludo-friends-6b56e.web.app/join/CODE:
/// with the app installed it opens straight into "Join game" with the code
/// filled in; otherwise the web page shows the code and an "Open" button,
/// which uses the ludofriends://join/CODE form.
abstract final class Invite {
  static const host = 'ludo-friends-6b56e.web.app';
  static const scheme = 'ludofriends';

  static String link(String code) => 'https://$host/join/$code';

  static String shareText(String code) =>
      'Play Ludo with me! Tap to join my game:\n${link(code)}\n\n'
      'Or open Ludo Friends, tap "Play online" and enter code $code';

  /// The room code in an invite link, or null if [uri] isn't one.
  static String? codeFrom(Uri uri) {
    String? raw;
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if ((uri.scheme == 'https' || uri.scheme == 'http') &&
        (uri.host == host || uri.host == 'ludo-friends-6b56e.firebaseapp.com') &&
        segments.length >= 2 &&
        segments[0] == 'join') {
      raw = segments[1];
    } else if (uri.scheme == scheme && uri.host == 'join' && segments.isNotEmpty) {
      raw = segments[0];
    }
    if (raw == null) return null;
    final code = Room.normalizeCode(raw);
    return code.length == Room.codeLength ? code : null;
  }
}
