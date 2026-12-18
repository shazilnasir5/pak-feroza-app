// Desktop Gmail sign-in — loopback OAuth state machine.
// Platform-independent: the Electron shell owns the OAuth dance
// (~/workspace/pakferoza-desktop/auth_server.js on 127.0.0.1:47292).
// It opens the system browser, catches the redirect, exchanges the code
// (PKCE, no client secret) and holds the Firebase ID token for one read.
// This file only drives that server: probe -> start -> poll for the token.
// The dart:html calls live in desktop_auth_web.dart; tests inject fakes.
import 'dart:async';

/// Fixed loopback auth server (Electron shell). The port is FIXED because
/// the redirect URI below must be registered exactly in Google Cloud
/// Console (a Web OAuth client matches redirect URIs literally).
class DesktopAuthConfig {
  static const int port = 47292;
  static const String baseUrl = 'http://127.0.0.1:47292';
  static const String redirectUri = 'http://127.0.0.1:47292/auth/callback';
}

enum DesktopAuthOutcome {
  /// The browser flow finished and an ID token is ready.
  ok,

  /// No local auth server answered (plain browser, or the Electron
  /// shell could not start it) — the caller may fall back to the
  /// google_sign_in plugin popup.
  unavailable,

  /// The user never finished in the browser (closed it, or the wait
  /// timed out) — do NOT fall back to the popup on file://.
  cancelled,

  /// The server answered but the flow could not start.
  failed,
}

class DesktopAuthResult {
  final DesktopAuthOutcome outcome;
  final String? idToken;
  const DesktopAuthResult(this.outcome, [this.idToken]);
}

/// Runs the loopback flow against injected server calls, so tests can
/// drive it with fakes and the real web client only supplies dart:html.
/// [ping] is true when the local auth server answers; [start] is true
/// when the system browser was opened; [pollToken] returns the ID token
/// once the user finished in the browser, else null.
Future<DesktopAuthResult> runLoopbackFlow({
  required Future<bool> Function() ping,
  required Future<bool> Function() start,
  required Future<String?> Function() pollToken,
  Duration pollInterval = const Duration(seconds: 1),
  Duration timeout = const Duration(seconds: 120),
}) async {
  try {
    if (!await ping()) {
      return const DesktopAuthResult(DesktopAuthOutcome.unavailable);
    }
  } catch (_) {
    return const DesktopAuthResult(DesktopAuthOutcome.unavailable);
  }
  try {
    if (!await start()) {
      return const DesktopAuthResult(DesktopAuthOutcome.failed);
    }
  } catch (_) {
    return const DesktopAuthResult(DesktopAuthOutcome.failed);
  }
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    try {
      final token = await pollToken();
      if (token != null && token.isNotEmpty) {
        return DesktopAuthResult(DesktopAuthOutcome.ok, token);
      }
    } catch (_) {
      // Transient poll failure — keep waiting until the deadline.
    }
    await Future.delayed(pollInterval);
  }
  return const DesktopAuthResult(DesktopAuthOutcome.cancelled);
}
