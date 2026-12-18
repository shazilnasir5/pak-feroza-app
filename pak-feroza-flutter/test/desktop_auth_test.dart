// Desktop Gmail sign-in — loopback OAuth state machine tests.
// The flow is driven by injected fakes here; the real dart:html calls
// live in desktop_auth_web.dart and the Electron shell in auth_server.js.
import 'package:flutter_test/flutter_test.dart';
import 'package:na_traders/desktop_auth_core.dart';

void main() {
  test('loopback redirect URI is the fixed, registered one', () {
    expect(DesktopAuthConfig.port, 47292);
    expect(DesktopAuthConfig.baseUrl, 'http://127.0.0.1:47292');
    expect(DesktopAuthConfig.redirectUri,
        'http://127.0.0.1:47292/auth/callback');
  });

  test('no auth server -> unavailable (caller falls back to popup)', () async {
    final r = await runLoopbackFlow(
      ping: () async => false,
      start: () async => true,
      pollToken: () async => 'x',
    );
    expect(r.outcome, DesktopAuthOutcome.unavailable);
    expect(r.idToken, isNull);
  });

  test('ping throwing -> unavailable, never throws', () async {
    final r = await runLoopbackFlow(
      ping: () async => throw StateError('boom'),
      start: () async => true,
      pollToken: () async => 'x',
    );
    expect(r.outcome, DesktopAuthOutcome.unavailable);
  });

  test('start failing -> failed', () async {
    final r = await runLoopbackFlow(
      ping: () async => true,
      start: () async => false,
      pollToken: () async => 'x',
    );
    expect(r.outcome, DesktopAuthOutcome.failed);
  });

  test('token arrives on a later poll -> ok with the token', () async {
    var polls = 0;
    final r = await runLoopbackFlow(
      ping: () async => true,
      start: () async => true,
      pollToken: () async {
        polls++;
        return polls >= 3 ? 'id-token-123' : null;
      },
      pollInterval: const Duration(milliseconds: 10),
    );
    expect(r.outcome, DesktopAuthOutcome.ok);
    expect(r.idToken, 'id-token-123');
    expect(polls, 3);
  });

  test('token never arrives -> cancelled after the timeout', () async {
    final r = await runLoopbackFlow(
      ping: () async => true,
      start: () async => true,
      pollToken: () async => null,
      pollInterval: const Duration(milliseconds: 10),
      timeout: const Duration(milliseconds: 50),
    );
    expect(r.outcome, DesktopAuthOutcome.cancelled);
    expect(r.idToken, isNull);
  });

  test('poll throwing keeps waiting until the token arrives', () async {
    var polls = 0;
    final r = await runLoopbackFlow(
      ping: () async => true,
      start: () async => true,
      pollToken: () async {
        polls++;
        if (polls < 2) throw StateError('transient');
        return 'tok';
      },
      pollInterval: const Duration(milliseconds: 10),
    );
    expect(r.outcome, DesktopAuthOutcome.ok);
    expect(r.idToken, 'tok');
  });
}
