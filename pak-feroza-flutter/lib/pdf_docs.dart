// PDF documents: bill / invoice / quotation, monthly report, rate list,
// ledger, stock history, barcode label — plus share/print helpers.
//
// Build #11 document rules:
//  - Invoice = photo template EXACT (278705_0_xujg.jpg) minus GST /
//    Other Charges — only Sub Total (plus a Discount row when a
//    discount was given). Teal + orange, 10-row table, Terms &
//    Conditions 4 points exact, Delivered By / Received By,
//    "Thanks for Your Business !".
//  - Quotation = file template EXACT (5_kg_distributor_lis_2025_-.docx):
//    ribbon, company name, QUOTATION, (customer name) in braces,
//    S # | Products Name | Rate/KG | Weight Bucket | Amount/Cotton,
//    Term and Condition table exact, Contact us footer.
//  - Bill keeps the Pak Feroza letterhead (template page background).
//  - Change #6: EVERY table cell in every generated document is
//    center-aligned, with proper headings and dates in place.
// PDFs stay fully English.
import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import '../helpers.dart';
import '../models.dart';

const _brandDark = PdfColor.fromInt(0xFF082E71);
const _teal = PdfColor.fromInt(0xFF29ABE2);
const _tealDark = PdfColor.fromInt(0xFF2E8CA0);
/// Invoice photo template teal (sampled from 278705_0_xujg.jpg).
const _invTeal = PdfColor.fromInt(0xFF2E8B8B);
const _orange = PdfColor.fromInt(0xFFE67926);
const _zebra = PdfColor.fromInt(0xFFEEF6EA);
const _invZebra = PdfColor.fromInt(0xFFE9ECEC);
const _greyBand = PdfColor.fromInt(0xFFEDEDED);
const _ink = PdfColor.fromInt(0xFF1F1A1A);
const _ink2 = PdfColor.fromInt(0xFF6B6560);
const _line = PdfColor.fromInt(0xFFD5E2EC);

/// Template page geometry (A4, pt), measured from
/// Pak_Feroza_Updated_Quotation.pdf: flow content lives in the white
/// middle so it never covers the template's header, contact block or
/// footer (bill / rate list / ledger / stock history pages).
const _tplMargin = pw.EdgeInsets.fromLTRB(31, 150, 31, 398);

pw.MemoryImage? _bgImage;

Future<pw.MemoryImage> _templateBg() async {
  _bgImage ??= pw.MemoryImage(
      (await rootBundle.load('assets/pf_template_bg.jpg')).buffer.asUint8List());
  return _bgImage!;
}

pw.MemoryImage? _ftrImage;

/// The ledger footer bars graphic (phones, website, tagline, cities)
/// — shared by the ledger page background and, since Shazil's F2
/// feedback (2026-12-18), the quotation footer too.
Future<pw.MemoryImage> _templateFooter() async {
  _ftrImage ??= pw.MemoryImage(
      (await rootBundle.load('assets/pf_footer.jpg')).buffer.asUint8List());
  return _ftrImage!;
}

pw.MemoryImage? _hdrImage;

/// The templates' own header graphic (logo + company title + ribbon),
/// exactly as given — used on the quotation and invoice so the
/// header zone stays template-exact instead of a redraw.
Future<pw.MemoryImage> _templateHeader() async {
  _hdrImage ??= pw.MemoryImage(
      (await rootBundle.load('assets/pf_header.jpg')).buffer.asUint8List());
  return _hdrImage!;
}

pw.PageTheme _pfTheme(pw.MemoryImage bg) => pw.PageTheme(
      pageFormat: PdfPageFormat.a4,
      margin: _tplMargin,
      buildBackground: (ctx) => pw.FullPage(
        ignoreMargins: true,
        child: pw.Image(bg, fit: pw.BoxFit.fill),
      ),
    );

Future<pw.Font> _oswald() async {
  final data = await rootBundle.load('assets/fonts/Oswald-Variable.ttf');
  return pw.Font.ttf(data);
}

/// Plain number with thousands separators (template style: 11,000).
/// Saada text: PDF font mein na chalne wale nishan (× — · waghera)
/// saada lafzon mein badal do taake koi box/cross nishan na aaye.
String _plain(String s) {
  var out = s
      .replaceAll('×', 'x')
      .replaceAll('—', '-')
      .replaceAll('–', '-')
      .replaceAll('·', ' ');
  out = out.replaceAll(RegExp(r'[^\x00-\xFF]'), '');
  return out.replaceAll(RegExp(r'  +'), ' ').trim();
}

String _num(double v) {
  final neg = v < 0;
  final whole = v.abs().round().toString();
  final buf = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) buf.write(',');
    buf.write(whole[i]);
  }
  return '${neg ? '-' : ''}$buf';
}

/// Company name without the '(Private) Limited.' suffix.
String _titleLine1(String name) {
  final idx = name.indexOf('(Private) Limited.');
  if (idx < 0) return name;
  return name.substring(0, idx).trim();
}

/// Template header: logo + teal/orange company title + ribbon.
/// [logo] is the full logo PNG bytes (assets/logo.png).
pw.Widget _pfHeader(CompanyProfile profile, Uint8List? logo) {
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          if (logo != null) pw.Image(pw.MemoryImage(logo), height: 62),
          if (logo != null) pw.SizedBox(width: 10),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(_titleLine1(profile.name),
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 15, color: _tealDark)),
                if (profile.name.contains('(Private) Limited.'))
                  pw.Text('(Private) Limited.',
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 15, color: _orange)),
              ],
            ),
          ),
        ],
      ),
      pw.SizedBox(height: 8),
      pw.Row(
        children: [
          pw.Expanded(
            child: pw.Container(
              padding: const pw.EdgeInsets.symmetric(vertical: 5),
              color: _tealDark,
              alignment: pw.Alignment.center,
              child: pw.Text('A Product of',
                  style: pw.TextStyle(
                      fontSize: 11,
                      color: PdfColors.white,
                      fontStyle: pw.FontStyle.italic,
                      fontWeight: pw.FontWeight.bold)),
            ),
          ),
          pw.Expanded(
            child: pw.Container(
              padding: const pw.EdgeInsets.symmetric(vertical: 5),
              color: _orange,
              alignment: pw.Alignment.center,
              child: pw.Text('Gilgit Baltistan',
                  style: pw.TextStyle(
                      fontSize: 11,
                      color: PdfColors.white,
                      fontStyle: pw.FontStyle.italic,
                      fontWeight: pw.FontWeight.bold)),
            ),
          ),
        ],
      ),
    ],
  );
}

/// Template footer bar: orange/teal strips with phones, website,
/// tagline and cities.
pw.Widget _pfFooter(CompanyProfile profile) {
  final white = pw.TextStyle(fontSize: 9.5, color: PdfColors.white, fontWeight: pw.FontWeight.bold);
  return pw.Column(
    children: [
      pw.Row(
        children: [
          pw.Expanded(
            child: pw.Container(
              padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 8),
              color: _orange,
              child: pw.Text(
                  '+92 ${profile.phone1.replaceAll('-', '')}  ·  +92 ${profile.phone2.replaceAll('-', '')}',
                  style: white),
            ),
          ),
          pw.Expanded(
            child: pw.Container(
              padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 8),
              color: _tealDark,
              alignment: pw.Alignment.center,
              child: pw.Text(profile.website, style: white),
            ),
          ),
        ],
      ),
      pw.Row(
        children: [
          pw.Expanded(
            child: pw.Container(
              padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 8),
              color: _tealDark,
              child: pw.Text(profile.footerTagline, style: white),
            ),
          ),
          pw.Expanded(
            child: pw.Container(
              padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 8),
              color: _orange,
              alignment: pw.Alignment.center,
              child: pw.Text(profile.cities, style: white),
            ),
          ),
        ],
      ),
    ],
  );
}

/// Big orange document heading, e.g. BILL / RATE LIST — Oswald,
/// the old (pre-build-#11) document title design.
pw.Widget _docTitle(pw.Font font, String title, String sub) {
  return pw.Center(
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Text(title,
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(font: font, fontSize: 26, color: _orange)),
        pw.SizedBox(height: 2),
        pw.Text(sub,
            textAlign: pw.TextAlign.center,
            style: const pw.TextStyle(fontSize: 11, color: _ink2)),
        pw.SizedBox(height: 6),
      ],
    ),
  );
}

/// Teal table header row (white bold text).
pw.TableRow _thRow(List<pw.Widget> cells, {PdfColor color = _teal}) {
  return pw.TableRow(
    decoration: pw.BoxDecoration(color: color),
    children: cells,
  );
}

/// Zebra body row: pale green on odd rows, white on even.
pw.BoxDecoration _zebraDec(int i) =>
    pw.BoxDecoration(color: i.isOdd ? _zebra : PdfColors.white);

// ---------- Bill / Invoice / Quotation ----------

Future<Uint8List> buildBillPdf(Sale sale, Uint8List? logo,
    {CompanyProfile? profile, List<Product> products = const []}) async {
  final prof = profile ?? CompanyProfile.defaults();
  if (sale.type == 'quotation') {
    return buildQuotationPdf(sale, logo, profile: prof, products: products);
  }
  if (sale.type == 'invoice') return _buildInvoicePdf(sale, logo, prof, products);
  return _buildBillDocPdf(sale, logo, prof);
}

Product? _findProduct(List<Product> products, String id) {
  for (final p in products) {
    if (p.id == id) return p;
  }
  return null;
}

/// Bill document — Pak Feroza letterhead (template page background),
/// table cells center-aligned (change #6).
Future<Uint8List> _buildBillDocPdf(Sale sale, Uint8List? logo, CompanyProfile prof) async {
  final font = await _oswald();
  final doc = pw.Document();
  final bg = await _templateBg();
  doc.addPage(
    pw.MultiPage(
      pageTheme: _pfTheme(bg),
      build: (ctx) => [
            _docTitle(font, 'BILL', 'Bill No: ${sale.number}'),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('Date: ${fmtDate(sale.date)}', style: const pw.TextStyle(fontSize: 12)),
                pw.Text(
                    'Customer: ${sale.customerName.isNotEmpty ? sale.customerName : 'Cash customer'}${sale.customerPhone.isNotEmpty ? ' (${sale.customerPhone})' : ''}',
                    style: const pw.TextStyle(fontSize: 12)),
              ],
            ),
            pw.SizedBox(height: 4),
            pw.Text(
                'Delivery: ${sale.delivery == 'delivered' ? 'Delivered' : 'Pending'}',
                style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                    color: sale.delivery == 'delivered'
                        ? PdfColor.fromInt(0xFF1E8E3E)
                        : _orange)),
            pw.SizedBox(height: 10),
            pw.Table(
              border: pw.TableBorder.all(color: _line),
              columnWidths: {
                0: const pw.FlexColumnWidth(0.5),
                1: const pw.FlexColumnWidth(3),
                2: const pw.FlexColumnWidth(1.2),
                3: const pw.FlexColumnWidth(1.2),
                4: const pw.FlexColumnWidth(1.3),
              },
              children: [
                _thRow([
                  _Cell('SR', bold: true, header: true),
                  _Cell('Product', bold: true, header: true),
                  _Cell('Quantity', bold: true, header: true),
                  _Cell('Price', bold: true, header: true),
                  _Cell('Amount', bold: true, header: true),
                ]),
                for (var i = 0; i < sale.items.length; i++)
                  pw.TableRow(
                    decoration: _zebraDec(i),
                    children: [
                      _Cell('${i + 1}'),
                      _Cell(_plain(sale.items[i].name)),
                      _Cell(_plain(sale.items[i].qtyLabel.isNotEmpty
                          ? sale.items[i].qtyLabel
                          : '${sale.items[i].qtyPieces}')),
                      _Cell(rs(sale.items[i].price)),
                      _Cell(rs(sale.items[i].qtyPieces * sale.items[i].price)),
                    ],
                  ),
              ],
            ),
            pw.SizedBox(height: 10),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.end,
              children: [pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('Subtotal: ${rs(sale.total + sale.discount)}',
                      style: const pw.TextStyle(fontSize: 12)),
                  if (sale.discount > 0)
                    pw.Text('Discount: − ${rs(sale.discount)}', style: const pw.TextStyle(fontSize: 12)),
                  pw.SizedBox(height: 4),
                  pw.Text('TOTAL: ${rs(sale.total)}',
                      style: pw.TextStyle(font: font, fontSize: 18, color: _brandDark)),
                  pw.SizedBox(height: 4),
                  pw.Text('Paid: ${rs(sale.paid)}', style: const pw.TextStyle(fontSize: 12)),
                  pw.Text('Balance Due: ${rs(sale.total - sale.paid)}',
                      style: pw.TextStyle(
                          fontSize: 12,
                          color: sale.total - sale.paid > 0 ? _orange : PdfColor.fromInt(0xFF1E8E3E))),
                ],
              )],
            ),
      ],
    ),
  );
  return doc.save();
}

/// Invoice document — photo template EXACT (278705_0_xujg.jpg) minus
/// GST / Other Charges: only Sub Total (a Discount row appears above
/// it when a discount was given, Sub Total = net payable).
Future<Uint8List> _buildInvoicePdf(Sale sale, Uint8List? logo, CompanyProfile prof,
    List<Product> products) async {
  final doc = pw.Document();
  final hdr = await _templateHeader();
  // F1+F4: Description sirf naam; Quantity base unit mein converted
  // (kg / bottles), ek product ki lines merge jab per-unit price
  // barabar ho. Amount source totals se exact.
  final lines = invoiceDocLines(sale.items, (id) => _findProduct(products, id));
  final rowCount = lines.length > 10 ? lines.length : 10;
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(30, 18, 30, 18),
      build: (ctx) => [
        // Header: the template's own header graphic (logo + company
        // title + "A Product of Gilgit Baltistan" ribbon), exactly
        // as given — header zone stays template-exact.
        pw.Image(hdr, width: 500, height: 104, fit: pw.BoxFit.contain),
        pw.SizedBox(height: 8),
        pw.Center(
          child: pw.Text('INVOICE',
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(font: pw.Font.timesBold(), fontSize: 26, color: _orange)),
        ),
        pw.SizedBox(height: 6),
        // Meta band: Company NTN # | P.O Number | Invoice Date | Invoice Number.
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.white, width: 1.2),
          columnWidths: {
            0: const pw.FlexColumnWidth(1),
            1: const pw.FlexColumnWidth(1),
            2: const pw.FlexColumnWidth(1),
            3: const pw.FlexColumnWidth(1),
          },
          children: [
            _thRow([
              _Cell('Company NTN #', bold: true, header: true),
              _Cell('P.O Number', bold: true, header: true),
              _Cell('Invoice Date', bold: true, header: true),
              _Cell('Invoice Number', bold: true, header: true),
            ], color: _invTeal),
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: _greyBand),
              children: [
                _Cell(prof.ntn, bold: true, size: 11),
                _Cell(sale.poNumber, bold: true, size: 11),
                _Cell(fmtDate(sale.date), bold: true, size: 11),
                _Cell(sale.number, bold: true, size: 11),
              ],
            ),
          ],
        ),
        pw.Container(height: 8, color: _orange),
        pw.SizedBox(height: 8),
        // Bill To block.
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Container(
              width: 110,
              height: 44,
              color: _invTeal,
              alignment: pw.Alignment.center,
              child: pw.Text('Bill To:',
                  style: pw.TextStyle(
                      font: pw.Font.timesBold(), fontSize: 17, color: PdfColors.white)),
            ),
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  pw.Container(
                    color: _greyBand,
                    padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    child: pw.Text(
                        'Customer Name:  ${sale.customerName.isNotEmpty ? sale.customerName : 'Cash customer'}',
                        style: pw.TextStyle(fontSize: 11.5, fontWeight: pw.FontWeight.bold)),
                  ),
                  pw.Container(
                    color: _greyBand,
                    padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    child: pw.Text(
                        'Address:  ${sale.customerAddress}',
                        style: const pw.TextStyle(fontSize: 11.5)),
                  ),
                ],
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 7),
        // Items table — 10 template rows (more when the invoice has
        // more items). Empty rows stay blank like the printed form.
        // Item Description = product name only (F1); Quantity =
        // converted base-unit total, Unit Price per base unit (F4).
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.white, width: 1.2),
          columnWidths: {
            0: const pw.FlexColumnWidth(0.55),
            1: const pw.FlexColumnWidth(2.8),
            2: const pw.FlexColumnWidth(1.1),
            3: const pw.FlexColumnWidth(1.1),
            4: const pw.FlexColumnWidth(1.25),
          },
          children: [
            _thRow([
              _Cell('S.No', bold: true, header: true),
              _Cell('Item Description', bold: true, header: true),
              _Cell('Quantity', bold: true, header: true),
              _Cell('Unit Price', bold: true, header: true),
              _Cell('Amount', bold: true, header: true),
            ], color: _invTeal),
            for (var i = 0; i < rowCount; i++)
              pw.TableRow(
                decoration:
                    pw.BoxDecoration(color: i.isOdd ? _invZebra : PdfColors.white),
                children: [
                  _Cell((i + 1).toString().padLeft(2, '0'), size: 10.5),
                  if (i < lines.length) ...[
                    _Cell(_plain(lines[i].name), size: 10.5),
                    _Cell(_plain(lines[i].qtyText), size: 10.5),
                    _Cell(_num(lines[i].unitPrice), size: 10.5),
                    _Cell(_num(lines[i].amount), size: 10.5, bold: true),
                  ] else ...[
                    _Cell('', size: 10.5),
                    _Cell('', size: 10.5),
                    _Cell('', size: 10.5),
                    _Cell('', size: 10.5),
                  ],
                ],
              ),
          ],
        ),
        pw.SizedBox(height: 8),
        // Terms & Conditions (left) + Sub Total box (right).
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              flex: 11,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  pw.Container(
                    color: _invTeal,
                    padding: const pw.EdgeInsets.symmetric(vertical: 5),
                    alignment: pw.Alignment.center,
                    child: pw.Text('Terms & Conditions',
                        style: pw.TextStyle(
                            fontSize: 11,
                            color: PdfColors.white,
                            fontWeight: pw.FontWeight.bold)),
                  ),
                  pw.SizedBox(height: 6),
                  pw.Text('1. Total payment due in 30 days.',
                      style: const pw.TextStyle(fontSize: 9.5)),
                  pw.Text('2. Please include the invoice number on your cheque.',
                      style: const pw.TextStyle(fontSize: 9.5)),
                  pw.Text(
                      '3. The undersigned here by acknowledge and delivery of the goods on the invoice and further acknowledges that said goods have been inspected and are without defect.',
                      style: const pw.TextStyle(fontSize: 9.5)),
                  pw.Text('4. Once delivers and approves the goods will not be return.',
                      style: const pw.TextStyle(fontSize: 9.5)),
                  pw.SizedBox(height: 10),
                  pw.Container(
                    color: _greyBand,
                    padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('If you have any queries about this invoice, please contact',
                            style: const pw.TextStyle(fontSize: 8.5, color: _ink2)),
                        pw.SizedBox(height: 2),
                        pw.Text(prof.email,
                            style: pw.TextStyle(
                                fontSize: 9.5,
                                color: _orange,
                                fontWeight: pw.FontWeight.bold)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(width: 12),
            pw.Expanded(
              flex: 9,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  pw.Container(
                    color: _greyBand,
                    padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('Sub Total:',
                            style: pw.TextStyle(
                                fontSize: 12,
                                color: _ink2,
                                fontWeight: pw.FontWeight.bold)),
                        pw.Text('PKR ${_num(sale.total)}',
                            style: pw.TextStyle(
                                fontSize: 13,
                                color: _orange,
                                fontWeight: pw.FontWeight.bold)),
                      ],
                    ),
                  ),
                  pw.SizedBox(height: 8),
                  pw.Container(
                    color: _greyBand,
                    padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: pw.Column(
                      children: [
                        pw.Text('Make All Cheques Payable to',
                            textAlign: pw.TextAlign.center,
                            style: const pw.TextStyle(fontSize: 9.5, color: _ink2)),
                        pw.Text('Pak Feroza Fruit Packing Baltistan (Pvt) Ltd.',
                            textAlign: pw.TextAlign.center,
                            maxLines: 1,
                            style: pw.TextStyle(
                                fontSize: 9,
                                color: _orange,
                                fontWeight: pw.FontWeight.bold)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 14),
        // Signature lines — right half, as on the photo template.
        pw.Row(
          children: [
            pw.Expanded(flex: 11, child: pw.SizedBox()),
            pw.Expanded(
              flex: 9,
              child: pw.Row(
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      children: [
                        pw.Container(height: 1, color: _ink2, margin: const pw.EdgeInsets.symmetric(horizontal: 8)),
                        pw.SizedBox(height: 4),
                        pw.Text('Delivered By',
                            textAlign: pw.TextAlign.center,
                            style: const pw.TextStyle(fontSize: 10, color: _ink2)),
                      ],
                    ),
                  ),
                  pw.SizedBox(width: 16),
                  pw.Expanded(
                    child: pw.Column(
                      children: [
                        pw.Container(height: 1, color: _ink2, margin: const pw.EdgeInsets.symmetric(horizontal: 8)),
                        pw.SizedBox(height: 4),
                        pw.Text('Received By',
                            textAlign: pw.TextAlign.center,
                            style: const pw.TextStyle(fontSize: 10, color: _ink2)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 10),
        // Thanks banner.
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(vertical: 10),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: _invTeal, width: 1.4),
            borderRadius: pw.BorderRadius.circular(8),
          ),
          alignment: pw.Alignment.center,
          child: pw.Text('Thanks for Your Business !',
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                  font: pw.Font.timesBold(), fontSize: 19, color: _orange)),
        ),
      ],
    ),
  );
  return doc.save();
}

/// Quotation document — file template EXACT
/// (5_kg_distributor_lis_2025_-.docx): the template's own header
/// graphic, orange QUOTATION + (customer) title, cyan table header
/// with black text, S # light-blue / Weight Bucket peach columns,
/// "Term and Condition" numbered list, Contact us block and the
/// ledger footer bars graphic (Shazil F2, 2026-12-18: quotation
/// footer = ledger footer, same contact numbers). Only the items
/// table content is filled from the sale; header/terms stay as the
/// template.
/// Rows: price = Rate/KG, qtyPieces = weight number, weightLabel =
/// Weight Bucket text, Amount = Rate x Weight.
Future<Uint8List> buildQuotationPdf(Sale sale, Uint8List? logo,
    {CompanyProfile? profile, List<Product> products = const []}) async {
  final prof = profile ?? CompanyProfile.defaults();
  final doc = pw.Document();
  final hdr = await _templateHeader();
  final ftr = await _templateFooter();
  final validity = sale.validity.trim().isNotEmpty
      ? sale.validity.trim()
      : 'Due to USD inflation, previous rates have been revised,';
  final bracesName =
      sale.customerName.trim().isNotEmpty ? sale.customerName.trim() : 'Food Service';
  const cyan = PdfColor.fromInt(0xFF00B0F0);
  const srFill = PdfColor.fromInt(0xFFD9E2F3);
  const weightFill = PdfColor.fromInt(0xFFFCE4D6);
  pw.Widget cell(String text,
      {bool bold = false, bool left = false, double size = 10.5}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: pw.Text(
        text,
        textAlign: left ? pw.TextAlign.left : pw.TextAlign.center,
        style: pw.TextStyle(
            fontSize: size,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal),
      ),
    );
  }

  pw.TableRow termRow(String num, String label, String text,
      {bool boldText = false}) {
    return pw.TableRow(children: [
      cell(num, bold: num.isNotEmpty, size: 10.5),
      cell(label, bold: true, left: true, size: 10.5),
      cell(text, bold: boldText, left: true, size: 10.5),
    ]);
  }

  // F4: Weight Bucket = converted total kg (bottle products par
  // total bottles), Rate/KG = per-kg rate (bottles par per-bottle).
  final qLines =
      quotationDocLines(sale.items, (id) => _findProduct(products, id));

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(31, 20, 31, 14),
      footer: (ctx) => pw.Image(ftr, width: 533, height: 46, fit: pw.BoxFit.contain),
      build: (ctx) => [
        pw.Image(hdr, width: 533, height: 121, fit: pw.BoxFit.contain),
        pw.SizedBox(height: 14),
        pw.Center(
          child: pw.Column(
            children: [
              pw.Text('QUOTATION',
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                      font: pw.Font.helveticaBold(), fontSize: 28, color: _orange)),
              pw.SizedBox(height: 4),
              pw.Text('($bracesName)',
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                      font: pw.Font.helveticaBold(), fontSize: 16, color: _orange)),
            ],
          ),
        ),
        pw.SizedBox(height: 14),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.black, width: 0.7),
          columnWidths: {
            0: const pw.FlexColumnWidth(0.55),
            1: const pw.FlexColumnWidth(2.8),
            2: const pw.FlexColumnWidth(1.05),
            3: const pw.FlexColumnWidth(1.2),
            4: const pw.FlexColumnWidth(1.3),
          },
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: cyan),
              children: [
                cell('S #', bold: true),
                cell('Products Name', bold: true, left: true),
                cell('Rate/KG', bold: true),
                cell('Weight Bucket', bold: true),
                cell('Amount/Cotton', bold: true),
              ],
            ),
            for (var i = 0; i < sale.items.length; i++)
              pw.TableRow(
                children: [
                  pw.Container(
                      color: srFill,
                      child: cell((i + 1).toString().padLeft(2, '0'), bold: true)),
                  cell(sale.items[i].name, left: true),
                  cell(_plainNum(qLines[i].unitPrice)),
                  pw.Container(
                    color: weightFill,
                    child: cell(_quotWeightText(qLines[i])),
                  ),
                  cell(_num(qLines[i].amount), bold: true),
                ],
              ),
          ],
        ),
        pw.SizedBox(height: 20),
        pw.Center(
          child: pw.Text('Term and Condition',
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                  fontSize: 15,
                  fontWeight: pw.FontWeight.bold,
                  decoration: pw.TextDecoration.underline)),
        ),
        pw.SizedBox(height: 10),
        pw.Table(
          columnWidths: {
            0: const pw.FlexColumnWidth(0.4),
            1: const pw.FlexColumnWidth(1.25),
            2: const pw.FlexColumnWidth(4.2),
          },
          children: [
            termRow('1.', 'Validity', validity, boldText: true),
            termRow('2.', 'Payment', 'Cash online & cheque Payment.'),
            termRow('3.', 'Quality',
                'The products will not be rejected, Once delivers and approves the products will not be return.'),
            termRow('4.', 'Short Supply',
                'Minimum Short Supply will be 1 cotton (Packing in a Box is detailed above.)'),
            termRow('5.', 'Delivery', 'Delivery timing is 9:00AM to 5:00PM'),
            termRow('', 'Note',
                'Make your Order through WhatsApp, Phone call & e-mail (${prof.email}) before 3, 4 working days. In case of Emergency order, it will be dispatches in 1, 2 working days'),
          ],
        ),
        pw.SizedBox(height: 18),
        // Contact us footer (file template).
        pw.Text('Contact us',
            style: pw.TextStyle(fontSize: 11.5, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 2),
        pw.Text('${prof.shortName}:',
            style: pw.TextStyle(
                fontSize: 11.5,
                fontWeight: pw.FontWeight.bold,
                decoration: pw.TextDecoration.underline)),
        pw.Text(prof.phone1, style: const pw.TextStyle(fontSize: 11.5)),
        pw.Text(prof.phone2, style: const pw.TextStyle(fontSize: 11.5)),
      ],
    ),
  );
  return doc.save();
}

/// Plain number without thousands separators (template Rate/KG: 1100).
/// Fractional rate 2 decimal tak saaf (Amount hamesha source total).
String _plainNum(double v) {
  if (v == v.roundToDouble()) return '${v.round()}';
  var s = v.toStringAsFixed(2);
  while (s.endsWith('0')) {
    s = s.substring(0, s.length - 1);
  }
  if (s.endsWith('.')) s = s.substring(0, s.length - 1);
  return s;
}

/// Quotation Weight Bucket ka template-style text: '10kg', '12 Bottle'.
String _quotWeightText(DocItemLine l) {
  if (l.qtyText.endsWith('kg')) return '${fmtBaseQty(l.baseQty)}kg';
  if (l.qtyText.endsWith('bottle') || l.qtyText.endsWith('bottles')) {
    return '${fmtBaseQty(l.baseQty)} Bottle';
  }
  return l.qtyText;
}

// ---------- Monthly report ----------

Future<Uint8List> buildReportPdf(ReportData r, Uint8List? logo, {CompanyProfile? profile}) async {
  final font = await _oswald();
  final prof = profile ?? CompanyProfile.defaults();
  final doc = pw.Document();
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(24),
      header: (ctx) => _pfHeader(prof, logo),
      footer: (ctx) => _pfFooter(prof),
      build: (ctx) => [
        _docTitle(font, 'REPORT', 'Monthly Report — ${monthLabel(r.month)}'),
        pw.Table(
          border: pw.TableBorder.all(color: _line),
          columnWidths: {0: const pw.FlexColumnWidth(2), 1: const pw.FlexColumnWidth(1)},
          children: [
            _row('Kul sale', rs(r.totalSale)),
            _row('Maal ki khareed (cost)', rs(r.totalCost)),
            _row('Mila hua munafa', rs(r.grossRealised)),
            _row('Baqaya munafa', rs(r.grossPending)),
            _row('Kharchay', rs(r.totalExp)),
            _row('Asli munafa — mila hua (khaas munafa − kharchay)', rs(r.netRealised)),
            _row('Udhaar baqaya (is mahine ki sale se)', rs(r.due)),
          ],
        ),
        pw.SizedBox(height: 14),
        pw.Text('Product-wise hisaab', style: pw.TextStyle(font: font, fontSize: 15)),
        pw.SizedBox(height: 6),
        if (r.perProd.isEmpty)
          pw.Text('Is mahine koi sale nahi.', style: pw.TextStyle(fontSize: 12, color: _ink2))
        else
          pw.Table(
            border: pw.TableBorder.all(color: _line),
            columnWidths: {
              0: const pw.FlexColumnWidth(2.2),
              1: const pw.FlexColumnWidth(0.7),
              2: const pw.FlexColumnWidth(1),
              3: const pw.FlexColumnWidth(1),
              4: const pw.FlexColumnWidth(1),
            },
            children: [
              _thRow([
                _Cell('Product', bold: true, header: true),
                _Cell('Qty', bold: true, header: true),
                _Cell('Sale', bold: true, header: true),
                _Cell('Khareed', bold: true, header: true),
                _Cell('Munafa', bold: true, header: true),
              ]),
              for (var i = 0; i < r.perProd.length; i++)
                pw.TableRow(
                  decoration: _zebraDec(i),
                  children: [
                    _Cell(r.perProd[i]['name'] as String),
                    _Cell('${r.perProd[i]['qty']}'),
                    _Cell(rs(r.perProd[i]['rev'] as double)),
                    _Cell(rs(r.perProd[i]['cost'] as double)),
                    _Cell(rs((r.perProd[i]['rev'] as double) - (r.perProd[i]['cost'] as double))),
                  ],
                ),
            ],
          ),
        pw.SizedBox(height: 14),
        pw.Text('Mahine ke kharchay', style: pw.TextStyle(font: font, fontSize: 15)),
        pw.SizedBox(height: 6),
        if (r.exps.isEmpty)
          pw.Text('Is mahine koi kharcha nahi.', style: pw.TextStyle(fontSize: 12, color: _ink2))
        else
          pw.Table(
            border: pw.TableBorder.all(color: _line),
            columnWidths: {
              0: const pw.FlexColumnWidth(1.2),
              1: const pw.FlexColumnWidth(2.4),
              2: const pw.FlexColumnWidth(1),
            },
            children: [
              _thRow([
                _Cell('Tareekh', bold: true, header: true),
                _Cell('Category', bold: true, header: true),
                _Cell('Raqam', bold: true, header: true),
              ]),
              for (var i = 0; i < r.exps.length; i++)
                pw.TableRow(
                  decoration: _zebraDec(i),
                  children: [
                    _Cell(fmtDate(r.exps[i].date)),
                    _Cell('${r.exps[i].category}${r.exps[i].note.isNotEmpty ? ' — ${r.exps[i].note}' : ''}'),
                    _Cell(rs(r.exps[i].amount)),
                  ],
                ),
            ],
          ),
        pw.SizedBox(height: 10),
        pw.Text(
            'Bills + invoices: ${r.billsCount} · Quotations: ${r.quotsCount} (quotation sale mein shamil nahi)',
            style: const pw.TextStyle(fontSize: 11, color: _ink2)),
      ],
    ),
  );
  return doc.save();
}

// ---------- Rate list ----------

Future<Uint8List> buildRateListPdf(List<Product> products, Uint8List? logo,
    {CompanyProfile? profile, Map<String, double>? priceOverrides, String? customerName}) async {
  final font = await _oswald();
  final prof = profile ?? CompanyProfile.defaults();
  final doc = pw.Document();
  final bg = await _templateBg();
  // One single table for all products — no category headings — with
  // one continuous serial number and zebra-striped body rows.
  // Wholesale column appears only when some product has a wholesale rate.
  final hasWs = products.any((p) => p.wsPrice > 0);
  var sr = 0;
  doc.addPage(
    pw.MultiPage(
      pageTheme: _pfTheme(bg),
      build: (ctx) => [
        _docTitle(font, 'RATE LIST',
            '${prof.shortName} · ${fmtDate(DateTime.now().toIso8601String().substring(0, 10))}${customerName != null && customerName.isNotEmpty ? ' · For: $customerName' : ''}'),
        pw.Table(
          border: pw.TableBorder.all(color: _line),
          columnWidths: {
            0: const pw.FlexColumnWidth(0.5),
            1: const pw.FlexColumnWidth(3),
            2: const pw.FlexColumnWidth(1.4),
            3: const pw.FlexColumnWidth(1),
            if (hasWs) 4: const pw.FlexColumnWidth(1),
          },
          children: [
            _thRow([
              _Cell('SR', bold: true, header: true),
              _Cell('Product', bold: true, header: true),
              _Cell('Packaging', bold: true, header: true),
              _Cell('Rate', bold: true, header: true),
              if (hasWs) _Cell('Wholesale', bold: true, header: true),
            ]),
            for (var i = 0; i < products.length; i++)
              pw.TableRow(
                decoration: _zebraDec(i),
                children: [
                  _Cell('${++sr}'),
                  _Cell(products[i].name),
                  _Cell(products[i].packagingLabel),
                  _Cell(rs(priceOverrides?[products[i].id] ?? products[i].price), bold: true),
                  if (hasWs)
                    _Cell(products[i].wsPrice > 0 ? rs(products[i].wsPrice) : '-'),
                ],
              ),
          ],
        ),
      ],
    ),
  );
  return doc.save();
}

// ---------- Customer ledger ----------

/// Customer ledger (statement) — FULLY ENGLISH, on the Pak Feroza
/// template. Build #11 columns (change #11): Date | Description |
/// Quantity | Price per KG | Amount | Balance (running balance).
/// No Opening Balance row (legacy opening entries still count in the
/// running balance so the final figure matches, but no such row is
/// printed). [sales] is used to look up bill details by saleId.
Future<Uint8List> buildLedgerPdf(Customer c, List<Sale> sales,
    {Uint8List? logo, CompanyProfile? profile}) async {
  final font = await _oswald();
  final doc = pw.Document();
  final bg = await _templateBg();
  final sorted = c.entries.toList()..sort((a, b) => a.date.compareTo(b.date));
  var run = 0.0;
  final rows = <({LedgerEntry e, double run, String desc, String qty, String perKg})>[];
  var billTotal = 0.0, billPaid = 0.0, discountTotal = 0.0, extraTotal = 0.0;
  for (final e in sorted) {
    run += e.addsToBalance ? e.amount : -e.amount;
    if (_isOpeningEntry(e)) continue; // no Opening Balance row (#11)
    rows.add((
      e: e,
      run: run,
      desc: _ledgerDescription(e, sales),
      qty: _ledgerQuantity(e, sales),
      perKg: _ledgerPricePerKg(e, sales),
    ));
    if (e.saleId.isNotEmpty) {
      final s = sales.where((x) => x.id == e.saleId).firstOrNull;
      if (s != null) {
        billTotal += s.total;
        billPaid += s.paid;
      }
    }
    if (e.type == 'discount') discountTotal += e.amount;
    if (e.type == 'extra') extraTotal += e.amount;
  }
  final bills = sales.where((s) => s.customerId == c.id && s.type != 'quotation').toList();
  doc.addPage(
    pw.MultiPage(
      pageTheme: _pfTheme(bg),
      build: (ctx) => [
        _docTitle(font, 'LEDGER', 'Customer Ledger Statement'),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('Customer: ${c.name}',
                style: pw.TextStyle(font: font, fontSize: 14, color: _ink)),
            if (c.phone.isNotEmpty)
              pw.Text('Phone: ${c.phone}', style: const pw.TextStyle(fontSize: 12)),
          ],
        ),
        pw.SizedBox(height: 4),
        pw.Text('Date: ${fmtDate(DateTime.now().toIso8601String().substring(0, 10))}',
            style: const pw.TextStyle(fontSize: 11, color: _ink2)),
        pw.SizedBox(height: 12),
        if (rows.isEmpty)
          pw.Text('No entries yet.', style: const pw.TextStyle(fontSize: 12, color: _ink2))
        else
          pw.Table(
            border: pw.TableBorder.all(color: _line),
            columnWidths: {
              0: const pw.FlexColumnWidth(1),
              1: const pw.FlexColumnWidth(2.4),
              2: const pw.FlexColumnWidth(1.15),
              3: const pw.FlexColumnWidth(1.1),
              4: const pw.FlexColumnWidth(1.1),
              5: const pw.FlexColumnWidth(1.15),
            },
            children: [
              _thRow([
                _Cell('Date', bold: true, header: true),
                _Cell('Description', bold: true, header: true),
                _Cell('Quantity', bold: true, header: true),
                _Cell('Price per KG', bold: true, header: true),
                _Cell('Amount', bold: true, header: true),
                _Cell('Balance', bold: true, header: true),
              ]),
              for (var i = 0; i < rows.length; i++)
                pw.TableRow(
                  decoration: _zebraDec(i),
                  children: [
                    _Cell(fmtDateShort(rows[i].e.date)),
                    _Cell(_plain(rows[i].desc)),
                    _Cell(_plain(rows[i].qty)),
                    _Cell(rows[i].perKg),
                    _Cell(
                        '${rows[i].e.addsToBalance ? '' : '- '}${rs(rows[i].e.amount)}'),
                    _Cell(rs(rows[i].run), bold: true),
                  ],
                ),
            ],
          ),
        pw.SizedBox(height: 12),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.end,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text('Bills: ${bills.length}', style: const pw.TextStyle(fontSize: 12)),
                pw.Text('Total Billed: ${rs(billTotal)}', style: const pw.TextStyle(fontSize: 12)),
                pw.Text('Total Paid: ${rs(billPaid)}', style: const pw.TextStyle(fontSize: 12)),
                if (discountTotal > 0)
                  pw.Text('Discounts: - ${rs(discountTotal)}', style: const pw.TextStyle(fontSize: 12)),
                if (extraTotal > 0)
                  pw.Text('Extra Charges: + ${rs(extraTotal)}', style: const pw.TextStyle(fontSize: 12)),
                pw.SizedBox(height: 4),
                pw.Text('BALANCE DUE: ${rs(c.balance)}',
                    style: pw.TextStyle(font: font, fontSize: 18, color: _brandDark)),
              ],
            ),
          ],
        ),
      ],
    ),
  );
  return doc.save();
}

/// Legacy opening-balance entry (pre-#11 data). Such rows are never
/// printed in the ledger document.
bool _isOpeningEntry(LedgerEntry e) =>
    e.saleId.isEmpty &&
    e.productName.isEmpty &&
    e.note.toLowerCase().contains('opening');

/// Description column: product name for goods/sale entries, plain
/// English label for payments/discounts/extras.
String _ledgerDescription(LedgerEntry e, List<Sale> sales) {
  if (e.productName.isNotEmpty) {
    if (e.saleId.isNotEmpty) {
      final s = sales.where((x) => x.id == e.saleId).firstOrNull;
      if (s != null) return '${e.productName} (${s.number})';
    }
    return e.productName;
  }
  if (e.saleId.isNotEmpty) {
    final s = sales.where((x) => x.id == e.saleId).firstOrNull;
    if (s != null) {
      final names = s.items.map((it) => it.name).join(', ');
      return names.isNotEmpty ? '$names (${s.number})' : 'Bill ${s.number}';
    }
    return 'Bill${e.note.isNotEmpty ? ' - ${e.note}' : ''}';
  }
  switch (e.type) {
    case 'payment':
      return 'Payment${e.method.isNotEmpty ? ' - ${e.method}' : ''}${e.note.isNotEmpty ? ' - ${e.note}' : ''}';
    case 'discount':
      return 'Discount${e.note.isNotEmpty ? ' - ${e.note}' : ''}';
    case 'extra':
      return 'Extra Charge${e.note.isNotEmpty ? ' - ${e.note}' : ''}';
    default:
      return e.note;
  }
}

/// Quantity column: as sent (6kg / 2 Carton / 6 pieces).
String _ledgerQuantity(LedgerEntry e, List<Sale> sales) {
  if (e.quantityLabel.isNotEmpty) return e.quantityLabel;
  if (e.saleId.isNotEmpty) {
    final s = sales.where((x) => x.id == e.saleId).firstOrNull;
    if (s != null && s.items.isNotEmpty) {
      return s.items
          .map((it) => it.qtyLabel.isNotEmpty ? it.qtyLabel : '${it.qtyPieces}')
          .join(', ');
    }
  }
  return '-';
}

/// Price per KG column.
String _ledgerPricePerKg(LedgerEntry e, List<Sale> sales) {
  if (e.pricePerKg > 0) return rs(e.pricePerKg);
  if (e.saleId.isNotEmpty) {
    final s = sales.where((x) => x.id == e.saleId).firstOrNull;
    if (s != null && s.items.length == 1) return rs(s.items.first.price);
  }
  return '-';
}

// ---------- Stock history ----------

/// Stock history of one product — template-form PDF table:
/// SR | Date | Type | Quantity | Amount | Note. Outgoing (sale)
/// entries show the amount they went for (change #5); stock-in has
/// no price. Quantity keeps the form it moved in (no conversion).
Future<Uint8List> buildStockHistoryPdf(Product p, List<StockMove> moves,
    {CompanyProfile? profile}) async {
  final font = await _oswald();
  final prof = profile ?? CompanyProfile.defaults();
  final doc = pw.Document();
  final bg = await _templateBg();
  final sorted = moves.toList()..sort((a, b) => a.date.compareTo(b.date));
  doc.addPage(
    pw.MultiPage(
      pageTheme: _pfTheme(bg),
      build: (ctx) => [
        _docTitle(font, 'STOCK HISTORY',
            '${prof.shortName} · ${p.name} · Current stock: ${p.stockLabel}'),
        pw.Table(
          border: pw.TableBorder.all(color: _line),
          columnWidths: {
            0: const pw.FlexColumnWidth(0.5),
            1: const pw.FlexColumnWidth(1.1),
            2: const pw.FlexColumnWidth(0.95),
            3: const pw.FlexColumnWidth(1.5),
            4: const pw.FlexColumnWidth(1.1),
            5: const pw.FlexColumnWidth(1.9),
          },
          children: [
            _thRow([
              _Cell('SR', bold: true, header: true),
              _Cell('Date', bold: true, header: true),
              _Cell('Type', bold: true, header: true),
              _Cell('Quantity', bold: true, header: true),
              _Cell('Amount', bold: true, header: true),
              _Cell('Note', bold: true, header: true),
            ]),
            for (var i = 0; i < sorted.length; i++)
              pw.TableRow(
                decoration: _zebraDec(i),
                children: [
                  _Cell('${i + 1}'),
                  _Cell(fmtDate(sorted[i].date)),
                  _Cell(sorted[i].type == 'in' ? 'Stock In' : 'Stock Out'),
                  _Cell(
                      sorted[i].formQty > 0 && sorted[i].formLabel.isNotEmpty
                          ? '${sorted[i].formQty} ${sorted[i].formLabel}'
                          : p.stockTextFor(sorted[i].qtyPieces),
                      bold: true),
                  _Cell(sorted[i].amount > 0 ? rs(sorted[i].amount) : '-'),
                  _Cell(sorted[i].note),
                ],
              ),
          ],
        ),
      ],
    ),
  );
  return doc.save();
}

// ---------- Barcode label ----------

Future<Uint8List> buildBarcodeLabelPdf(Product p, Uint8List? logo) async {
  final font = await _oswald();
  final doc = pw.Document();
  doc.addPage(
    pw.Page(
      pageFormat: const PdfPageFormat(220, 140),
      margin: const pw.EdgeInsets.all(10),
      build: (ctx) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Text('PAK FEROZA', style: pw.TextStyle(font: font, fontSize: 13, color: _brandDark)),
          pw.Text(p.name, style: const pw.TextStyle(fontSize: 11, color: _ink)),
          pw.SizedBox(height: 4),
          pw.BarcodeWidget(
            barcode: pw.Barcode.code39(),
            data: p.barcode,
            width: 180,
            height: 50,
            drawText: false,
          ),
          pw.SizedBox(height: 2),
          pw.Text(p.barcode, style: const pw.TextStyle(fontSize: 11, color: _ink)),
          pw.Text(rs(p.price), style: pw.TextStyle(font: font, fontSize: 12)),
        ],
      ),
    ),
  );
  return doc.save();
}

pw.TableRow _row(String label, String value) {
  return pw.TableRow(children: [
    _Cell(label),
    _Cell(value, bold: true),
  ]);
}

/// One table cell. Change #6: every cell in every generated document
/// is CENTER-aligned (text and block), headings included.
class _Cell extends pw.StatelessWidget {
  final String text;
  final bool bold;
  final bool header;
  final double size;
  _Cell(this.text, {this.bold = false, this.header = false, this.size = 10});

  @override
  pw.Widget build(pw.Context context) {
    return pw.Padding(
      // Slim rows like the template's table (~18pt/row) so a 12-row
      // rate list fits the template's table area on one page.
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      child: pw.Text(
        text,
        textAlign: pw.TextAlign.center,
        style: pw.TextStyle(
          fontSize: size,
          color: header ? PdfColors.white : _ink,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );
  }
}

// ---------- share / print helpers ----------
Future<void> sharePdf(Uint8List bytes, String filename) async {
  await Printing.sharePdf(bytes: bytes, filename: filename);
}

Future<void> shareFile(List<int> bytes, String filename, String mime) async {
  final xfile = XFile.fromData(Uint8List.fromList(bytes), name: filename, mimeType: mime);
  await Share.shareXFiles([xfile], text: filename);
}

Future<void> printPdf(Uint8List bytes, String name) async {
  await Printing.layoutPdf(name: name, onLayout: (_) async => bytes);
}
