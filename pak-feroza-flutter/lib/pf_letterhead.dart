// Pak Feroza template letterhead as Flutter widgets — used by the
// rate-list and ledger image cards (the PNGs shared on WhatsApp).
// Same design as the PDF letterhead in pdf_docs.dart: logo + teal /
// orange company title, "A Product of Gilgit Baltistan" ribbon,
// teal table headers, light-green zebra rows, orange/teal footer bar.
import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';

/// Template colours (sampled from Pak_Feroza_Updated_Quotation.pdf).
const pfTableTeal = Color(0xFF29ABE2);
const pfRibbonTeal = Color(0xFF2E8CA0);
const pfOrange = Color(0xFFE67926);
const pfZebra = Color(0xFFEEF6EA);

/// Template header/footer graphics, exactly as given — slices of
/// Pak_Feroza_Updated_Quotation.pdf page 1. Used at the top/bottom
/// of the rate-list and ledger image cards (WhatsApp shares) so they
/// match the template instead of a redraw.
class PfTemplateTop extends StatelessWidget {
  const PfTemplateTop({super.key});

  @override
  Widget build(BuildContext context) {
    return Image.asset('assets/pf_header.jpg',
        width: double.infinity, fit: BoxFit.fitWidth);
  }
}

class PfTemplateBottom extends StatelessWidget {
  const PfTemplateBottom({super.key});

  @override
  Widget build(BuildContext context) {
    return Image.asset('assets/pf_footer.jpg',
        width: double.infinity, fit: BoxFit.fitWidth);
  }
}

/// Header: full logo + company title + ribbon.
class PfDocHeader extends StatelessWidget {
  final CompanyProfile profile;
  const PfDocHeader({super.key, required this.profile});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Image.asset('assets/logo.png', height: 62, fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const SizedBox(height: 62)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _titleLine1(profile.name),
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800, color: pfTableTeal),
                  ),
                  if (profile.name.contains('(Private) Limited.'))
                    const Text(
                      '(Private) Limited.',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: pfOrange),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              flex: 1,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 5),
                color: pfRibbonTeal,
                alignment: Alignment.center,
                child: const Text('A Product of',
                    style: TextStyle(
                        color: Colors.white, fontStyle: FontStyle.italic, fontWeight: FontWeight.w700)),
              ),
            ),
            Expanded(
              flex: 1,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 5),
                color: pfOrange,
                alignment: Alignment.center,
                child: const Text('Gilgit Baltistan',
                    style: TextStyle(
                        color: Colors.white, fontStyle: FontStyle.italic, fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Company name without the '(Private) Limited.' suffix (shown on
/// its own orange line, as on the template).
String _titleLine1(String name) {
  final idx = name.indexOf('(Private) Limited.');
  if (idx < 0) return name;
  return name.substring(0, idx).trim();
}

/// "Contact us" block — bottom-left, as on the template.
class PfContactBlock extends StatelessWidget {
  final CompanyProfile profile;
  const PfContactBlock({super.key, required this.profile});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Contact us', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
        Text(profile.shortName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
        Text(profile.phone1, style: const TextStyle(fontSize: 12)),
        Text(profile.phone2, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}

/// Footer bar: orange/teal strips with phones, website, tagline, cities.
class PfDocFooter extends StatelessWidget {
  final CompanyProfile profile;
  const PfDocFooter({super.key, required this.profile});

  @override
  Widget build(BuildContext context) {
    const white = TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                color: pfOrange,
                child: Text('+92 ${profile.phone1.replaceAll('-', '')}  ·  +92 ${profile.phone2.replaceAll('-', '')}',
                    style: white),
              ),
            ),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                color: pfRibbonTeal,
                child: Text(profile.website, style: white, textAlign: TextAlign.center),
              ),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                color: pfRibbonTeal,
                child: Text(profile.footerTagline, style: white),
              ),
            ),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                color: pfOrange,
                child: Text(profile.cities, style: white, textAlign: TextAlign.center),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Quotation template navy (table header / QUOTATION title).
const pfNavy = Color(0xFF082E71);

/// Quotation "Contact us" block — same numbers as the ledger
/// footer (Shazil F2, 2026-12-18): Pak Feroza: 0327-5753676 /
/// 0342-8858995.
class PfQuoteContactBlock extends StatelessWidget {
  final CompanyProfile profile;
  const PfQuoteContactBlock({super.key, required this.profile});

  @override
  Widget build(BuildContext context) {
    const s = TextStyle(fontSize: 11.5);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Contact us', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
        Text('${profile.shortName}:',
            style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 11.5,
                decoration: TextDecoration.underline)),
        Text(profile.phone1, style: s),
        Text(profile.phone2, style: s),
      ],
    );
  }
}

/// One row of the quotation preview table.
typedef PfQuoteRow = ({String name, String rate, String weight, String amount});

/// Quotation document preview — file template look (build #11
/// change #12), used on the Quotation screen. Every table cell is
/// center-aligned (change #6), same as the generated PDF.
class PfQuotationPreview extends StatelessWidget {
  final CompanyProfile profile;
  final String customerName;
  final String dateLabel;
  final String numberLabel;
  final List<PfQuoteRow> rows;
  final String validity;

  const PfQuotationPreview({
    super.key,
    required this.profile,
    required this.customerName,
    required this.dateLabel,
    required this.numberLabel,
    required this.rows,
    required this.validity,
  });

  Widget _cell(String text, {bool bold = false, bool left = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Text(
        text,
        textAlign: left ? TextAlign.left : TextAlign.center,
        style: TextStyle(
          fontSize: 11,
          color: AppColors.ink,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
    );
  }

  TableRow _termRow(String num, String label, String text,
      {bool boldText = false}) {
    return TableRow(children: [
      _cell(num, bold: num.isNotEmpty),
      _cell(label, bold: true, left: true),
      _cell(text, bold: boldText, left: true),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final braces = customerName.trim().isNotEmpty ? customerName.trim() : 'Food Service';
    const cyan = Color(0xFF00B0F0);
    const srFill = Color(0xFFD9E2F3);
    const weightFill = Color(0xFFFCE4D6);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PfTemplateTop(),
          const SizedBox(height: 12),
          const Text('QUOTATION',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: pfOrange)),
          Text('($braces)',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w800, color: pfOrange)),
          const SizedBox(height: 12),
          Table(
            border: TableBorder.all(color: Colors.black, width: 0.7),
            columnWidths: const {
              0: FlexColumnWidth(0.55),
              1: FlexColumnWidth(2.8),
              2: FlexColumnWidth(1.05),
              3: FlexColumnWidth(1.2),
              4: FlexColumnWidth(1.3),
            },
            children: [
              TableRow(
                decoration: const BoxDecoration(color: cyan),
                children: [
                  _cell('S #', bold: true),
                  _cell('Products Name', bold: true, left: true),
                  _cell('Rate/KG', bold: true),
                  _cell('Weight Bucket', bold: true),
                  _cell('Amount/Cotton', bold: true),
                ],
              ),
              for (var i = 0; i < rows.length; i++)
                TableRow(
                  children: [
                    Container(
                        color: srFill,
                        child: _cell((i + 1).toString().padLeft(2, '0'), bold: true)),
                    _cell(rows[i].name, left: true),
                    _cell(rows[i].rate),
                    Container(color: weightFill, child: _cell(rows[i].weight)),
                    _cell(rows[i].amount, bold: true),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 16),
          const Text('Term and Condition',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  decoration: TextDecoration.underline)),
          const SizedBox(height: 8),
          Table(
            columnWidths: const {
              0: FlexColumnWidth(0.4),
              1: FlexColumnWidth(1.25),
              2: FlexColumnWidth(4.2),
            },
            children: [
              _termRow('1.', 'Validity', validity, boldText: true),
              _termRow('2.', 'Payment', 'Cash online & cheque Payment.'),
              _termRow('3.', 'Quality',
                  'The products will not be rejected, Once delivers and approves the products will not be return.'),
              _termRow('4.', 'Short Supply',
                  'Minimum Short Supply will be 1 cotton (Packing in a Box is detailed above.)'),
              _termRow('5.', 'Delivery', 'Delivery timing is 9:00AM to 5:00PM'),
              _termRow('', 'Note',
                  'Make your Order through WhatsApp, Phone call & e-mail (${profile.email}) before 3, 4 working days. In case of Emergency order, it will be dispatches in 1, 2 working days'),
            ],
          ),
          const SizedBox(height: 14),
          PfQuoteContactBlock(profile: profile),
          const SizedBox(height: 10),
          const PfTemplateBottom(),
        ],
      ),
    );
  }
}

/// Big orange document title, e.g. RATE LIST / LEDGER.
class PfDocTitle extends StatelessWidget {
  final String title;
  final String sub;
  const PfDocTitle(this.title, this.sub, {super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 12),
        Text(title,
            textAlign: TextAlign.center,
            style: oswaldStyle(size: 22, color: pfOrange)),
        const SizedBox(height: 2),
        Text(sub,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, color: AppColors.ink2)),
        const SizedBox(height: 10),
      ],
    );
  }
}
