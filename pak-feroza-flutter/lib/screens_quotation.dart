// Quotation section (build #11 change #12) — apni alag section.
// File template EXACT (5_kg_distributor_lis_2025_-.docx): braces
// mein customer ka naam, table S # | Products Name | Rate/KG |
// Weight Bucket | Amount/Cotton, Term and Condition table, Contact
// us footer. Products app ke products se aate hain — Rate/KG auto
// (customer ka rate ho to wo, warna product ki chalti price per kg),
// har field editable, Amount = Rate × Weight (haath se bhi badal
// sakte hain). Laptop par right side live preview, mobile par
// 'Preview Dekhein' button se sheet khulti hai.
// Design-fix round (2026-12-18): approved mockups ke mutabiq restyle
// — sirf styling; preview DOCUMENT (letterhead) template-exact hai,
// sirf us ke aas-paas ki card/chrome styling badli hai.
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../helpers.dart';
import '../lang.dart';
import '../models.dart';
import '../pdf_docs.dart';
import '../pf_letterhead.dart';
import '../store.dart';
import '../theme.dart';
import 'screens_bill.dart';
import 'xlsx.dart';

const _defaultValidity =
    'Due to USD inflation, previous rates have been revised,';

/// Ek quotation row: product (ya manual naam), Rate/KG, Weight
/// Bucket (text — '10kg', '12 Bottle'), Amount/Cotton.
class _QRow {
  String productId;
  final nameCtrl = TextEditingController();
  final rateCtrl = TextEditingController();
  final weightCtrl = TextEditingController();
  final amountCtrl = TextEditingController();
  bool amountOverride = false;

  _QRow({this.productId = ''});

  double get rate => double.tryParse(rateCtrl.text.trim()) ?? 0;

  /// Weight Bucket ka number ('10kg' -> 10, '12 Bottle' -> 12).
  double get weightNum {
    final m = RegExp(r'\d+(?:\.\d+)?').firstMatch(weightCtrl.text);
    return m == null ? 0 : (double.tryParse(m.group(0)!) ?? 0);
  }

  double get amount => amountOverride
      ? (double.tryParse(amountCtrl.text.trim()) ?? 0)
      : rate * weightNum;

  void syncAmount() {
    if (!amountOverride) amountCtrl.text = _fmtNum(amount);
  }

  void dispose() {
    nameCtrl.dispose();
    rateCtrl.dispose();
    weightCtrl.dispose();
    amountCtrl.dispose();
  }
}

String _fmtNum(double v) {
  if (v == v.roundToDouble()) {
    final whole = v.round().toString();
    final buf = StringBuffer();
    for (var i = 0; i < whole.length; i++) {
      if (i > 0 && (whole.length - i) % 3 == 0) buf.write(',');
      buf.write(whole[i]);
    }
    return buf.toString();
  }
  return v.toStringAsFixed(1);
}

class QuotationScreen extends StatefulWidget {
  const QuotationScreen({super.key});
  @override
  State<QuotationScreen> createState() => _QuotationScreenState();
}

class _QuotationScreenState extends State<QuotationScreen> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _validityCtrl = TextEditingController(text: _defaultValidity);
  final _searchCtrl = TextEditingController();
  final List<_QRow> _rows = [];
  Sale? _savedSale;
  bool _dirty = true;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _validityCtrl.dispose();
    _searchCtrl.dispose();
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  void _touch() {
    _dirty = true;
    setState(() {});
  }

  Customer? _findCustomer(AppState st) {
    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final ph = normalizePhone(phone);
    if (ph.isNotEmpty) {
      for (final c in st.db.customers) {
        if (normalizePhone(c.phone).isNotEmpty &&
            normalizePhone(c.phone) == ph) {
          return c;
        }
      }
    }
    if (name.isNotEmpty) {
      for (final c in st.db.customers) {
        if (c.name.toLowerCase() == name.toLowerCase()) return c;
      }
    }
    return null;
  }

  /// Product ka document rate (F4): bottle products par per-bottle
  /// rate; weight products par per-kg rate (customer ka rate ho to
  /// woh, warna product ki price — dono per piece se convert).
  double _ratePerKgFor(AppState st, Product p) {
    final custRate = _findCustomer(st)?.rates[p.id];
    final perPiece = (custRate != null && custRate > 0) ? custRate : p.price;
    if (p.isBottleBase) return perPiece;
    final f = p.baseKgPerPiece;
    return f > 0 ? perPiece / f : perPiece;
  }

  /// Default Weight Bucket packaging se (F4): weight products par
  /// total kg (fillings 10kg, 900 gm 10.8kg, glazed cherry 16kg),
  /// bottle products par total bottles (sauces 12 Bottle).
  (String, double) _defaultWeight(AppState st, Product p) {
    if (p.isBottleBase) {
      final n = p.hasBigUnit ? p.bigUnitSize : 1;
      return ('$n Bottle', n.toDouble());
    }
    final f = p.baseKgPerPiece;
    if (f > 0) {
      final num = p.hasBigUnit ? f * p.bigUnitSize : f;
      return ('${_fmtNum(num)}kg', num);
    }
    return ('1 ${p.pieceWord}', 1);
  }

  void _addProduct(AppState st, Product p) {
    final row = _QRow(productId: p.id);
    row.nameCtrl.text = p.name;
    row.rateCtrl.text = _fmtNum(_ratePerKgFor(st, p));
    row.weightCtrl.text = _defaultWeight(st, p).$1;
    row.syncAmount();
    _rows.add(row);
    _searchCtrl.clear();
    _touch();
  }

  void _addManualRow() {
    final row = _QRow();
    row.weightCtrl.text = '10kg';
    row.syncAmount();
    _rows.add(row);
    _touch();
  }

  void _removeRow(int i) {
    _rows.removeAt(i).dispose();
    _touch();
  }

  /// Customer chunte hi saari product rows ke rates us customer ke
  /// rates se bhar do (jis product ka rate na ho, wahan product ki
  /// price per kg rehti hai).
  void _pickCustomer(AppState st, Customer c) {
    _nameCtrl.text = c.name;
    _phoneCtrl.text = c.phone;
    for (final row in _rows) {
      if (row.productId.isEmpty) continue;
      final p = st.findProduct(row.productId);
      if (p == null) continue;
      row.rateCtrl.text = _fmtNum(_ratePerKgFor(st, p));
      row.syncAmount();
    }
    _touch();
  }

  List<SaleItem> _buildItems(AppState st) {
    final items = <SaleItem>[];
    for (final row in _rows) {
      final name = row.nameCtrl.text.trim();
      if (name.isEmpty) continue;
      final p = row.productId.isEmpty ? null : st.findProduct(row.productId);
      var qty = row.weightNum.round();
      if (qty <= 0) qty = 1;
      // Amount PDF mein qty × price se banta hai: weight fractional
      // ho ya amount haath se badla ho, to price is hisaab se set
      // karo ke PDF ka Amount/Cotton form jaisa hi aaye.
      var price = row.rate;
      if (row.amountOverride || row.weightNum != qty.toDouble()) {
        price = qty > 0 ? row.amount / qty : row.rate;
      }
      final f = p == null ? 0.0 : p.baseKgPerPiece;
      items.add(
        SaleItem(
          productId: row.productId,
          name: name,
          qtyPieces: qty,
          price: price,
          // Cost per document unit: bottle products par per bottle,
          // weight products par per kg.
          cost: p == null
              ? 0
              : (p.isBottleBase ? p.cost : (f > 0 ? p.cost / f : p.cost)),
          packaging: p?.packagingLabel ?? '',
          weightLabel: row.weightCtrl.text.trim(),
          qtyLabel: row.weightCtrl.text.trim(),
        ),
      );
    }
    return items;
  }

  Sale? _ensureSaved(AppState st) {
    if (_savedSale != null && !_dirty) return _savedSale;
    final items = _buildItems(st);
    if (items.isEmpty) {
      showToast(tr(st.lang, 'store_add_item_first'));
      return null;
    }
    final sale = st.saveQuotationSale(
      customerName: _nameCtrl.text.trim(),
      customerPhone: _phoneCtrl.text.trim(),
      validity: _validityCtrl.text.trim(),
      rows: items,
    );
    if (sale != null) {
      _savedSale = sale;
      _dirty = false;
      setState(() {});
    }
    return sale;
  }

  Future<Uint8List?> _loadLogo() async {
    try {
      final data = await DefaultAssetBundle.of(context).load('assets/logo.png');
      return data.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  void _clearForm() {
    for (final r in _rows) {
      r.dispose();
    }
    _rows.clear();
    _nameCtrl.clear();
    _phoneCtrl.clear();
    _validityCtrl.text = _defaultValidity;
    _savedSale = null;
    _dirty = true;
    setState(() {});
  }

  double get _grandTotal => _rows.fold(0.0, (s, r) => s + r.amount);

  String _nextNumber(AppState st) =>
      _savedSale?.number ??
      'QTN-${(st.db.counters.quotation + 1).toString().padLeft(4, '0')}';

  PfQuotationPreview _preview(AppState st) {
    return PfQuotationPreview(
      profile: st.db.profile,
      customerName: _nameCtrl.text.trim(),
      dateLabel: fmtDate(todayStr()),
      numberLabel: _nextNumber(st),
      rows: [
        for (final r in _rows)
          (
            name: r.nameCtrl.text.trim(),
            // Template Rate/KG is a plain number (1100); Amount keeps commas.
            rate: r.rate == r.rate.roundToDouble()
                ? '${r.rate.round()}'
                : '${r.rate}',
            weight: r.weightCtrl.text.trim(),
            amount: _fmtNum(r.amount),
          ),
      ],
      validity: _validityCtrl.text.trim().isEmpty
          ? _defaultValidity
          : _validityCtrl.text.trim(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final wide = MediaQuery.of(context).size.width >= 900;

    final form = _formCard(st, wide);
    final buttons = _buttonsRow(st, wide);

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 110),
      children: [
        ScreenHeader(
          title: tr(st.lang, 'quot_title'),
          subtitle: 'Create, preview and save quotations for your customers.',
          actions: [if (wide) const _QDateChip()],
        ),
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 7, child: form),
              const SizedBox(width: 14),
              Expanded(
                flex: 6,
                child: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppColors.wash,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.line),
                            ),
                            child: const Icon(
                              Icons.visibility_outlined,
                              size: 21,
                              color: AppColors.navy2,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            tr(st.lang, 'quot_preview'),
                            style: oswaldStyle(
                              size: 19,
                              weight: FontWeight.w700,
                            ),
                          ),
                          const Spacer(),
                          const Pill.blue('A4 · Live Preview'),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Document template-exact hai — sirf bahari
                      // safed card + soft shadow styling hai.
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.line),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: _preview(st),
                      ),
                      const SizedBox(height: 14),
                      buttons,
                    ],
                  ),
                ),
              ),
            ],
          )
        else ...[
          form,
          const SizedBox(height: 4),
          FrostButton(
            'Preview Dekhein',
            kind: BtnKind.primary,
            block: true,
            icon: Icons.visibility_outlined,
            onPressed: () => showAppModal<void>(
              context,
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: AppColors.wash,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.line),
                        ),
                        child: const Icon(
                          Icons.visibility_outlined,
                          size: 20,
                          color: AppColors.navy2,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        tr(st.lang, 'quot_preview'),
                        style: oswaldStyle(size: 18, weight: FontWeight.w700),
                      ),
                      const Spacer(),
                      const Pill.blue('A4 · Live Preview'),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.line),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: _preview(st),
                  ),
                  const SizedBox(height: 12),
                  FrostButton(
                    tr(st.lang, 'common_close'),
                    block: true,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          buttons,
        ],
      ],
    );
  }

  Widget _buttonsRow(AppState st, bool wide) {
    final save = FrostButton(
      tr(st.lang, 'quot_save'),
      kind: BtnKind.primary,
      block: true,
      icon: Icons.save_outlined,
      onPressed: () async {
        final sale = _ensureSaved(st);
        if (sale != null && context.mounted) {
          await showSavedSheet(context, st, sale);
        }
      },
    );
    final print = FrostButton(
      'Print',
      block: true,
      icon: Icons.print_outlined,
      onPressed: () async {
        final sale = _ensureSaved(st);
        if (sale == null) return;
        final bytes = await buildQuotationPdf(
          sale,
          await _loadLogo(),
          profile: st.db.profile, products: st.db.products,
        );
        await printPdf(bytes, sale.number);
      },
    );
    final pdf = FrostButton(
      'PDF',
      block: true,
      icon: Icons.picture_as_pdf_outlined,
      onPressed: () async {
        final sale = _ensureSaved(st);
        if (sale == null) return;
        final bytes = await buildQuotationPdf(
          sale,
          await _loadLogo(),
          profile: st.db.profile, products: st.db.products,
        );
        await sharePdf(bytes, '${sale.number}.pdf');
      },
    );
    final excel = FrostButton(
      tr(st.lang, 'prod_export_excel'),
      block: true,
      icon: Icons.table_view_outlined,
      onPressed: () => _exportQuotationExcel(st),
    );
    // Mockup: Save (orange, chauda) + Print + PDF (safed) ek hi row.
    return Row(
      children: [
        Expanded(flex: 2, child: save),
        const SizedBox(width: 8),
        Expanded(child: print),
        const SizedBox(width: 8),
        Expanded(child: pdf),
        const SizedBox(width: 8),
        Expanded(child: excel),
      ],
    );
  }

  /// Quotation Excel (F3): form mein jo items hain wahi export
  /// hote hain (S # | Product | Rate/KG | Weight Bucket | Amount).
  Future<void> _exportQuotationExcel(AppState st) async {
    final rows = [
      for (final r in _rows)
        if (r.nameCtrl.text.trim().isNotEmpty) r,
    ];
    if (rows.isEmpty) {
      showToast(tr(st.lang, 'store_add_item_first'));
      return;
    }
    final bytes = buildTableXlsx(
      sheetName: 'Quotation',
      titleLines: [
        '${st.db.profile.shortName} — Quotation',
        'Quotation No: ${_nextNumber(st)}',
        if (_nameCtrl.text.trim().isNotEmpty)
          'Customer: ${_nameCtrl.text.trim()}',
        'Date: ${fmtDate(todayStr())}',
      ],
      headers: const [
        'S #',
        'Product Name',
        'Rate/KG (Rs)',
        'Weight Bucket',
        'Amount (Rs)',
      ],
      rows: [
        for (var i = 0; i < rows.length; i++)
          [
            i + 1,
            rows[i].nameCtrl.text.trim(),
            rows[i].rate,
            rows[i].weightCtrl.text.trim(),
            rows[i].amount,
          ],
      ],
      summaryRows: [
        ['Total (Rs)', _grandTotal],
      ],
      colWidths: const [7, 30, 15, 16, 15],
    );
    await shareFile(bytes, 'Pak-Feroza-Quotation-${_nextNumber(st)}.xlsx',
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
  }

  Widget _formCard(AppState st, bool wide) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.wash,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.line),
                ),
                child: const Icon(
                  Icons.description_outlined,
                  size: 21,
                  color: AppColors.navy2,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Quotation Banayein',
                        maxLines: 1,
                        style: oswaldStyle(size: 19, weight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Container(
                      width: 44,
                      height: 3,
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ],
                ),
              ),
              FrostButton('Saaf karo', small: true, onPressed: _clearForm),
            ],
          ),
          const SizedBox(height: 14),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _nameField(st)),
                const SizedBox(width: 10),
                Expanded(child: _validityField(st)),
              ],
            )
          else ...[
            _nameField(st),
            const SizedBox(height: 10),
            _validityField(st),
          ],
          if (st.db.customers.isNotEmpty) ...[
            const SizedBox(height: 10),
            FieldLabel(tr(st.lang, 'scan_pick_customer')),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in st.db.customers)
                  FrostChip(
                    label: c.name,
                    selected:
                        _nameCtrl.text.trim().toLowerCase() ==
                        c.name.toLowerCase(),
                    onTap: () => _pickCustomer(st, c),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          // Products List heading + count chip (mobile mockup).
          Row(
            children: [
              Container(
                width: 4,
                height: 20,
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Products List',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.heading,
                  ),
                ),
              ),
              Pill.blue('${_rows.length} items'),
            ],
          ),
          const SizedBox(height: 10),
          // Items table (template headings exact): S # | Products
          // Name | Rate/KG | Weight Bucket | Amount/Cotton — laptop
          // aur mobile dono par wahi columns; mobile par table
          // horizontally scroll hoti hai, header hamesha nazar aata hai.
          if (_rows.isEmpty)
            EmptyState(
              icon: Icons.description_outlined,
              title: tr(st.lang, 'scan_no_items'),
              actionLabel: tr(st.lang, 'quot_add_product'),
              onAction: _addManualRow,
            )
          else
            LayoutBuilder(
              builder: (ctx, constraints) {
                final w = constraints.maxWidth < 640
                    ? 640.0
                    : constraints.maxWidth;
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: w,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(color: AppColors.line),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            decoration: const BoxDecoration(
                              color: AppColors.navy,
                              border: Border(
                                bottom: BorderSide(color: AppColors.line),
                              ),
                            ),
                            child: Row(
                              children: [
                                _th('S #', 36, first: true),
                                _th(
                                  'Products Name',
                                  null,
                                  align: TextAlign.left,
                                ),
                                _th('Rate/KG', 104),
                                _th('Weight Bucket', 124),
                                _th(
                                  'Amount/Cotton',
                                  124,
                                  align: TextAlign.right,
                                ),
                                const SizedBox(width: 38),
                              ],
                            ),
                          ),
                          for (var i = 0; i < _rows.length; i++)
                            _rowWidget(st, i),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              color: AppColors.tableHead,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.line),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  tr(st.lang, 'quot_grand_total'),
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.muted,
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      rs(_grandTotal),
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: AppColors.heading,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Add Product — app ke products se, ya manual naam.
          SearchField(
            controller: _searchCtrl,
            hint: tr(st.lang, 'scan_name_hint'),
            onChanged: (_) => setState(() {}),
          ),
          _searchResults(st),
          const SizedBox(height: 10),
          if (wide)
            Row(
              children: [
                _QDashedAddButton(
                  label: tr(st.lang, 'quot_add_product'),
                  expand: false,
                  onTap: () {
                    if (st.db.products.isEmpty) {
                      _addManualRow();
                    } else {
                      showToast(tr(st.lang, 'scan_name_hint'));
                    }
                  },
                ),
                const SizedBox(width: 8),
                FrostButton(
                  'Manual product',
                  small: true,
                  icon: Icons.edit_outlined,
                  onPressed: _addManualRow,
                ),
                const Expanded(
                  child: Text(
                    'Rates editable hain. Amount khud banta hai.',
                    textAlign: TextAlign.right,
                    maxLines: 2,
                    style: TextStyle(fontSize: 12, color: AppColors.muted),
                  ),
                ),
              ],
            )
          else ...[
            SizedBox(
              width: double.infinity,
              child: _QDashedAddButton(
                label: tr(st.lang, 'quot_add_product'),
                expand: false,
                onTap: () {
                  if (st.db.products.isEmpty) {
                    _addManualRow();
                  } else {
                    showToast(tr(st.lang, 'scan_name_hint'));
                  }
                },
              ),
            ),
            const SizedBox(height: 8),
            FrostButton(
              'Manual product',
              small: true,
              block: true,
              icon: Icons.edit_outlined,
              onPressed: _addManualRow,
            ),
          ],
          if (!wide) ...[
            const SizedBox(height: 8),
            const Text(
              'Rates editable hain. Amount khud banta hai.',
              style: TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ],
        ],
      ),
    );
  }

  Widget _th(
    String s,
    double? width, {
    TextAlign align = TextAlign.center,
    bool first = false,
  }) {
    final cell = Container(
      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
      decoration: BoxDecoration(
        border: first
            ? null
            : const Border(left: BorderSide(color: Colors.white24)),
      ),
      child: Text(
        s,
        textAlign: align,
        style: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
    return width == null
        ? Expanded(child: cell)
        : SizedBox(width: width, child: cell);
  }

  Widget _nameField(AppState st) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(tr(st.lang, 'quot_customer')),
        TextField(
          controller: _nameCtrl,
          decoration: fieldDecoration(
            hint: 'Customer ka naam (braces mein aayega)',
            icon: Icons.person_outline,
          ),
          onChanged: (_) => _touch(),
        ),
      ],
    );
  }

  Widget _validityField(AppState st) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(tr(st.lang, 'quot_validity')),
        TextField(
          controller: _validityCtrl,
          decoration: fieldDecoration(icon: Icons.calendar_month_outlined),
          onChanged: (_) => _touch(),
        ),
      ],
    );
  }

  Widget _searchResults(AppState st) {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.length < 2) return const SizedBox.shrink();
    final hits = st.db.products
        .where((p) => p.name.toLowerCase().contains(q) || p.barcode.contains(q))
        .take(6)
        .toList();
    if (hits.isEmpty) return const SizedBox.shrink();
    final rows = groupProductRows(hits);
    return Container(
      margin: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(8),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: rows.map((row) {
          final p = st.selectedVariant(row);
          return InkWell(
            onTap: () => _addProduct(st, p),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: Color(0xFFEDF2F9))),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              row.hasMultipleVariants ? row.flavour : p.name,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.heading,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Muted(
                              '${rs(_ratePerKgFor(st, p))} / KG · ${_defaultWeight(st, p).$1}',
                              size: 12,
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.add_circle,
                        size: 24,
                        color: AppColors.accent,
                      ),
                    ],
                  ),
                  if (row.hasMultipleVariants) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final v in row.variants)
                          FrostChip(
                            label: v.packagingShort,
                            selected: v.id == p.id,
                            onTap: () => st.setSelectedVariant(row, v.id),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _rowWidget(AppState st, int i) {
    final row = _rows[i];
    final nameField = TextField(
      controller: row.nameCtrl,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: AppColors.heading,
      ),
      decoration: fieldDecoration(hint: 'Products Name'),
      onChanged: (_) => _touch(),
    );
    final rateField = TextField(
      controller: row.rateCtrl,
      keyboardType: TextInputType.number,
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: AppColors.ink,
      ),
      decoration: fieldDecoration(hint: 'Rate/KG'),
      onChanged: (_) {
        row.syncAmount();
        _touch();
      },
    );
    final weightField = TextField(
      controller: row.weightCtrl,
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: AppColors.ink,
      ),
      decoration: fieldDecoration(hint: '10kg'),
      onChanged: (_) {
        row.syncAmount();
        _touch();
      },
    );
    final amountField = TextField(
      controller: row.amountCtrl,
      keyboardType: TextInputType.number,
      textAlign: TextAlign.right,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: AppColors.heading,
      ),
      decoration: fieldDecoration(hint: 'Amount'),
      onChanged: (v) {
        row.amountOverride = v.trim().isNotEmpty;
        if (!row.amountOverride) row.syncAmount();
        _touch();
      },
    );
    final deleteBtn = InkWell(
      onTap: () => _removeRow(i),
      borderRadius: BorderRadius.circular(8),
      child: const SizedBox(
        width: 38,
        height: 38,
        child: Icon(Icons.delete_outline, size: 20, color: AppColors.muted),
      ),
    );

    Widget cell(Widget child, {double? width, bool first = false}) {
      final c = Container(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 7),
        decoration: BoxDecoration(
          border: first
              ? null
              : const Border(left: BorderSide(color: AppColors.line)),
        ),
        child: child,
      );
      return width == null
          ? Expanded(child: c)
          : SizedBox(width: width, child: c);
    }

    return Container(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: i == 0 ? Colors.transparent : AppColors.line),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          cell(
            Text(
              '${i + 1}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppColors.heading,
              ),
            ),
            width: 36,
            first: true,
          ),
          cell(nameField),
          cell(rateField, width: 104),
          cell(weightField, width: 124),
          cell(amountField, width: 124),
          SizedBox(width: 38, child: deleteBtn),
        ],
      ),
    );
  }
}

/// Header ke right side ka date chip (mockup).
class _QDateChip extends StatelessWidget {
  const _QDateChip();
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.calendar_month_outlined,
            size: 18,
            color: AppColors.navy2,
          ),
          const SizedBox(width: 7),
          Text(
            fmtDate(todayStr()),
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppColors.heading,
            ),
          ),
        ],
      ),
    );
  }
}

/// Saada add button: safed surface, plain border, orange + icon.
class _QDashedAddButton extends StatelessWidget {
  final String label;
  final bool expand;
  final VoidCallback onTap;
  const _QDashedAddButton({
    required this.label,
    required this.onTap,
    this.expand = false,
  });

  @override
  Widget build(BuildContext context) {
    final btn = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.line),
          ),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.add, size: 18, color: AppColors.accent),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.heading,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return expand ? Expanded(child: btn) : btn;
  }
}
