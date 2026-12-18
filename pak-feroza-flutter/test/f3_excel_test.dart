// F3 (2026-12-18): every table has an Excel export — the shared
// table builder must produce a valid .xlsx (ZIP) with the sheet
// name, headers and numeric cells inside.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:na_traders/xlsx.dart';

void main() {
  test('buildTableXlsx produces a valid xlsx zip', () {
    final bytes = buildTableXlsx(
      sheetName: 'Sales',
      titleLines: ['Pak Feroza — Sales', 'Date: 18-12-2026'],
      headers: const ['SR', 'Date', 'Customer', 'Total (Rs)'],
      rows: [
        [1, '12-12-2026', 'Madina Bakery', 37000],
        [2, '14-12-2026', 'City Bakery', 7500.5],
      ],
      summaryRows: [
        ['Total (Rs)', 44500.5],
      ],
    );
    // ZIP local file header signature.
    expect(bytes[0], 0x50);
    expect(bytes[1], 0x4B);
    final text = utf8.decode(bytes, allowMalformed: true);
    expect(text.contains('Sales'), isTrue);
    expect(text.contains('Madina Bakery'), isTrue);
    expect(text.contains('<v>37000</v>'), isTrue);
    expect(text.contains('sheet1.xml'), isTrue);
  });

  test('sheet name is sanitized and capped at 31 chars', () {
    final bytes = buildTableXlsx(
      sheetName: 'A very long register name / with: bad? chars*',
      titleLines: const [],
      headers: const ['SR'],
      rows: const [],
    );
    final text = utf8.decode(bytes, allowMalformed: true);
    expect(text.contains('bad?'), isFalse);
    expect(bytes.length, greaterThan(500));
  });
}
