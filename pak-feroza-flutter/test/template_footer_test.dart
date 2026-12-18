// Template footer tests (build #7, item 3).
// The template's own footer (phones, website, tagline, cities) must be
// present in the assets the documents use — NOT a redraw:
//   - assets/pf_template_bg.jpg: full page-1 background for the Bill /
//     Invoice / Quotation / Rate List / Ledger PDFs. The footer bars sit
//     at ~69-75% of the page height; that band must carry the orange /
//     teal footer, not blank white (build #6's bg had no footer at all).
//   - assets/pf_footer.jpg: footer slice for the rate-list WhatsApp
//     image and the ledger PNG (PfTemplateBottom). Build #6's slice was
//     100% blank white — both image cards shipped with no footer.
// These tests decode the assets and check the footer band pixels.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<Uint8List> _rgba(String asset) async {
  final data = await rootBundle.load(asset);
  final codec =
      await ui.instantiateImageCodec(data.buffer.asUint8List());
  final frame = await codec.getNextFrame();
  final bytes =
      await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
  return bytes!.buffer.asUint8List();
}

({int nonWhite, int orange, int teal}) _sample(
    Uint8List rgba, int w, int h, double y0, double y1) {
  var nonWhite = 0, orange = 0, teal = 0, total = 0;
  final yStart = (h * y0).round(), yEnd = (h * y1).round();
  for (var y = yStart; y < yEnd; y += 2) {
    for (var x = 0; x < w; x += 2) {
      final i = (y * w + x) * 4;
      final r = rgba[i], g = rgba[i + 1], b = rgba[i + 2];
      total++;
      if (r < 245 || g < 245 || b < 245) nonWhite++;
      if (r > 200 && g > 90 && g < 180 && b < 110) orange++;
      if (r > 20 && r < 110 && g > 120 && g < 200 && b > 150) teal++;
    }
  }
  return (nonWhite: nonWhite, orange: orange, teal: teal);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('template bg carries the footer bars (not blank below contact)', () async {
    // 1653x2339: footer rows at ~69-75% height.
    final rgba = await _rgba('assets/pf_template_bg.jpg');
    final s = _sample(rgba, 1653, 2339, 0.69, 0.75);
    expect(s.nonWhite, greaterThan(20000),
        reason: 'footer band of the template bg must not be blank');
    expect(s.orange, greaterThan(5000),
        reason: 'footer must have the template orange bars');
    expect(s.teal, greaterThan(5000),
        reason: 'footer must have the template teal bars');
  });

  test('footer slice is the real template footer (not blank)', () async {
    final rgba = await _rgba('assets/pf_footer.jpg');
    final s = _sample(rgba, 1653, 144, 0.0, 1.0);
    expect(s.nonWhite, greaterThan(20000),
        reason: 'pf_footer.jpg must not be blank white');
    expect(s.orange, greaterThan(3000));
    expect(s.teal, greaterThan(3000));
  });
}
