// Phone link — shared types + fallback (neither io nor html).
import 'dart:convert';

class PhoneLinkInfo {
  final String code;
  final String? lanIp;
  final int queued;
  const PhoneLinkInfo({required this.code, this.lanIp, this.queued = 0});
  factory PhoneLinkInfo.fromJson(Map<String, dynamic> j) => PhoneLinkInfo(
        code: j['code'] as String? ?? '',
        lanIp: j['lanIp'] as String?,
        queued: j['queued'] as int? ?? 0,
      );
}

/// Desktop Scan card polls /pending this often while the Scan tab is
/// open and listening. 500ms: a phone scan lands in the laptop cart
/// within ~half a second (build #6 used 2s and felt late). Localhost
/// polls are near-free — one tiny GET per interval, 3s timeout.
const kPhoneLinkPollInterval = Duration(milliseconds: 500);

/// Phone link server base URL for a host (IP or 127.0.0.1).
String phoneLinkUrl(String host) => 'http://$host:47291';

/// Decodes a /pending body: {'codes': [...]}.
List<String> phoneLinkPendingCodes(String body) {
  try {
    final j = jsonDecode(body) as Map<String, dynamic>;
    final codes = j['codes'];
    if (codes is List) return codes.map((e) => e.toString()).toList();
  } catch (_) {}
  return const [];
}
