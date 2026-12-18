// Desktop Gmail sign-in — loopback OAuth via the Electron shell's
// local auth server (auth_server.js, port 47292). Conditional import:
// web (dart:html) in the Electron desktop build, stub on Android/iOS.
export 'desktop_auth_core.dart';
export 'desktop_auth_stub.dart'
    if (dart.library.html) 'desktop_auth_web.dart';
