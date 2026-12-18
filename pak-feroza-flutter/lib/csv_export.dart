// CSV data export (backup) + product CSV import.
// Pure functions — no Flutter, no I/O — so they are unit-testable.
// Export: one file, four sections (PRODUCTS / SALES / CUSTOMERS /
// EXPENSES), each with its own header row. Import: a PRODUCTS table
// with header row (name, detail, category, unit, perCarton, price,
// cost, wsPrice, barcode, packaging); returns the parsed products
// plus per-row errors instead of failing the whole file.
import '../helpers.dart';
import '../models.dart';

String csvEscape(String v) {
  if (v.contains(',') || v.contains('"') || v.contains('\n')) {
    return '"${v.replaceAll('"', '""')}"';
  }
  return v;
}

String _num(double v) => v == v.truncateToDouble() ? '${v.toInt()}' : '$v';

/// Full backup CSV: products, sales, customers, expenses.
String buildFullCsv(AppDb db) {
  final b = StringBuffer();
  b.writeln('PRODUCTS');
  b.writeln('Name,Detail,Category,Unit,PerCarton,Price,Cost,WholesalePrice,Barcode,Packaging,Stock');
  for (final p in db.products) {
    b.writeln([
      csvEscape(p.name),
      csvEscape(p.detail),
      csvEscape(p.category),
      csvEscape(p.unit),
      '${p.perCarton}',
      _num(p.price),
      _num(p.cost),
      _num(p.wsPrice),
      csvEscape(p.barcode),
      csvEscape(p.packagingLabel),
      '${p.totalPieces}',
    ].join(','));
  }
  b.writeln();
  b.writeln('SALES');
  b.writeln('Number,Type,Date,Customer,Phone,Total,Paid,Due,Items');
  for (final s in db.sales) {
    final items = s.items.map((it) => '${it.name} x${it.qtyPieces}').join('; ');
    b.writeln([
      csvEscape(s.number),
      s.type,
      s.date,
      csvEscape(s.customerName),
      csvEscape(s.customerPhone),
      _num(s.total),
      _num(s.paid),
      _num(s.total - s.paid),
      csvEscape(items),
    ].join(','));
  }
  b.writeln();
  b.writeln('CUSTOMERS');
  b.writeln('Name,Phone,Balance,CreditLimit,Bills');
  for (final c in db.customers) {
    final bills = db.sales.where((s) => s.customerId == c.id).length;
    b.writeln([
      csvEscape(c.name),
      csvEscape(c.phone),
      _num(c.balance),
      _num(c.creditLimit),
      '$bills',
    ].join(','));
  }
  b.writeln();
  b.writeln('EXPENSES');
  b.writeln('Date,Category,Amount,Note');
  for (final x in db.expenses) {
    b.writeln([
      x.date,
      csvEscape(x.category),
      _num(x.amount),
      csvEscape(x.note),
    ].join(','));
  }
  return b.toString();
}

/// Minimal CSV parser: handles quoted fields ("" escapes) and
/// CRLF/LF line endings. Returns rows of raw cell strings.
List<List<String>> parseCsv(String text) {
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var inQuotes = false;
  for (var i = 0; i < text.length; i++) {
    final ch = text[i];
    if (inQuotes) {
      if (ch == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        cell.write(ch);
      }
    } else if (ch == '"') {
      inQuotes = true;
    } else if (ch == ',') {
      row.add(cell.toString());
      cell.clear();
    } else if (ch == '\n' || ch == '\r') {
      if (ch == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
      row.add(cell.toString());
      cell.clear();
      if (row.any((c) => c.trim().isNotEmpty)) rows.add(row);
      row = <String>[];
    } else {
      cell.write(ch);
    }
  }
  if (cell.isNotEmpty || row.isNotEmpty) {
    row.add(cell.toString());
    if (row.any((c) => c.trim().isNotEmpty)) rows.add(row);
  }
  return rows;
}

class CsvImportResult {
  final List<Product> products;
  final List<String> errors;
  CsvImportResult(this.products, this.errors);
}

/// Parse a products CSV into Product objects (no ids clash: fresh ids).
/// Header row is matched by name, case-insensitive; unknown columns
/// are ignored. Rows without a name are skipped with an error line.
CsvImportResult parseProductsCsv(String text) {
  final rows = parseCsv(text);
  final products = <Product>[];
  final errors = <String>[];
  if (rows.isEmpty) return CsvImportResult(products, ['File khaali hai']);
  final header = rows.first.map((h) => h.trim().toLowerCase()).toList();
  int col(String name) => header.indexOf(name);
  final nameCol = col('name');
  if (nameCol < 0) {
    return CsvImportResult(products, ['Header mein "name" column nahi mila']);
  }
  String cell(List<String> r, int c) => c >= 0 && c < r.length ? r[c].trim() : '';
  for (var i = 1; i < rows.length; i++) {
    final r = rows[i];
    final name = cell(r, nameCol);
    if (name.isEmpty) {
      errors.add('Line ${i + 1}: naam khaali hai — skip');
      continue;
    }
    products.add(Product(
      id: newId(),
      name: name,
      detail: cell(r, col('detail')),
      category: cell(r, col('category')),
      unit: cell(r, col('unit')).isEmpty ? 'pc' : cell(r, col('unit')),
      perCarton: int.tryParse(cell(r, col('percarton'))) ?? 1,
      price: double.tryParse(cell(r, col('price'))) ?? 0,
      cost: double.tryParse(cell(r, col('cost'))) ?? 0,
      wsPrice: double.tryParse(cell(r, col('wsprice'))) ?? 0,
      barcode: cell(r, col('barcode')),
      packaging: cell(r, col('packaging')),
    ));
  }
  return CsvImportResult(products, errors);
}
