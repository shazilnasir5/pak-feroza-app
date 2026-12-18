// Desktop Gmail sign-in — loopback OAuth client (web / Electron only).
// Talks to the Electron shell's auth server on http://127.0.0.1:47292
// (auth_server.js). The web app runs from file://, so requests go to
// 127.0.0.1 on the same machine — the server answers with CORS *, so
// this is allowed, exactly like the phone-link client.
import 'dart:convert';

// Ye file sirf web build mein import hoti hai (conditional import).
// ignore: deprecated_member_use, avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'desktop_auth_core.dart';

class DesktopAuth {
  static Future<bool> _ping() async {
    try {
      final res = await html.HttpRequest.request(
        '${DesktopAuthConfig.baseUrl}/auth/ping',
        method: 'GET',
      ).timeout(const Duration(seconds: 3));
      return res.status == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> _start() async {
    try {
      final res = await html.HttpRequest.request(
        '${DesktopAuthConfig.baseUrl}/auth/start',
        method: 'GET',
      ).timeout(const Duration(seconds: 5));
      return res.status == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> _pollToken() async {
    try {
      final res = await html.HttpRequest.request(
        '${DesktopAuthConfig.baseUrl}/auth/token',
        method: 'GET',
      ).timeout(const Duration(seconds: 3));
      if (res.status == 200 && res.responseText != null) {
        final j = jsonDecode(res.responseText!) as Map<String, dynamic>;
        final t = j['idToken'] as String?;
        return (t != null && t.isNotEmpty) ? t : null;
      }
    } catch (_) {}
    return null;
  }

  /// Loopback OAuth via the Electron shell. Returns [DesktopAuthOutcome.ok]
  /// with the Firebase ID token when the user finished in the browser.
  static Future<DesktopAuthResult> signInViaLoopback() =>
      runLoopbackFlow(ping: _ping, start: _start, pollToken: _pollToken);
}
