// Phone link client tests.
// NOTE: TestWidgetsFlutterBinding intercepts every HttpClient request and
// returns 400, so these tests clear HttpOverrides.global first — the
// client then talks to a real in-test HTTP server (same endpoints as the
// Electron phone_link_server.js).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:na_traders/phone_link.dart';

void main() {
  setUpAll(() {
    // Restore real networking for this file (see note above).
    HttpOverrides.global = null;
  });

  test('phone link client: info/scan/pending round-trip', () async {
    // In-test stand-in for the Electron server (same endpoints).
    final server = await HttpServer.bind('127.0.0.1', 47291);
    const code = '1234';
    final queue = <String>[];
    server.listen((req) async {
      req.response.headers.set('Access-Control-Allow-Origin', '*');
      if (req.uri.path == '/info') {
        req.response.write(jsonEncode(
            {'code': code, 'lanIp': '127.0.0.1', 'port': 47291, 'queued': queue.length}));
      } else if (req.uri.path == '/scan') {
        final body = jsonDecode(await utf8.decoder.bind(req).join()) as Map<String, dynamic>;
        if (body['code'] == code) {
          queue.add(body['barcode'] as String);
          req.response.write(jsonEncode({'ok': true}));
        } else {
          req.response.statusCode = 403;
          req.response.write(jsonEncode({'ok': false}));
        }
      } else if (req.uri.path == '/pending') {
        final codes = List<String>.from(queue);
        queue.clear();
        req.response.write(jsonEncode({'codes': codes}));
      } else {
        req.response.statusCode = 404;
      }
      await req.response.close();
    });
    try {
      final info = await PhoneLink.fetchInfo('127.0.0.1');
      expect(info?.code, '1234');
      expect(info?.lanIp, '127.0.0.1');
      expect(await PhoneLink.sendScan('127.0.0.1', '0000', 'PF000001'), isFalse);
      expect(await PhoneLink.sendScan('127.0.0.1', '1234', 'PF000001'), isTrue);
      expect(await PhoneLink.sendScan('127.0.0.1', '1234', 'NA000008'), isTrue);
      expect(await PhoneLink.fetchPending('127.0.0.1'), ['PF000001', 'NA000008']);
      expect(await PhoneLink.fetchPending('127.0.0.1'), isEmpty);
    } finally {
      await server.close(force: true);
    }
  });

  test('phone link client: no server -> null / empty / false, never throws',
      () async {
    expect(await PhoneLink.fetchInfo('127.0.0.1'), isNull);
    expect(await PhoneLink.fetchPending('127.0.0.1'), isEmpty);
    expect(await PhoneLink.sendScan('127.0.0.1', '1234', 'PF000001'), isFalse);
  });
}
