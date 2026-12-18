// Phone link client — mobile (Android/iOS): dart:io HttpClient.
import 'dart:convert';
import 'dart:io';
import 'phone_link_common.dart';

class PhoneLink {
  static bool get isSupported => true;

  static Future<PhoneLinkInfo?> fetchInfo(String host) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
    try {
      final req = await client.getUrl(Uri.parse('${phoneLinkUrl(host)}/info'));
      final res = await req.close().timeout(const Duration(seconds: 3));
      if (res.statusCode != 200) return null;
      final body = await res.transform(utf8.decoder).join();
      return PhoneLinkInfo.fromJson(jsonDecode(body) as Map<String, dynamic>);
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  static Future<List<String>> fetchPending(String host) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
    try {
      final req = await client.getUrl(Uri.parse('${phoneLinkUrl(host)}/pending'));
      final res = await req.close().timeout(const Duration(seconds: 3));
      if (res.statusCode != 200) return const [];
      return phoneLinkPendingCodes(await res.transform(utf8.decoder).join());
    } catch (_) {
      return const [];
    } finally {
      client.close();
    }
  }

  static Future<bool> sendScan(String host, String code, String barcode) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
    try {
      final req = await client.postUrl(Uri.parse('${phoneLinkUrl(host)}/scan'));
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode({'code': code, 'barcode': barcode}));
      final res = await req.close().timeout(const Duration(seconds: 3));
      await res.drain<void>();
      return res.statusCode == 200;
    } catch (_) {
      return false;
    } finally {
      client.close();
    }
  }
}
