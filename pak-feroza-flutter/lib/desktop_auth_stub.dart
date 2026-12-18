// Desktop Gmail sign-in — fallback (Android/iOS): no loopback server
// exists there, so the loopback flow is always unavailable and the
// caller falls back to the google_sign_in plugin.
import 'desktop_auth_core.dart';

class DesktopAuth {
  static Future<DesktopAuthResult> signInViaLoopback() async =>
      const DesktopAuthResult(DesktopAuthOutcome.unavailable);
}
