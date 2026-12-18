// Phone link client — fallback: no network stack available.
import 'phone_link_common.dart';

class PhoneLink {
  static bool get isSupported => false;
  static Future<PhoneLinkInfo?> fetchInfo(String host) async => null;
  static Future<List<String>> fetchPending(String host) async => const [];
  static Future<bool> sendScan(String host, String code, String barcode) async => false;
}
