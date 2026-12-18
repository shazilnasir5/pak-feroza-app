// Phone link client: talks to the desktop app's local HTTP server
// (~/workspace/pakferoza-desktop/phone_link_server.js, port 47291).
// Conditional import: web (dart:html) in the Electron desktop build,
// dart:io on the Android/iOS phone app.
export 'phone_link_common.dart';
export 'phone_link_stub.dart'
    if (dart.library.io) 'phone_link_io.dart'
    if (dart.library.html) 'phone_link_web.dart';
