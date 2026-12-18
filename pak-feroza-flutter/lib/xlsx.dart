// Minimal .xlsx writer (no new dependency): an .xlsx file is a ZIP of
// small XML parts. Entries are stored uncompressed so the sheet XML
// stays plain text inside the file. Only the parts Excel needs are
// written: content types, rels, workbook, styles, one worksheet.
// Numbers are numeric cells, text uses inline strings.
import 'dart:convert';
import 'dart:typed_data';

import '../helpers.dart';
import '../models.dart';

// ---------- CRC32 ----------
final List<int> _crcTable = List<int>.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});

int _crc32(List<int> bytes) {
  var crc = 0xFFFFFFFF;
  for (final b in bytes) {
    crc = _crcTable[(crc ^ b) & 0xFF] ^ (crc >> 8);
  }
  return crc ^ 0xFFFFFFFF;
}

// ---------- ZIP (stored entries) ----------
Uint8List buildZip(Map<String, List<int>> files) {
  final out = BytesBuilder();
  final central = BytesBuilder();
  var offset = 0;
  for (final entry in files.entries) {
    final nameBytes = utf8.encode(entry.key);
    final data = entry.value;
    final crc = _crc32(data);
    void u16(int v) => out.add([v & 0xFF, (v >> 8) & 0xFF]);
    void u32(int v) => out.add([
          v & 0xFF,
          (v >> 8) & 0xFF,
          (v >> 16) & 0xFF,
          (v >> 24) & 0xFF,
        ]);
    out.add([0x50, 0x4B, 0x03, 0x04]); // local file header
    u16(20);
    u16(0); // flags
    u16(0); // method = stored
    u16(0);
    u16(0);
    u32(crc);
    u32(data.length);
    u32(data.length);
    u16(nameBytes.length);
    u16(0);
    out.add(nameBytes);
    out.add(data);
    // Central directory record for this file.
    void c16(int v) => central.add([v & 0xFF, (v >> 8) & 0xFF]);
    void c32(int v) => central.add([
          v & 0xFF,
          (v >> 8) & 0xFF,
          (v >> 16) & 0xFF,
          (v >> 24) & 0xFF,
        ]);
    central.add([0x50, 0x4B, 0x01, 0x02]);
    c16(20);
    c16(20);
    c16(0);
    c16(0);
    c16(0);
    c16(0);
    c32(crc);
    c32(data.length);
    c32(data.length);
    c16(nameBytes.length);
    c16(0);
    c16(0);
    c16(0);
    c16(0);
    c32(0);
    c32(offset);
    central.add(nameBytes);
    offset += 30 + nameBytes.length + data.length;
  }
  final centralBytes = central.toBytes();
  final centralOffset = offset;
  out.add(centralBytes);
  void e16(int v) => out.add([v & 0xFF, (v >> 8) & 0xFF]);
  void e32(int v) => out.add([
        v & 0xFF,
        (v >> 8) & 0xFF,
        (v >> 16) & 0xFF,
        (v >> 24) & 0xFF,
      ]);
  out.add([0x50, 0x4B, 0x05, 0x06]); // end of central directory
  e16(0);
  e16(0);
  e16(files.length);
  e16(files.length);
  e32(centralBytes.length);
  e32(centralOffset);
  e16(0);
  return out.toBytes();
}

String _esc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

String _colLetter(int i) {
  var s = '';
  var n = i;
  do {
    s = String.fromCharCode(65 + (n % 26)) + s;
    n = n ~/ 26 - 1;
  } while (n >= 0);
  return s;
}

/// One worksheet cell: [value] is String (inline text), num (numeric)
/// or null (blank). [style] is the xf index in styles.xml.
String _cell(int col, int row, Object? value, {int style = 0}) {
  final ref = '${_colLetter(col)}$row';
  if (value == null) return '<c r="$ref" s="$style"/>';
  if (value is num) {
    final v = value == value.truncateToDouble() ? '${value.toInt()}' : '$value';
    return '<c r="$ref" s="$style"><v>$v</v></c>';
  }
  return '<c r="$ref" s="$style" t="inlineStr"><is><t>${_esc(value.toString())}</t></is></c>';
}

const _stylesXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
  <fonts count="3">
    <font><sz val="11"/><name val="Calibri"/></font>
    <font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="Calibri"/></font>
    <font><b/><sz val="11"/><name val="Calibri"/></font>
  </fonts>
  <fills count="3">
    <fill><patternFill patternType="none"/></fill>
    <fill><patternFill patternType="gray125"/></fill>
    <fill><patternFill patternType="solid"><fgColor rgb="FF0A2A5E"/><bgColor rgb="FF0A2A5E"/></patternFill></fill>
  </fills>
  <borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>
  <cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>
  <cellXfs count="4">
    <xf numFmtId="0" fontId="0" fillId="0" borderId="0" applyAlignment="1"><alignment horizontal="center" vertical="center"/></xf>
    <xf numFmtId="0" fontId="1" fillId="2" borderId="0" applyFont="1" applyFill="1" applyAlignment="1"><alignment horizontal="center" vertical="center"/></xf>
    <xf numFmtId="3" fontId="0" fillId="0" borderId="0" applyNumberFormat="1" applyAlignment="1"><alignment horizontal="center" vertical="center"/></xf>
    <xf numFmtId="3" fontId="2" fillId="0" borderId="0" applyFont="1" applyNumberFormat="1" applyAlignment="1"><alignment horizontal="center" vertical="center"/></xf>
  </cellXfs>
</styleSheet>''';

/// Generic table sheet (Shazil F3, 2026-12-18 — Excel option on
/// every table): title lines, one navy header row, center-aligned
/// cells (build #11 point 6), numbers as numeric cells, optional
/// summary rows at the end. Reuses the ledger/stock sheet styles.
Uint8List buildTableXlsx({
  required String sheetName,
  required List<String> titleLines,
  required List<String> headers,
  required List<List<Object?>> rows,
  List<List<Object?>> summaryRows = const [],
  List<double>? colWidths,
}) {
  final all = <List<Object?>>[
    for (final t in titleLines) [t],
    [],
    headers,
    ...rows,
    if (summaryRows.isNotEmpty) ...[[], ...summaryRows],
  ];
  final headerRow = titleLines.length + 2;
  final widths = colWidths ??
      [for (final h in headers) (h.length * 1.15 + 6).clamp(11.0, 34.0)];
  final sheet = StringBuffer();
  sheet.writeln('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>');
  sheet.writeln('<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">');
  sheet.writeln(
      '<cols>${[for (var i = 0; i < widths.length; i++) '<col min="${i + 1}" max="${i + 1}" width="${widths[i]}"/>'].join()}</cols>');
  sheet.writeln('<sheetData>');
  for (var r = 0; r < all.length; r++) {
    final row = all[r];
    final rowNum = r + 1;
    final cells = <String>[];
    for (var col = 0; col < row.length; col++) {
      final v = row[col];
      var style = 0;
      if (rowNum == headerRow) {
        style = 1;
      } else if (v is num) {
        style = row.length == 2 ? 3 : 2;
      }
      cells.add(_cell(col, rowNum, v, style: style));
    }
    sheet.writeln('<row r="$rowNum">${cells.join()}</row>');
  }
  sheet.writeln('</sheetData>');
  sheet.writeln('</worksheet>');

  var name = sheetName.replaceAll(RegExp(r'[\[\]:*?/\\]'), ' ').trim();
  if (name.length > 31) name = name.substring(0, 31);
  if (name.isEmpty) name = 'Sheet1';
  const contentTypes = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/></Types>''';
  const rels = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>''';
  final workbook = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="${_esc(name)}" sheetId="1" r:id="rId1"/></sheets></workbook>''';
  const workbookRels = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/><Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>''';

  return buildZip({
    '[Content_Types].xml': utf8.encode(contentTypes),
    '_rels/.rels': utf8.encode(rels),
    'xl/workbook.xml': utf8.encode(workbook),
    'xl/_rels/workbook.xml.rels': utf8.encode(workbookRels),
    'xl/worksheets/sheet1.xml': utf8.encode(sheet.toString()),
    'xl/styles.xml': utf8.encode(_stylesXml),
  });
}

/// Customer ledger as a proper .xlsx sheet (build #11 columns):
/// Date | Description | Quantity | Price per KG | Amount | Balance —
/// plus a summary block with totals and bill count. No Opening
/// Balance row. All cells center-aligned (change #6).
Uint8List buildLedgerXlsx(Customer c, List<Sale> sales, CompanyProfile profile) {
  final sorted = c.entries.toList()..sort((a, b) => a.date.compareTo(b.date));
  final bills = sales.where((s) => s.customerId == c.id && s.type != 'quotation').toList();
  var run = 0.0;
  var billTotal = 0.0, billPaid = 0.0, discountTotal = 0.0, extraTotal = 0.0;

  final rows = <List<Object?>>[];
  rows.add(['${profile.shortName} — Ledger']);
  rows.add(['Customer: ${c.name}${c.phone.isNotEmpty ? ' (${c.phone})' : ''}']);
  rows.add(['Date: ${fmtDate(DateTime.now().toIso8601String().substring(0, 10))}']);
  rows.add([]);
  rows.add(['Date', 'Description', 'Quantity', 'Price per KG', 'Amount', 'Balance']);
  for (final e in sorted) {
    run += e.addsToBalance ? e.amount : -e.amount;
    final sale = e.saleId.isNotEmpty
        ? sales.where((x) => x.id == e.saleId).firstOrNull
        : null;
    String desc;
    String qty = e.quantityLabel;
    Object? priceKg = e.pricePerKg > 0 ? e.pricePerKg : null;
    if (sale != null) {
      desc = e.productName.isNotEmpty ? e.productName : sale.items.map((i) => i.name).join(', ');
      if (qty.isEmpty) qty = sale.items.map((i) => i.qtyLabel.isNotEmpty ? i.qtyLabel : '${i.qtyPieces}').join(', ');
      if (priceKg == null && sale.items.length == 1) priceKg = sale.items.first.price;
      billTotal += sale.total;
      billPaid += sale.paid;
    } else if (e.type == 'payment') {
      desc = 'Payment${e.method.isNotEmpty ? ' (${e.method})' : ''}';
    } else if (e.type == 'discount') {
      desc = 'Discount';
      discountTotal += e.amount;
    } else if (e.type == 'extra') {
      desc = 'Extra';
      extraTotal += e.amount;
    } else {
      desc = e.productName.isNotEmpty ? e.productName : (e.note.isNotEmpty ? e.note : 'Udhaar');
    }
    rows.add([
      fmtDate(e.date),
      desc,
      qty.isEmpty ? '—' : qty,
      priceKg,
      e.addsToBalance ? e.amount : -e.amount,
      run,
    ]);
  }
  rows.add([]);
  rows.add(['Summary']);
  rows.add(['Bills', bills.length]);
  rows.add(['Total Billed (Rs)', billTotal]);
  rows.add(['Total Paid (Rs)', billPaid]);
  if (discountTotal > 0) rows.add(['Discounts (Rs)', -discountTotal]);
  if (extraTotal > 0) rows.add(['Extra Charges (Rs)', extraTotal]);
  rows.add(['Balance Due (Rs)', c.balance]);

  final sheet = StringBuffer();
  sheet.writeln('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>');
  sheet.writeln('<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">');
  sheet.writeln(
      '<cols><col min="1" max="1" width="13"/><col min="2" max="2" width="30"/><col min="3" max="3" width="16"/><col min="4" max="4" width="14"/><col min="5" max="5" width="14"/><col min="6" max="6" width="16"/></cols>');
  sheet.writeln('<sheetData>');
  for (var r = 0; r < rows.length; r++) {
    final row = rows[r];
    final rowNum = r + 1;
    final isHeader = rowNum == 5;
    final cells = <String>[];
    for (var col = 0; col < row.length; col++) {
      final v = row[col];
      var style = 0;
      if (isHeader) {
        style = 1;
      } else if (v is num) {
        style = row.length == 2 ? 3 : 2;
      }
      cells.add(_cell(col, rowNum, v, style: style));
    }
    sheet.writeln('<row r="$rowNum">${cells.join()}</row>');
  }
  sheet.writeln('</sheetData>');
  sheet.writeln('</worksheet>');

  const contentTypes = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/></Types>''';
  const rels = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>''';
  const workbook = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="Ledger" sheetId="1" r:id="rId1"/></sheets></workbook>''';
  const workbookRels = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/><Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>''';

  return buildZip({
    '[Content_Types].xml': utf8.encode(contentTypes),
    '_rels/.rels': utf8.encode(rels),
    'xl/workbook.xml': utf8.encode(workbook),
    'xl/_rels/workbook.xml.rels': utf8.encode(workbookRels),
    'xl/worksheets/sheet1.xml': utf8.encode(sheet.toString()),
    'xl/styles.xml': utf8.encode(_stylesXml),
  });
}

/// Stock history of one product as a .xlsx sheet (build #11):
/// SR | Date | Detail | Aaya (In) | Gaya (Out) | Amount (Rs) | Balance.
Uint8List buildStockHistoryXlsx(Product p, List<StockMove> moves, CompanyProfile profile) {
  final sorted = moves.toList()..sort((a, b) => a.date.compareTo(b.date));
  final rows = <List<Object?>>[];
  rows.add(['${profile.shortName} — Stock History']);
  rows.add(['Product: ${p.name} (${p.packagingLabel})']);
  rows.add(['Current stock: ${p.stockLabel}']);
  rows.add([]);
  rows.add(['SR', 'Date', 'Detail', 'Aaya (In)', 'Gaya (Out)', 'Amount (Rs)', 'Balance']);
  var bal = 0;
  for (var i = 0; i < sorted.length; i++) {
    final m = sorted[i];
    bal += m.type == 'in' ? m.qtyPieces : -m.qtyPieces;
    rows.add([
      i + 1,
      fmtDate(m.date),
      m.note.isNotEmpty ? m.note : (m.type == 'in' ? 'Stock Add' : 'Sale'),
      m.type == 'in' ? m.qtyPieces : null,
      m.type == 'out' ? m.qtyPieces : null,
      m.type == 'out' && m.amount > 0 ? m.amount : null,
      bal,
    ]);
  }

  final sheet = StringBuffer();
  sheet.writeln('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>');
  sheet.writeln('<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">');
  sheet.writeln(
      '<cols><col min="1" max="1" width="6"/><col min="2" max="2" width="13"/><col min="3" max="3" width="26"/><col min="4" max="4" width="12"/><col min="5" max="5" width="12"/><col min="6" max="6" width="14"/><col min="7" max="7" width="12"/></cols>');
  sheet.writeln('<sheetData>');
  for (var r = 0; r < rows.length; r++) {
    final row = rows[r];
    final rowNum = r + 1;
    final isHeader = rowNum == 5;
    final cells = <String>[];
    for (var col = 0; col < row.length; col++) {
      final v = row[col];
      var style = 0;
      if (isHeader) {
        style = 1;
      } else if (v is num) {
        style = 2;
      }
      cells.add(_cell(col, rowNum, v, style: style));
    }
    sheet.writeln('<row r="$rowNum">${cells.join()}</row>');
  }
  sheet.writeln('</sheetData>');
  sheet.writeln('</worksheet>');

  const contentTypes = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/></Types>''';
  const rels = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>''';
  const workbook = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="Stock History" sheetId="1" r:id="rId1"/></sheets></workbook>''';
  const workbookRels = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/><Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>''';

  return buildZip({
    '[Content_Types].xml': utf8.encode(contentTypes),
    '_rels/.rels': utf8.encode(rels),
    'xl/workbook.xml': utf8.encode(workbook),
    'xl/_rels/workbook.xml.rels': utf8.encode(workbookRels),
    'xl/worksheets/sheet1.xml': utf8.encode(sheet.toString()),
    'xl/styles.xml': utf8.encode(_stylesXml),
  });
}
