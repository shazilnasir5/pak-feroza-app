// Phone link client — desktop (Electron web build): dart:html HttpRequest.
// The web app runs from file://, so requests go to http://127.0.0.1:47291
// (same machine) — the server answers with CORS *, so this is allowed.
import 'dart:convert';
// Ye file sirf web build mein import hoti hai (conditional import).
// ignore: deprecated_member_use, avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'phone_link_common.dart';

class PhoneLink {
  static bool get isSupported => true;

  static Future<PhoneLinkInfo?> fetchInfo(String host) async {
    try {
      final res = await html.HttpRequest.request('${phoneLinkUrl(host)}/info', method: 'GET')
          .timeout(const Duration(seconds: 3));
      if (res.status == 200 && res.responseText != null) {
        return PhoneLinkInfo.fromJson(jsonDecode(res.responseText!) as Map<String, dynamic>);
      }
    } catch (_) {}
    return null;
  }

  static Future<List<String>> fetchPending(String host) async {
    try {
      final res = await html.HttpRequest.request('${phoneLinkUrl(host)}/pending', method: 'GET')
          .timeout(const Duration(seconds: 3));
      if (res.status == 200 && res.responseText != null) {
        return phoneLinkPendingCodes(res.responseText!);
      }
    } catch (_) {}
    return const [];
  }

  static Future<bool> sendScan(String host, String code, String barcode) async {
    try {
      final res = await html.HttpRequest.request(
        '${phoneLinkUrl(host)}/scan',
        method: 'POST',
        sendData: jsonEncode({'code': code, 'barcode': barcode}),
        requestHeaders: {'Content-Type': 'application/json'},
      ).timeout(const Duration(seconds: 3));
      return res.status == 200;
    } catch (_) {
      return false;
    }
  }
}
