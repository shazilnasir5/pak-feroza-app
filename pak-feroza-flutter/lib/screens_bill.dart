// Bill section (build #11 changes #13 + #18) — Clean Light design:
// Bill | Invoice tabs (Quotation ki apni alag section hai), customer
// block (Name / Phone / Date / No. — Invoice par P.O Number + Address
// bhi), Items table SR | Product | Packaging | Qty | Rate | Amount,
// side par chhota Scan button (popup kholta hai), Bill Summary card.
// Sale price har line par badli ja sakti hai; badli hui price us
// customer ka rate ban jati hai (Answer C — saveDoc mein hota hai).
// Laptop: items left, summary right. Mobile: wahi design stacked.
// Design-fix round (2026-12-18): approved mockups ke mutabiq restyle
// — sirf styling, logic wahi hai.
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../helpers.dart';
import '../lang.dart';
import '../models.dart';
import '../pdf_docs.dart';
import '../store.dart';
import '../theme.dart';
import 'screens_scan.dart';

class BillScreen extends StatefulWidget {
  const BillScreen({super.key});
  @override
  State<BillScreen> createState() => _BillScreenState();
}

class _BillScreenState extends State<BillScreen> {
  final _searchFocus = FocusNode();

  @override
  void dispose() {
    _searchFocus.dispose();
    super.dispose();
  }

  String _nextNumber(AppState st) {
    if (st.docType == 'invoice') {
      return 'INV-${(st.db.counters.invoice + 1).toString().padLeft(4, '0')}';
    }
    return 'BILL-${(st.db.counters.bill + 1).toString().padLeft(4, '0')}';
  }

  Future<void> _pickDate(AppState st) async {
    final parts = st.docDate.split('-');
    final initial = parts.length == 3
        ? DateTime(
            int.tryParse(parts[0]) ?? DateTime.now().year,
            int.tryParse(parts[1]) ?? 1,
            int.tryParse(parts[2]) ?? 1,
          )
        : DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    st.docDate =
        '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    st.refresh();
  }

  void _pickCustomer(AppState st, Customer c) {
    st.custNameCtrl.text = c.name;
    st.custPhoneCtrl.text = c.phone;
    // Invoice template ka Bill To address — customer ka save-shuda
    // address khud aa jaye (banda badal bhi sakta hai).
    if (c.address.isNotEmpty) st.addressCtrl.text = c.address;
    st.applyCustomerRates();
    st.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final wide = MediaQuery.of(context).size.width >= 900;
    final isInvoice = st.docType == 'invoice';

    final header = _headerCard(st, wide, isInvoice);
    final items = _itemsCard(st, wide);
    final summary = _summaryCard(st, isInvoice);

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 110),
      children: [
        ScreenHeader(
          title: isInvoice ? 'New Invoice' : 'New Bill',
          subtitle: isInvoice
              ? 'Create a new invoice for your customer.'
              : 'Create a new sales bill for your customer.',
          actions: [if (wide) const _DateChip()],
        ),
        // Bill | Invoice tabs (Quotation alag section mein hai) —
        // white container, active tab orange gradient pill + icon.
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: wide ? 340 : double.infinity),
          child: _BillTabs(
            isInvoice: isInvoice,
            invoiceLabel: tr(st.lang, 'bill_invoice_tab'),
            onChanged: (v) {
              st.docType = v;
              st.refresh();
            },
          ),
        ),
        const SizedBox(height: 14),
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 7, child: Column(children: [header, items])),
              const SizedBox(width: 14),
              SizedBox(width: 360, child: summary),
            ],
          )
        else ...[
          header,
          items,
          summary,
        ],
      ],
    );
  }

  // ---------- Customer / document header block ----------

  Widget _headerCard(AppState st, bool wide, bool isInvoice) {
    final cust = st.currentBillCustomer();
    final nameField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(tr(st.lang, 'common_customer_name')),
        TextField(
          controller: st.custNameCtrl,
          decoration: fieldDecoration(
            hint: tr(st.lang, 'scan_name_khata'),
            icon: Icons.person_outline,
          ),
          onChanged: (_) => st.applyCustomerRates(),
        ),
      ],
    );
    final phoneField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FieldLabel('Phone'),
        TextField(
          controller: st.custPhoneCtrl,
          keyboardType: TextInputType.phone,
          decoration: fieldDecoration(
            hint: '03xx-xxxxxxx',
            icon: Icons.smartphone_outlined,
          ),
          onChanged: (_) => st.applyCustomerRates(),
        ),
      ],
    );
    final dateField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(tr(st.lang, 'bill_date')),
        InkWell(
          onTap: () => _pickDate(st),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.wash,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFDCE7F4)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.calendar_month_outlined,
                  size: 20,
                  color: AppColors.muted,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      fmtDate(st.docDate.isEmpty ? todayStr() : st.docDate),
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.heading,
                      ),
                    ),
                  ),
                ),
                const Icon(
                  Icons.keyboard_arrow_down,
                  size: 18,
                  color: AppColors.muted,
                ),
              ],
            ),
          ),
        ),
      ],
    );
    final numberField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(isInvoice ? 'Invoice No.' : 'Bill No.'),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.wash,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFDCE7F4)),
          ),
          child: Row(
            children: [
              const Icon(Icons.tag, size: 20, color: AppColors.muted),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  _nextNumber(st),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.heading,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              InkWell(
                onTap: st.refresh,
                borderRadius: BorderRadius.circular(8),
                child: const Padding(
                  padding: EdgeInsets.all(2),
                  child: Icon(Icons.refresh, size: 17, color: AppColors.muted),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: nameField),
                const SizedBox(width: 10),
                Expanded(flex: 2, child: phoneField),
                const SizedBox(width: 10),
                Expanded(flex: 2, child: dateField),
                const SizedBox(width: 10),
                Expanded(flex: 2, child: numberField),
              ],
            )
          else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: nameField),
                const SizedBox(width: 10),
                Expanded(child: phoneField),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: dateField),
                const SizedBox(width: 10),
                Expanded(child: numberField),
              ],
            ),
          ],
          if (isInvoice) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FieldLabel(tr(st.lang, 'bill_po')),
                      TextField(
                        controller: st.poCtrl,
                        decoration: fieldDecoration(
                          hint: 'P.O #',
                          icon: Icons.receipt_outlined,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FieldLabel(tr(st.lang, 'bill_address')),
                      TextField(
                        controller: st.addressCtrl,
                        decoration: fieldDecoration(
                          hint: 'Bill To address',
                          icon: Icons.location_on_outlined,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
          if (cust != null && cust.rates.isNotEmpty) ...[
            const SizedBox(height: 8),
            Muted(tr(st.lang, 'bill_customer_rate_note'), size: 12),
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
                        st.custNameCtrl.text.trim().toLowerCase() ==
                        c.name.toLowerCase(),
                    onTap: () => _pickCustomer(st, c),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ---------- Items ----------

  Widget _itemsCard(AppState st, bool wide) {
    final t = st.cartTotals();
    return AppCard(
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
                      'Items',
                      style: oswaldStyle(size: 20, weight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${st.cart.length} items added',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              // Chhota Scan button — popup khulta hai (camera / USB /
              // phone connect settings usi ke andar hain). Label
              // mockup ke mutabiq sirf "Scan" hai.
              FrostButton(
                'Scan',
                small: true,
                icon: Icons.qr_code_scanner,
                onPressed: () => showScanPopup(context, st),
              ),
              const SizedBox(width: 6),
              GlassIconButton(
                Icons.keyboard_outlined,
                tooltip: tr(st.lang, 'bill_manual_barcode'),
                onTap: () async {
                  final code = await _askBarcode(context, st);
                  if (code != null && code.isNotEmpty) st.handleCode(code);
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Add Product by Name — main tareeqa manual hai.
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.line),
            ),
            child: TextField(
              controller: st.billSearchCtrl,
              focusNode: _searchFocus,
              onChanged: (_) => st.refresh(),
              style: const TextStyle(fontSize: 15, color: AppColors.ink),
              decoration: InputDecoration(
                hintText: tr(st.lang, 'scan_name_hint'),
                hintStyle: const TextStyle(
                  color: Color(0xFF93A5BE),
                  fontSize: 15,
                ),
                prefixIcon: const Icon(
                  Icons.search,
                  size: 21,
                  color: AppColors.muted,
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          _BillSearchResults(
            onPick: (p) {
              st.addToCart(
                p,
                p.bigUnitSize > 0 ? p.bigUnitSize : 1,
                asBig: p.hasBigUnit,
              );
              Beeper.beep();
              showToast(trf(st.lang, 'store_product_added', {'n': p.name}));
              st.billSearchCtrl.clear();
            },
          ),
          if (st.db.products.any((p) => p.wsPrice > 0)) ...[
            const SizedBox(height: 10),
            SegControl<String>(
              options: [
                ('retail', tr(st.lang, 'scan_retail')),
                ('wholesale', tr(st.lang, 'scan_wholesale')),
              ],
              value: st.rateTier,
              onChanged: (v) {
                st.rateTier = v;
                st.refresh();
              },
            ),
          ],
          const SizedBox(height: 12),
          if (st.cart.isEmpty)
            EmptyState(
              icon: Icons.qr_code_scanner,
              title: tr(st.lang, 'scan_no_items'),
              actionLabel: 'Add Item',
              onAction: () => _searchFocus.requestFocus(),
            )
          else
            _itemsTable(st),
          const SizedBox(height: 12),
          Row(
            children: [
              _DashedAddButton(
                label: 'Add Item',
                expand: !wide,
                onTap: () => _searchFocus.requestFocus(),
              ),
              if (wide) ...[
                const Spacer(),
                const Text(
                  'Subtotal',
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.muted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  rs(t.sub),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.heading,
                  ),
                ),
              ],
            ],
          ),
          if (!wide) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                const Text(
                  'Subtotal',
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.muted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  rs(t.sub),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.heading,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// Items ki proper table — laptop aur mobile dono par wahi
  /// SR | Product | Packaging | Qty | Rate | Amount columns.
  /// Mobile par table apni kam-az-kam chaudai rakhti hai aur
  /// horizontally scroll hoti hai; header hamesha nazar aata hai.
  Widget _itemsTable(AppState st) {
    return LayoutBuilder(
      builder: (ctx, constraints) {
        final w = constraints.maxWidth < 720 ? 720.0 : constraints.maxWidth;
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
                  _tableHeader(),
                  for (var i = 0; i < st.cart.length; i++) _CartLine(index: i),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _tableHeader() {
    Widget h(
      String s, {
      double? width,
      TextAlign align = TextAlign.center,
      bool first = false,
    }) {
      final cell = Container(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
        decoration: BoxDecoration(
          border: first
              ? null
              : const Border(left: BorderSide(color: AppColors.line)),
        ),
        child: Text(
          s,
          textAlign: align,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.heading,
          ),
        ),
      );
      return width == null
          ? Expanded(child: cell)
          : SizedBox(width: width, child: cell);
    }

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.tableHead,
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          h('SR', width: 34, first: true),
          h('Product', align: TextAlign.left),
          h('Packaging', width: 184, align: TextAlign.left),
          h('Qty', width: 144),
          h('Rate (Rs)', width: 96, align: TextAlign.right),
          h('Amount (Rs)', width: 100, align: TextAlign.right),
          const SizedBox(width: 36),
        ],
      ),
    );
  }

  // ---------- Bill Summary ----------

  Widget _summaryCard(AppState st, bool isInvoice) {
    final t = st.cartTotals();
    final paid = double.tryParse(st.paidNowCtrl.text) ?? 0;
    final balance = (t.total - paid).clamp(0, double.infinity).toDouble();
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
                  Icons.receipt_long,
                  size: 21,
                  color: AppColors.accent,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                tr(st.lang, 'bill_summary'),
                style: oswaldStyle(size: 19, weight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.tableHead,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Flexible(
                  child: Text(
                    'Total',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      color: AppColors.muted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      rs(t.total),
                      style: const TextStyle(
                        fontSize: 30,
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
          _TotalRow('Subtotal', rs(t.sub)),
          const SizedBox(height: 8),
          FieldLabel('Discount (Rs)'),
          TextField(
            controller: st.discountCtrl,
            keyboardType: TextInputType.number,
            decoration: fieldDecoration(icon: Icons.percent),
            onChanged: (_) => st.refresh(),
          ),
          const SizedBox(height: 10),
          FieldLabel(tr(st.lang, 'bill_paid_now')),
          TextField(
            controller: st.paidNowCtrl,
            keyboardType: TextInputType.number,
            decoration: fieldDecoration(hint: '0').copyWith(
              suffixText: 'Rs',
              suffixStyle: const TextStyle(
                color: AppColors.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
            onChanged: (_) => st.refresh(),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.wash,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.line),
            ),
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    tr(st.lang, 'bill_balance'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      color: AppColors.muted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      rs(balance),
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: AppColors.heading,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Muted(tr(st.lang, 'scan_paid_note'), size: 11.5),
          const SizedBox(height: 14),
          FrostButton(
            isInvoice
                ? tr(st.lang, 'bill_save_invoice')
                : tr(st.lang, 'bill_save'),
            kind: BtnKind.primary,
            block: true,
            icon: Icons.check_circle_outline,
            onPressed: () async {
              if (st.docType != 'bill' && st.docType != 'invoice') {
                st.docType = 'bill';
              }
              final sale = st.saveDoc();
              if (sale != null && context.mounted) {
                await showSavedSheet(context, st, sale);
              }
            },
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FrostButton(
                  'Print',
                  block: true,
                  icon: Icons.print_outlined,
                  onPressed: () async {
                    if (st.docType != 'bill' && st.docType != 'invoice') {
                      st.docType = 'bill';
                    }
                    final sale = st.saveDoc();
                    if (sale == null || !context.mounted) return;
                    final logo = await _loadLogoBill(context);
                    final bytes = await buildBillPdf(
                      sale,
                      logo,
                      profile: st.db.profile, products: st.db.products,
                    );
                    await printPdf(bytes, sale.number);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FrostButton(
                  'PDF',
                  block: true,
                  icon: Icons.picture_as_pdf_outlined,
                  onPressed: () async {
                    if (st.docType != 'bill' && st.docType != 'invoice') {
                      st.docType = 'bill';
                    }
                    final sale = st.saveDoc();
                    if (sale == null || !context.mounted) return;
                    final logo = await _loadLogoBill(context);
                    final bytes = await buildBillPdf(
                      sale,
                      logo,
                      profile: st.db.profile, products: st.db.products,
                    );
                    await sharePdf(bytes, '${sale.number}.pdf');
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FrostButton(
            tr(st.lang, 'scan_clear_items'),
            kind: BtnKind.ghost,
            block: true,
            onPressed: st.clearCart,
          ),
          const SizedBox(height: 12),
          const Divider(color: AppColors.line, height: 1),
          const SizedBox(height: 10),
          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.shield_outlined, size: 17, color: AppColors.muted),
              SizedBox(width: 7),
              Expanded(
                child: Text(
                  'Bill will be saved to Khata and Month Report.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Header ke right side ka date chip (mockup): safed chip, calendar
/// icon + aaj ki tareekh.
class _DateChip extends StatelessWidget {
  const _DateChip();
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

/// Bill | Invoice tabs: safed container, active tab orange gradient
/// pill icon ke saath (mockup).
class _BillTabs extends StatelessWidget {
  final bool isInvoice;
  final String invoiceLabel;
  final ValueChanged<String> onChanged;
  const _BillTabs({
    required this.isInvoice,
    required this.invoiceLabel,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    Widget tab(String value, String label, IconData icon, bool active) {
      return Expanded(
        child: InkWell(
          onTap: () => onChanged(value),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: active
                ? BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(8),
                  )
                : null,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: active ? Colors.white : AppColors.navy2,
                ),
                const SizedBox(width: 7),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: active ? Colors.white : AppColors.heading,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          tab('bill', 'Bill', Icons.receipt_long_outlined, !isInvoice),
          tab('invoice', invoiceLabel, Icons.description_outlined, isInvoice),
        ],
      ),
    );
  }
}

/// Saada add button: safed surface, plain border, orange + icon.
class _DashedAddButton extends StatelessWidget {
  final String label;
  final bool expand;
  final VoidCallback onTap;
  const _DashedAddButton({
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

/// Barcode likhne ka chhota dialog (manual barcode entry).
Future<String?> _askBarcode(BuildContext context, AppState st) async {
  final ctrl = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(
        tr(st.lang, 'bill_manual_barcode'),
        style: oswaldStyle(size: 18),
      ),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        decoration: fieldDecoration(
          hint: tr(st.lang, 'scan_barcode_hint'),
          icon: Icons.qr_code,
        ),
        onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
      ),
      actions: [
        FrostButton(tr(st.lang, 'common_cancel'), small: true, onPressed: () => Navigator.of(ctx).pop()),
        FrostButton(
          tr(st.lang, 'common_confirm'),
          small: true,
          kind: BtnKind.primary,
          onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
        ),
      ],
    ),
  );
}

/// Save ke baad ki sheet: Print / PDF / WhatsApp.
Future<void> showSavedSheet(
  BuildContext context,
  AppState st,
  Sale sale,
) async {
  final title = sale.type == 'bill'
      ? 'Bill'
      : (sale.type == 'invoice' ? 'Invoice' : 'Quotation');
  await showAppModal<void>(
    context,
    Column(
      mainAxisSize: MainAxisSize.min,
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
                Icons.check_circle,
                size: 22,
                color: AppColors.ok,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                trf(st.lang, 'store_sale_saved', {'n': sale.number}),
                style: oswaldStyle(size: 18, weight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          '$title · ${rs(sale.total)}${sale.type != 'quotation' ? ' · Baqaya ${rs(sale.total - sale.paid)}' : ''}',
          style: const TextStyle(color: AppColors.muted),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: FrostButton(
                'Print',
                block: true,
                icon: Icons.print_outlined,
                onPressed: () async {
                  final logo = await _loadLogoBill(context);
                  final bytes = await buildBillPdf(
                    sale,
                    logo,
                    profile: st.db.profile, products: st.db.products,
                  );
                  await printPdf(bytes, sale.number);
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FrostButton(
                'PDF',
                block: true,
                icon: Icons.picture_as_pdf_outlined,
                onPressed: () async {
                  final logo = await _loadLogoBill(context);
                  final bytes = await buildBillPdf(
                    sale,
                    logo,
                    profile: st.db.profile, products: st.db.products,
                  );
                  await sharePdf(bytes, '${sale.number}.pdf');
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        FrostButton(
          tr(st.lang, 'common_send_whatsapp'),
          kind: BtnKind.primary,
          block: true,
          icon: Icons.chat_outlined,
          onPressed: () async {
            final logo = await _loadLogoBill(context);
            final bytes = await buildBillPdf(
              sale,
              logo,
              profile: st.db.profile, products: st.db.products,
            );
            await sharePdf(bytes, '${sale.number}.pdf');
          },
        ),
        const SizedBox(height: 8),
        FrostButton(
          tr(st.lang, 'common_close'),
          block: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    ),
  );
}

Future<Uint8List?> _loadLogoBill(BuildContext context) async {
  try {
    final data = await DefaultAssetBundle.of(context).load('assets/logo.png');
    return data.buffer.asUint8List();
  } catch (_) {
    return null;
  }
}

class _TotalRow extends StatelessWidget {
  final String label;
  final String value;
  const _TotalRow(this.label, this.value);
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 14, color: AppColors.muted),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: AppColors.heading,
            ),
          ),
        ],
      ),
    );
  }
}

/// One bill line: SR | Product | Packaging (selector chips) | Qty
/// (steppers + tap to type) | Rate (tap to edit — badli hui price us
/// customer ka rate ban jati hai) | Amount. Quantity hamesha base
/// units mein rehti hai; packaging/unit badalne se qty reset nahi hoti.
class _CartLine extends StatelessWidget {
  final int index;
  const _CartLine({required this.index});
  @override
  Widget build(BuildContext context) {
    final st = context.read<AppState>();
    final ci = st.cart[index];
    final p = st.findProduct(ci.productId);
    if (p == null) return const SizedBox.shrink();
    final hasBig = p.hasBigUnit;
    final size = p.bigUnitSize;
    final small = p.pieceWord;
    final bigLower = (p.bigUnitName ?? '').toLowerCase();
    final step = ci.useBig && hasBig ? size : 1;
    final unitPrice = st.priceFor(p, override: ci.priceOverride);
    final amount = ci.qtyPieces * unitPrice;

    void changeBy(int deltaBase) {
      ci.qtyPieces += deltaBase;
      if (ci.qtyPieces <= 0) st.cart.removeAt(index);
      st.refresh();
    }

    final highlighted = st.lastAddedCartProductId == ci.productId;

    // Qty stepper: − n + ek saade safed box mein; beech wale
    // number par tap = quantity likho.
    final qtyStepper = Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _QtyBtn(Icons.remove, () => changeBy(-step)),
          Container(width: 1, height: 22, color: AppColors.line),
          InkWell(
            onTap: () => _askQty(context, st, index, ci, p),
            child: Container(
              constraints: const BoxConstraints(minWidth: 52),
              height: 36,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                p.qtyTextFor(ci.qtyPieces, ci.useBig),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.heading,
                ),
              ),
            ),
          ),
          Container(width: 1, height: 22, color: AppColors.line),
          _QtyBtn(Icons.add, () => changeBy(step)),
        ],
      ),
    );

    final rateCell = InkWell(
      onTap: () => _askLinePrice(context, st, index, ci, p),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              rs(unitPrice),
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: ci.priceOverride != null
                    ? AppColors.accent
                    : AppColors.ink,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.edit_outlined,
                  size: 11,
                  color: AppColors.accent,
                ),
                const SizedBox(width: 2),
                Text(
                  tr(st.lang, 'bill_price_change'),
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.accent,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    final deleteBtn = InkWell(
      onTap: () {
        st.cart.removeAt(index);
        st.refresh();
      },
      borderRadius: BorderRadius.circular(8),
      child: const SizedBox(
        width: 36,
        height: 36,
        child: Icon(Icons.delete_outline, size: 20, color: AppColors.muted),
      ),
    );

    // Packaging: selector chips + pencil (price badalne ke liye —
    // rate cell wala hi kaam).
    final packaging = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: _PackagingChips(ci: ci, product: p),
            ),
            const SizedBox(width: 4),
            InkWell(
              onTap: () => _askLinePrice(context, st, index, ci, p),
              borderRadius: BorderRadius.circular(8),
              child: const SizedBox(
                width: 30,
                height: 30,
                child: Icon(
                  Icons.edit_outlined,
                  size: 16,
                  color: AppColors.accent,
                ),
              ),
            ),
          ],
        ),
        if (hasBig) ...[
          const SizedBox(height: 4),
          Muted('1 $bigLower = ${p.oneBigUnitText}', size: 11),
        ],
      ],
    );

    Widget cell(Widget child, {double? width, bool first = false}) {
      final c = Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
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

    final body = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        cell(
          Text(
            '${index + 1}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppColors.heading,
            ),
          ),
          width: 34,
          first: true,
        ),
        cell(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                p.name,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: highlighted ? AppColors.brand3 : AppColors.heading,
                ),
              ),
              const SizedBox(height: 1),
              Muted(
                trf(st.lang, 'scan_stock', {'s': p.stockLabel}),
                size: 11.5,
              ),
              Muted(
                '${rs(unitPrice)} / $small${ci.priceOverride != null ? ' (badli hui price)' : ''}',
                size: 11.5,
              ),
            ],
          ),
        ),
        cell(packaging, width: 184),
        cell(
          Center(
            child: FittedBox(fit: BoxFit.scaleDown, child: qtyStepper),
          ),
          width: 144,
        ),
        cell(
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: rateCell,
          ),
          width: 96,
        ),
        cell(
          Text(
            rs(amount),
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: AppColors.heading,
            ),
          ),
          width: 100,
        ),
        SizedBox(width: 36, child: deleteBtn),
      ],
    );

    return AnimatedContainer(
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: highlighted ? AppColors.newHighlight : Colors.transparent,
        border: const Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: body,
    );
  }
}

/// Packaging selector chips: flavour ki packagings (variants) +
/// big/small unit (Carton/Bucket vs Bottle/Kg). Variant badalne par
/// line usi variant par chali jati hai; quantity base units mein
/// waisi hi rehti hai.
class _PackagingChips extends StatelessWidget {
  final CartItem ci;
  final Product product;
  const _PackagingChips({required this.ci, required this.product});
  @override
  Widget build(BuildContext context) {
    final st = context.read<AppState>();
    final p = product;
    final group = st.fillingGroupFor(p);
    final chips = <Widget>[];
    if (group != null && group.hasMultipleVariants) {
      for (final v in group.variants) {
        chips.add(
          FrostChip(
            label: v.packagingShort,
            selected: v.id == p.id,
            onTap: () {
              if (v.id == p.id) return;
              ci.productId = v.id;
              ci.priceOverride = null;
              if (!v.hasBigUnit) ci.useBig = false;
              st.applyCustomerRates();
              st.refresh();
            },
          ),
        );
      }
    }
    if (p.hasBigUnit) {
      final bigLower = (p.bigUnitName ?? '').toLowerCase();
      chips.add(
        FrostChip(
          label: p.isFilling ? p.bigUnitLabel : _cap(bigLower),
          selected: ci.useBig,
          onTap: () {
            ci.useBig = true;
            st.refresh();
          },
        ),
      );
      chips.add(
        FrostChip(
          label: p.isFilling ? p.smallUnitLabel : _cap(p.pieceWord),
          selected: !ci.useBig,
          onTap: () {
            ci.useBig = false;
            st.refresh();
          },
        ),
      );
    }
    if (chips.isEmpty) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            p.packagingLabel,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(width: 4),
          const Icon(
            Icons.keyboard_arrow_down,
            size: 16,
            color: AppColors.muted,
          ),
        ],
      );
    }
    return Wrap(spacing: 6, runSpacing: 6, children: chips);
  }
}

String _cap(String w) =>
    w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}';

/// Type the quantity instead of tapping + many times. In big-unit mode the
/// typed number sets the big units and the small-unit remainder is kept
/// (e.g. 13 bottles -> type 2 cartons -> 2 carton + 1 bottle = 25).
/// 0 removes the line.
Future<void> _askQty(
  BuildContext context,
  AppState st,
  int index,
  CartItem ci,
  Product p,
) async {
  final hasBig = p.hasBigUnit;
  final useBig = ci.useBig && hasBig;
  final size = p.bigUnitSize;
  final current = useBig ? ci.qtyPieces ~/ size : ci.qtyPieces;
  final unitLabel = useBig ? (p.bigUnitName ?? '') : p.pieceWord;
  final ctrl = TextEditingController(text: '$current');
  final result = await showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Quantity — $unitLabel', style: oswaldStyle(size: 18)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: ctrl,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: fieldDecoration(hint: tr(st.lang, 'scan_qty_hint')),
          ),
          const SizedBox(height: 8),
          Text(
            trf(st.lang, 'scan_cart_total', {
              'q': p.stockTextFor(ci.qtyPieces),
            }),
            style: const TextStyle(color: AppColors.muted, fontSize: 13),
          ),
        ],
      ),
      actions: [
        FrostButton(tr(st.lang, 'common_cancel'), small: true, onPressed: () => Navigator.of(ctx).pop()),
        FrostButton(
          tr(st.lang, 'common_save'),
          small: true,
          kind: BtnKind.primary,
          onPressed: () =>
              Navigator.of(ctx).pop(int.tryParse(ctrl.text.trim()) ?? -1),
        ),
      ],
    ),
  );
  if (result == null || result < 0) return;
  final rem = useBig ? ci.qtyPieces % size : 0;
  final next = useBig ? result * size + rem : result;
  if (next <= 0) {
    if (index >= 0 && index < st.cart.length && identical(st.cart[index], ci)) {
      st.cart.removeAt(index);
    } else {
      st.cart.remove(ci);
    }
  } else {
    ci.qtyPieces = next;
  }
  st.refresh();
}

/// Bill line ki unit price badlo — sirf is bill ke liye. Khali chhodo
/// to product ki price wapas lag jati hai. Save par ye price us
/// customer ka rate ban jati hai (Answer C).
Future<void> _askLinePrice(
  BuildContext context,
  AppState st,
  int index,
  CartItem ci,
  Product p,
) async {
  final ctrl = TextEditingController(
    text: ci.priceOverride == null ? '' : '${ci.priceOverride!.toInt()}',
  );
  final result = await showDialog<double?>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Price — ${p.name}', style: oswaldStyle(size: 18)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            trf(st.lang, 'scan_price', {'p': rs(p.price)}),
            style: const TextStyle(color: AppColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: ctrl,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: fieldDecoration(hint: 'Nayi price (Rs)…'),
          ),
          const SizedBox(height: 8),
          Text(
            tr(st.lang, 'scan_price_empty'),
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
        ],
      ),
      actions: [
        FrostButton(tr(st.lang, 'common_cancel'), small: true, onPressed: () => Navigator.of(ctx).pop(null)),
        FrostButton(
          tr(st.lang, 'common_save'),
          small: true,
          kind: BtnKind.primary,
          onPressed: () {
            final t = ctrl.text.trim();
            Navigator.of(
              ctx,
            ).pop(t.isEmpty ? -1.0 : (double.tryParse(t) ?? -2.0));
          },
        ),
      ],
    ),
  );
  if (result == null || result < -1) return;
  if (index < 0 || index >= st.cart.length || !identical(st.cart[index], ci)) {
    return;
  }
  if (result == -1) {
    ci.priceOverride = null; // reset — product price
  } else {
    ci.priceOverride = result;
  }
  st.refresh();
}

class _QtyBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _QtyBtn(this.icon, this.onTap);
  @override
  Widget build(BuildContext context) {
    return GlassIconButton(icon, onTap: onTap);
  }
}

class _BillSearchResults extends StatelessWidget {
  final ValueChanged<Product> onPick;
  const _BillSearchResults({required this.onPick});
  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final q = st.billSearchCtrl.text.trim().toLowerCase();
    if (q.length < 2) return const SizedBox.shrink();
    final hits = st.db.products
        .where((p) => p.name.toLowerCase().contains(q) || p.barcode.contains(q))
        .take(6)
        .toList();
    if (hits.isEmpty) return const SizedBox.shrink();
    // Grouped: ek flavour = ek row, packaging selector ke saath.
    // Row par tap selected packaging ki variant add karta hai.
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
            onTap: () => onPick(p),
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
                              trf(st.lang, 'scan_stock', {'s': p.stockLabel}),
                              size: 12,
                            ),
                          ],
                        ),
                      ),
                      Text(
                        rs(p.price),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.heading,
                        ),
                      ),
                      const SizedBox(width: 8),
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
}
