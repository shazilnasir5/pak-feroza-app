// Formatting helpers, ids, dates, beep.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// A fallback context holder set by main.dart.
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

String newId() =>
    '${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}${(1000 + (DateTime.now().microsecond % 9000))}';

String rs(double v) {
  if (v == v.truncateToDouble()) {
    return 'Rs ${v.toInt()}';
  }
  return 'Rs ${v.toStringAsFixed(0)}';
}

/// '2026-12-07' -> '07-12-2026'
String fmtDate(String d) {
  final parts = d.split('-');
  if (parts.length != 3) return d;
  return '${parts[2]}-${parts[1]}-${parts[0]}';
}

/// '2026-12-07' -> '07-12-26' (chhota saal — ledger mein date
/// aik hi line mein rehti hai, wrap nahi hoti).
String fmtDateShort(String d) {
  final parts = d.split('-');
  if (parts.length != 3) return d;
  final y = parts[0].length == 4 ? parts[0].substring(2) : parts[0];
  return '${parts[2]}-${parts[1]}-$y';
}

String todayStr() {
  final n = DateTime.now();
  return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
}

String monthStr(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';

String monthLabel(String m) {
  const months = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December'
  ];
  final parts = m.split('-');
  if (parts.length != 2) return m;
  final y = int.tryParse(parts[0]) ?? 0;
  final mo = int.tryParse(parts[1]) ?? 1;
  return '${months[(mo - 1).clamp(0, 11)]} $y';
}

/// Phone number ko compare karne layak banao: sirf digits rakho,
/// country code (+92 / 92) aur leading 0 hatao — '0327-5753676',
/// '+92 327 5753676' aur '923275753676' sab '3275753676' ban jate hain.
/// Khata auto-link (phone se customer pehchanna) isi par chalta hai.
String normalizePhone(String phone) {
  var d = phone.replaceAll(RegExp(r'[^0-9]'), '');
  if (d.startsWith('92') && d.length > 10) d = d.substring(2);
  if (d.startsWith('0') && d.length > 10) d = d.substring(1);
  return d;
}

void showToast(String msg) {
  final ctx = navigatorKey.currentContext;
  if (ctx == null) return;
  ScaffoldMessenger.of(ctx).showSnackBar(
    SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
  );
}

/// Steady ~2050 Hz, 0.22 s beep via Android ToneGenerator (no plugin needed).
class Beeper {
  static const _ch = MethodChannel('na_traders/beep');

  static Future<void> beep() async {
    try {
      await _ch.invokeMethod('beep');
    } catch (_) {
      // Fallback: system click — never crash on beep.
      try {
        await SystemSound.play(SystemSoundType.click);
      } catch (_) {}
    }
  }
}
