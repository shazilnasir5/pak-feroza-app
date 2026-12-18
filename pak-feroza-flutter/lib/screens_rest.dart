// Sales, Khata, Expenses, Report screens — build #11 (Clean Light).
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../helpers.dart';
import '../lang.dart';
import '../models.dart';
import '../pdf_docs.dart';
import '../store.dart';
import '../theme.dart';
import 'pf_letterhead.dart';
import 'security.dart';
import 'xlsx.dart';

Future<Uint8List?> _loadLogo(BuildContext context) async {
  try {
    final data = await DefaultAssetBundle.of(context).load('assets/logo.png');
    return data.buffer.asUint8List();
  } catch (_) {
    return null;
  }
}

bool _isWide(BuildContext context) => MediaQuery.of(context).size.width >= 900;

String _ds(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String _numText(double v) =>
    v == v.roundToDouble() ? '${v.toInt()}' : v.toStringAsFixed(2);

String _shiftMonth(String m, int delta) {
  final parts = m.split('-');
  final y = int.tryParse(parts[0]) ?? DateTime.now().year;
  final mo = parts.length > 1 ? (int.tryParse(parts[1]) ?? 1) : 1;
  return monthStr(DateTime(y, mo + delta));
}

/// Mahina chunne wala modal (Report + Expenses dono ke liye).
Future<void> _pickMonthModal(
  BuildContext context,
  String current,
  ValueChanged<String> onPick,
) async {
  final parts = current.split('-');
  var year = int.tryParse(parts[0]) ?? DateTime.now().year;
  var month = parts.length > 1
      ? (int.tryParse(parts[1]) ?? DateTime.now().month)
      : DateTime.now().month;
  const months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  final years = List<int>.generate(7, (i) => DateTime.now().year - 3 + i);
  await showAppModal<void>(
    context,
    StatefulBuilder(
      builder: (ctx, setM) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(trc('report_pick_month'), style: oswaldStyle(size: 18)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: month,
                  decoration: fieldDecoration(),
                  dropdownColor: Colors.white.withValues(alpha: 0.97),
                  borderRadius: BorderRadius.circular(14),
                  items: List.generate(
                    12,
                    (i) =>
                        DropdownMenuItem(value: i + 1, child: Text(months[i])),
                  ),
                  onChanged: (v) => setM(() => month = v ?? month),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: year,
                  decoration: fieldDecoration(),
                  dropdownColor: Colors.white.withValues(alpha: 0.97),
                  borderRadius: BorderRadius.circular(14),
                  items: years
                      .map((y) => DropdownMenuItem(value: y, child: Text('$y')))
                      .toList(),
                  onChanged: (v) => setM(() => year = v ?? year),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          FrostButton(
            trc('common_done'),
            kind: BtnKind.primary,
            block: true,
            onPressed: () {
              onPick('$year-${month.toString().padLeft(2, '0')}');
              Navigator.of(ctx).pop();
            },
          ),
        ],
      ),
    ),
  );
}

/// Mahina selector patti: ‹  December 2026  › — frosted chip,
/// tap par picker khulta hai.
class _MonthSelector extends StatelessWidget {
  final String month;
  final ValueChanged<String> onChanged;
  const _MonthSelector({required this.month, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    Widget arrow(IconData icon, int delta) =>
        GlassIconButton(icon, onTap: () => onChanged(_shiftMonth(month, delta)));
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        arrow(Icons.chevron_left, -1),
        const SizedBox(width: 6),
        Flexible(
          child: InkWell(
            onTap: () => _pickMonthModal(context, month, onChanged),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.line),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.calendar_month,
                    size: 18,
                    color: AppColors.navy,
                  ),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      monthLabel(month),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.heading,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.keyboard_arrow_down,
                    size: 17,
                    color: AppColors.muted,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        arrow(Icons.chevron_right, 1),
      ],
    );
  }
}

/// Tareekh chunne wala field (forms ke liye).
class _DateField extends StatelessWidget {
  final String label;
  final DateTime date;
  final ValueChanged<DateTime> onChanged;
  const _DateField({
    required this.label,
    required this.date,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(label),
        InkWell(
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: date,
              firstDate: DateTime(2020),
              lastDate: DateTime(2100),
            );
            if (picked != null) onChanged(picked);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.wash,
              border: Border.all(color: const Color(0xFFDCE7F4)),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.calendar_month,
                  size: 18,
                  color: AppColors.muted,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    fmtDate(_ds(date)),
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Sale type ka pastel chip (spec): Bill neela, Invoice orange,
/// Quotation hara.
class _TypeChip extends StatelessWidget {
  final String type;
  const _TypeChip(this.type);

  @override
  Widget build(BuildContext context) {
    return switch (type) {
      'invoice' => const Pill.orange('Invoice'),
      'quotation' => const Pill.green('Quotation'),
      _ => const Pill.blue('Bill'),
    };
  }
}

/// Table ki SR cell: saada centered number (koi chip nahi).
Widget _srChip(String t) => Text(
  t,
  textAlign: TextAlign.center,
  style: const TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: AppColors.heading,
  ),
);

/// Saada square icon button (table actions: edit / delete / more).
Widget _iconBtn(IconData icon, VoidCallback onTap, {String? tooltip}) =>
    GlassIconButton(icon, onTap: onTap, tooltip: tooltip);

/// Cash / Online — saada text (table cell mein chip nahi).
Widget _channelChip(String channel) => Text(
  channel.isEmpty ? '—' : channel,
  maxLines: 1,
  overflow: TextOverflow.ellipsis,
  style: const TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: AppColors.ink,
  ),
);

/// Saada icon box (stat/panel rows ke liye): safed, plain border.
String? _pctText(double cur, double prev) {
  if (prev <= 0) return null;
  final pct = ((cur - prev) / prev * 100).round();
  return '${pct >= 0 ? '+' : ''}$pct%';
}

/// Bar chart (spec style): navy bars, sab se bara orange, us ke upar
/// value chip jo column se chaura ho sakta hai (wrap nahi hota).
class _SpecBars extends StatelessWidget {
  final List<double> values;
  final double height;
  final List<String>? labels;
  const _SpecBars({required this.values, this.height = 120, this.labels});

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) return SizedBox(height: height);
    var maxV = 0.0;
    var maxI = 0;
    for (var i = 0; i < values.length; i++) {
      if (values[i] > maxV) {
        maxV = values[i];
        maxI = i;
      }
    }
    String fmt(double v) => 'Rs ${compactRs(v)}';
    final chartH = height - (labels != null ? 22 : 0);
    const chipZone = 30.0;
    return SizedBox(
      height: height,
      child: Column(
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < values.length; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          SizedBox(
                            height: chipZone,
                            child: i == maxI && maxV > 0
                                ? OverflowBox(
                                    maxWidth: 110,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.wash,
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: AppColors.line),
                                      ),
                                      child: Text(
                                        fmt(maxV),
                                        maxLines: 1,
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.accent,
                                        ),
                                      ),
                                    ),
                                  )
                                : null,
                          ),
                          Container(
                            height: maxV <= 0
                                ? 4
                                : (4 +
                                      (chartH - chipZone - 6) *
                                          (values[i] / maxV)),
                            decoration: BoxDecoration(
                              color: i == maxI && maxV > 0
                                  ? AppColors.accent
                                  : AppColors.navy,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (labels != null)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Row(
                children: [
                  for (var i = 0; i < values.length; i++)
                    Expanded(
                      child: Text(
                        i < labels!.length ? labels![i] : '',
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Pichle 7 din ke dinon ke naam (Mon, Tue…) — weekly chart ke neeche.
/// Sales: upar customer tabs (har tab par record count), All / Bills /
/// Invoices / Quotations filter, upar chhoti summary patti (mahine
/// ki sales + counts + diye), neeche records table poori width par
/// (SR | Date | Customer | Type | Invoice No. | Items | Total |
/// Paid | Balance). Row par tap karne se poori detail aur actions
/// (WhatsApp, Print, Edit, Delete) khulte hain.
class SalesScreen extends StatefulWidget {
  const SalesScreen({super.key});
  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  int _tab = 0; // 0 = Sab, 1.. = customers
  String _kind = 'all'; // all | bill | invoice | quotation
  late final TextEditingController _searchCtrl;

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController(
      text: context.read<AppState>().salesQuery,
    );
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _belongsTo(Sale s, Customer c) =>
      s.customerId == c.id ||
      (s.customerId.isEmpty &&
          s.customerName.toLowerCase() == c.name.toLowerCase());

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final customers = st.db.customers;
    if (_tab > customers.length) _tab = 0;
    final q = st.salesQuery.trim().toLowerCase();
    bool matchesQuery(Sale s) =>
        q.isEmpty ||
        s.number.toLowerCase().contains(q) ||
        s.customerName.toLowerCase().contains(q) ||
        s.items.any((it) => it.name.toLowerCase().contains(q)) ||
        s.date.contains(q) ||
        fmtDate(s.date).contains(q);
    final Customer? cust = _tab == 0 ? null : customers[_tab - 1];
    final list = st.db.sales.where((s) {
      if (!matchesQuery(s)) return false;
      if (_kind != 'all' && s.type != _kind) return false;
      if (cust == null) return true;
      return _belongsTo(s, cust);
    }).toList();

    // Is mahine ki summary.
    final month = monthStr(DateTime.now());
    var monthTotal = 0.0, monthPaid = 0.0;
    var billsN = 0, invoicesN = 0, quotsN = 0;
    for (final s in st.db.sales) {
      if (!s.date.startsWith(month)) continue;
      if (s.type == 'quotation') {
        quotsN++;
      } else {
        monthTotal += s.total;
        monthPaid += s.paid;
        if (s.type == 'invoice') {
          invoicesN++;
        } else {
          billsN++;
        }
      }
    }

    final summary = SummaryStrip(
      items: [
        (label: tr(st.lang, 'sales_month'), value: rs(monthTotal), color: null),
        (label: 'Bills', value: '$billsN', color: null),
        (label: tr(st.lang, 'sales_invoices'), value: '$invoicesN', color: null),
        (label: tr(st.lang, 'sales_quotations'), value: '$quotsN', color: null),
        (label: tr(st.lang, 'khata_diye'), value: rs(monthPaid), color: AppColors.ok),
      ],
    );
    final records = list.isEmpty
        ? AppCard(
            child: EmptyState(
              icon: Icons.receipt_long,
              title: st.salesQuery.trim().isEmpty
                  ? (cust == null
                        ? tr(st.lang, 'sale_none')
                        : tr(st.lang, 'sales_customer_none'))
                  : tr(st.lang, 'sale_search_none'),
              actionLabel: st.salesQuery.trim().isEmpty ? 'New Sale' : null,
              onAction: st.salesQuery.trim().isEmpty
                  ? () => st.setTab(AppState.tabBill)
                  : null,
            ),
          )
        : _SalesTable(
            list: list,
            onTap: (s) => _showSaleActions(context, st, s),
          );

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 110),
      children: [
        ScreenHeader(
          title: 'Sales',
          subtitle: monthLabel(month),
          actions: [
            FrostButton(
              tr(st.lang, 'prod_export_excel'),
              small: true,
              icon: Icons.table_view_outlined,
              onPressed: () => _exportSalesExcel(st, list, cust),
            ),
            FrostButton(
              'New Sale',
              kind: BtnKind.primary,
              small: true,
              icon: Icons.add,
              onPressed: () => st.setTab(AppState.tabBill),
            ),
          ],
        ),
        SearchField(
          controller: _searchCtrl,
          hint: tr(st.lang, 'sale_search_hint'),
          onChanged: (v) {
            st.salesQuery = v;
            st.refresh();
          },
        ),
        const SizedBox(height: 12),
        ChromeTabs(
          labels: [
            tr(st.lang, 'sales_all'),
            for (final c in customers)
              '${c.name} · ${st.db.sales.where((s) => _belongsTo(s, c)).length}',
          ],
          selected: _tab,
          onSelect: (i) => setState(() => _tab = i),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            FrostChip(
              label: tr(st.lang, 'common_all'),
              selected: _kind == 'all',
              onTap: () => setState(() {
                _kind = 'all';
                st.salesFilter = 'all';
              }),
            ),
            FrostChip(
              label: 'Bills',
              selected: _kind == 'bill',
              onTap: () => setState(() {
                _kind = 'bill';
                st.salesFilter = 'bill';
              }),
            ),
            FrostChip(
              label: tr(st.lang, 'sales_invoices'),
              selected: _kind == 'invoice',
              onTap: () => setState(() {
                _kind = 'invoice';
                st.salesFilter = 'invoice';
              }),
            ),
            FrostChip(
              label: tr(st.lang, 'sales_quotations'),
              selected: _kind == 'quotation',
              onTap: () => setState(() {
                _kind = 'quotation';
                st.salesFilter = 'quotation';
              }),
            ),
          ],
        ),
        const SizedBox(height: 12),
        summary,
        records,
      ],
    );
  }

  /// Sales records Excel (F3): jo table dikh raha hai wahi export
  /// hota hai (customer tab + kind chip + search filter).
  Future<void> _exportSalesExcel(
      AppState st, List<Sale> list, Customer? cust) async {
    var tot = 0.0, paid = 0.0;
    for (final s in list) {
      if (s.type == 'quotation') continue;
      tot += s.total;
      paid += s.paid;
    }
    String typeLabel(Sale s) => s.type == 'invoice'
        ? 'Invoice'
        : (s.type == 'quotation' ? 'Quotation' : 'Bill');
    final bytes = buildTableXlsx(
      sheetName: 'Sales',
      titleLines: [
        '${st.db.profile.shortName} — Sales',
        cust == null ? 'Sab Customers' : 'Customer: ${cust.name}',
        'Date: ${fmtDate(todayStr())}',
      ],
      headers: const [
        'SR',
        'Date',
        'Customer',
        'Type',
        'Invoice No.',
        'Items',
        'Total (Rs)',
        'Paid (Rs)',
        'Balance (Rs)',
      ],
      rows: [
        for (var i = 0; i < list.length; i++)
          [
            i + 1,
            fmtDate(list[i].date),
            list[i].customerName,
            typeLabel(list[i]),
            list[i].number,
            list[i].items.length,
            list[i].total,
            list[i].type == 'quotation' ? null : list[i].paid,
            list[i].type == 'quotation' ? null : list[i].total - list[i].paid,
          ],
      ],
      summaryRows: [
        ['Records', list.length],
        ['Total (Rs)', tot],
        ['Paid (Rs)', paid],
        ['Balance (Rs)', tot - paid],
      ],
      colWidths: const [7, 13, 24, 12, 14, 9, 14, 14, 14],
    );
    await shareFile(bytes, 'Pak-Feroza-Sales.xlsx',
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
  }

  Future<void> _showSaleActions(
    BuildContext context,
    AppState st,
    Sale sale,
  ) async {
    await showAppModal<void>(
      context,
      // watch: delivery chip waghera tap par card yahin update ho.
      Builder(
        builder: (ctx) {
          ctx.watch<AppState>();
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [_SaleCard(sale: sale)],
          );
        },
      ),
    );
  }
}

/// Sales records table — laptop aur mobile dono par wahi columns:
/// SR | Date | Customer | Type | Invoice No. | Items | Total |
/// Paid | Balance. Mobile par table horizontally scroll hoti hai,
/// header hamesha nazar aata hai.
class _SalesTable extends StatelessWidget {
  final List<Sale> list;
  final ValueChanged<Sale> onTap;
  const _SalesTable({required this.list, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final st = context.read<AppState>();
    var totSum = 0.0, paidSum = 0.0, balSum = 0.0;
    for (final s in list) {
      if (s.type == 'quotation') continue;
      totSum += s.total;
      paidSum += s.paid;
      balSum += s.total - s.paid;
    }
    final onlyQuots = list.every((s) => s.type == 'quotation');
    if (onlyQuots) {
      totSum = list.fold(0.0, (sum, s) => sum + s.total);
    }

    Widget cell(Widget child, {double? width, bool first = false}) {
      final c = Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        decoration: BoxDecoration(
          border: first
              ? null
              : const Border(left: BorderSide(color: AppColors.line)),
        ),
        child: child,
      );
      return width == null ? Expanded(child: c) : SizedBox(width: width, child: c);
    }

    Widget head(String t, {TextAlign align = TextAlign.left}) => Text(
      t,
      textAlign: align,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: AppColors.heading,
      ),
    );
    Widget txt(
      String t, {
      TextAlign align = TextAlign.left,
      bool bold = false,
      Color? color,
    }) => Text(
      t,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: align,
      style: TextStyle(
        fontSize: 13.5,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
        color: color ?? AppColors.ink,
      ),
    );
    String typeLabel(String type) => switch (type) {
      'invoice' => 'Invoice',
      'quotation' => 'Quotation',
      _ => 'Bill',
    };

    return LayoutBuilder(
      builder: (ctx, constraints) {
        final w = constraints.maxWidth < 700 ? 700.0 : constraints.maxWidth;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: w,
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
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
                      color: AppColors.tableHead,
                      border: Border(
                        bottom: BorderSide(color: AppColors.line),
                      ),
                    ),
                    child: Row(
                      children: [
                        cell(head(tr(st.lang, 'tbl_serial'), align: TextAlign.center), width: 30, first: true),
                        cell(head(tr(st.lang, 'tbl_date')), width: 86),
                        cell(head(tr(st.lang, 'common_customer_name'))),
                        cell(head('Type'), width: 70),
                        cell(head('Invoice No.'), width: 94),
                        cell(head('Items', align: TextAlign.center), width: 50),
                        cell(head(tr(st.lang, 'tbl_total'), align: TextAlign.right), width: 82),
                        cell(head(tr(st.lang, 'khata_diye'), align: TextAlign.right), width: 82),
                        cell(head(tr(st.lang, 'tbl_balance'), align: TextAlign.right), width: 82),
                        const SizedBox(width: 34),
                      ],
                    ),
                  ),
                  for (var r = 0; r < list.length; r++)
                    InkWell(
                      onTap: () => onTap(list[r]),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border(
                            top: BorderSide(
                              color: r == 0
                                  ? Colors.transparent
                                  : AppColors.line,
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            cell(_srChip('${r + 1}'), width: 30, first: true),
                            cell(txt(fmtDate(list[r].date)), width: 86),
                            cell(
                              txt(
                                list[r].customerName.isEmpty
                                    ? 'Cash customer'
                                    : list[r].customerName,
                                bold: true,
                                color: AppColors.heading,
                              ),
                            ),
                            cell(txt(typeLabel(list[r].type)), width: 70),
                            cell(txt(list[r].number, bold: true), width: 94),
                            cell(
                              txt('${list[r].items.length}', align: TextAlign.center),
                              width: 50,
                            ),
                            cell(
                              txt(rs(list[r].total), align: TextAlign.right, bold: true, color: AppColors.heading),
                              width: 82,
                            ),
                            cell(
                              txt(list[r].type == 'quotation' ? '—' : rs(list[r].paid), align: TextAlign.right),
                              width: 82,
                            ),
                            cell(
                              list[r].type == 'quotation'
                                  ? txt('—', align: TextAlign.right)
                                  : (list[r].total - list[r].paid) > 0
                                  ? txt(rs(list[r].total - list[r].paid), align: TextAlign.right, bold: true, color: AppColors.accent)
                                  : txt('${rs(0)} ✓', align: TextAlign.right, bold: true, color: AppColors.ok),
                              width: 82,
                            ),
                            SizedBox(
                              width: 34,
                              child: Center(
                                child: _iconBtn(
                                  Icons.more_horiz,
                                  () => onTap(list[r]),
                                  tooltip: list[r].number,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  Container(
                    decoration: const BoxDecoration(
                      color: AppColors.tableHead,
                      border: Border(
                        top: BorderSide(color: AppColors.line, width: 1.2),
                      ),
                    ),
                    child: Row(
                      children: [
                        cell(txt(''), width: 30, first: true),
                        cell(txt(''), width: 86),
                        cell(txt(tr(st.lang, 'tbl_total'), bold: true, color: AppColors.heading)),
                        cell(txt(''), width: 70),
                        cell(txt(''), width: 94),
                        cell(txt(''), width: 50),
                        cell(txt(rs(totSum), align: TextAlign.right, bold: true, color: AppColors.heading), width: 82),
                        cell(txt(onlyQuots ? '—' : rs(paidSum), align: TextAlign.right, bold: true, color: AppColors.heading), width: 82),
                        cell(txt(onlyQuots ? '—' : rs(balSum), align: TextAlign.right, bold: true, color: AppColors.heading), width: 82),
                        const SizedBox(width: 34),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SaleCard extends StatelessWidget {
  final Sale sale;
  const _SaleCard({required this.sale});
  @override
  Widget build(BuildContext context) {
    final st = context.read<AppState>();
    final due = sale.total - sale.paid;
    Widget hCell(String t, {double? width, TextAlign align = TextAlign.left, bool first = false}) {
      final c = Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
        decoration: BoxDecoration(
          border: first ? null : const Border(left: BorderSide(color: AppColors.line)),
        ),
        child: Text(t,
            textAlign: align,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.heading)),
      );
      return width == null ? Expanded(child: c) : SizedBox(width: width, child: c);
    }

    Widget dCell(String t, {double? width, TextAlign align = TextAlign.left, bool bold = false, bool first = false}) {
      final c = Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
        decoration: BoxDecoration(
          border: first ? null : const Border(left: BorderSide(color: AppColors.line)),
        ),
        child: Text(t,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: align,
            style: TextStyle(
                fontSize: 12.5,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                color: bold ? AppColors.heading : AppColors.ink)),
      );
      return width == null ? Expanded(child: c) : SizedBox(width: width, child: c);
    }
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            sale.number,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 6),
                        _TypeChip(sale.type),
                      ],
                    ),
                    Muted(
                      '${fmtDate(sale.date)} · ${sale.customerName.isNotEmpty ? sale.customerName : 'Cash customer'}',
                      size: 12,
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    rs(sale.total),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  if (sale.type != 'quotation')
                    Text(
                      due > 0
                          ? trf(st.lang, 'sale_due', {'d': rs(due)})
                          : tr(st.lang, 'sale_fully_paid'),
                      style: TextStyle(
                        fontSize: 13,
                        color: due > 0 ? AppColors.bad : AppColors.ok,
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (ctx, constraints) {
              final w = constraints.maxWidth < 360 ? 360.0 : constraints.maxWidth;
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
                              color: AppColors.tableHead,
                              border: Border(bottom: BorderSide(color: AppColors.line)),
                            ),
                            child: Row(children: [
                              hCell(tr(st.lang, 'tbl_serial'), width: 30, align: TextAlign.center, first: true),
                              hCell('Product'),
                              hCell('Qty', width: 44, align: TextAlign.center),
                              hCell('Rate', width: 72, align: TextAlign.right),
                              hCell(tr(st.lang, 'tbl_amount'), width: 84, align: TextAlign.right),
                            ]),
                          ),
                          for (var i = 0; i < sale.items.length; i++)
                            Container(
                              decoration: BoxDecoration(
                                border: Border(
                                    top: BorderSide(
                                        color: i == 0 ? Colors.transparent : AppColors.line)),
                              ),
                              child: Row(children: [
                                dCell('${i + 1}', width: 30, align: TextAlign.center, first: true),
                                dCell(sale.items[i].name, bold: true),
                                dCell('${sale.items[i].qtyPieces}', width: 44, align: TextAlign.center),
                                dCell(rs(sale.items[i].price), width: 72, align: TextAlign.right),
                                dCell(rs(sale.items[i].qtyPieces * sale.items[i].price),
                                    width: 84, align: TextAlign.right, bold: true),
                              ]),
                            ),
                          Container(
                            decoration: const BoxDecoration(
                              color: AppColors.tableHead,
                              border: Border(top: BorderSide(color: AppColors.line, width: 1.2)),
                            ),
                            child: Row(children: [
                              dCell('', width: 30, first: true),
                              dCell(tr(st.lang, 'tbl_total'), bold: true),
                              dCell('', width: 44),
                              dCell('', width: 72),
                              dCell(rs(sale.total), width: 84, align: TextAlign.right, bold: true),
                            ]),
                          ),
                        ],
                      ),
                    ),
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              // Delivery chip aik tight Expanded mein: chip ki box hamesha
              // baqi jagah leti hai, is liye Pending ↔ Delivered par
              // WhatsApp/Print/⋮ buttons apni jagah se ek pixel bhi nahi
              // hilte.
              Expanded(
                child: sale.type != 'quotation'
                    ? Align(
                        alignment: Alignment.centerLeft,
                        child: InkWell(
                          onTap: () => st.toggleDelivery(sale),
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              border: Border.all(color: AppColors.line),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              sale.delivery == 'delivered'
                                  ? '✓ Delivered'
                                  : tr(st.lang, 'sale_delivery_pending'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: sale.delivery == 'delivered'
                                    ? AppColors.ok
                                    : AppColors.accent,
                              ),
                            ),
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              FrostButton(
                'WhatsApp',
                small: true,
                onPressed: () async {
                  final logo = await _loadLogo(context);
                  final bytes = await buildBillPdf(
                    sale,
                    logo,
                    profile: st.db.profile, products: st.db.products,
                  );
                  await sharePdf(bytes, '${sale.number}.pdf');
                },
              ),
              const SizedBox(width: 6),
              FrostButton(
                'Print',
                small: true,
                onPressed: () async {
                  final logo = await _loadLogo(context);
                  final bytes = await buildBillPdf(
                    sale,
                    logo,
                    profile: st.db.profile, products: st.db.products,
                  );
                  await sharePdf(bytes, '${sale.number}.pdf');
                },
              ),
              const SizedBox(width: 6),
              // Baaki actions (Detail/Edit, Dobara banao, Delete) frosted
              // ⋮ menu mein — card par sirf Print + WhatsApp inline.
              PopupMenuButton<String>(
                icon: GlassSurface(
                  radius: 12,
                  fill: const [Color(0xD9FFFFFF), Color(0xB3FFFFFF)],
                  borderColor: const Color(0xCCFFFFFF),
                  blur: 0,
                  shadowColor: const Color(0x140A2A5E),
                  child: const SizedBox(
                    width: 36,
                    height: 36,
                    child: Icon(Icons.more_vert, size: 19, color: AppColors.ink2),
                  ),
                ),
                tooltip: 'More options',
                onSelected: (v) async {
                  if (v == 'detail') {
                    showSaleDetailModal(context, st, sale);
                  } else if (v == 'repeat') {
                    st.repeatBill(sale);
                    st.setTab(AppState.tabBill);
                    showToast(
                      trf(st.lang, 'sale_repeat_done', {'n': sale.number}),
                    );
                  } else if (v == 'delete') {
                    final ok = await confirmDeleteWithCode(
                      context,
                      st,
                      title: trf(st.lang, 'sale_delete_title', {
                        't': sale.type,
                      }),
                      body: trf(st.lang, 'sale_delete_body', {
                        'n': sale.number,
                      }),
                    );
                    if (ok) st.deleteSale(sale);
                  }
                },
                itemBuilder: (ctx) => [
                  const PopupMenuItem(
                    value: 'detail',
                    child: Text('Detail / Edit'),
                  ),
                  if (sale.type != 'quotation')
                    PopupMenuItem(
                      value: 'repeat',
                      child: Text(tr(st.lang, 'sale_repeat')),
                    ),
                  const PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Bill/invoice ki detail: naam, phone, paid aur delivery edit karo;
/// items wapas (return) karo — stock wapas, total aur khata theek.
Future<void> showSaleDetailModal(
  BuildContext context,
  AppState st,
  Sale sale,
) async {
  final nameCtrl = TextEditingController(text: sale.customerName);
  final phoneCtrl = TextEditingController(text: sale.customerPhone);
  final paidCtrl = TextEditingController(text: '${sale.paid.toInt()}');
  var delivery = sale.delivery;
  final isQuotation = sale.type == 'quotation';
  // Har item ki qty aur price yahin badli ja sakti hai — save par
  // stock, total aur khata khud theek ho jate hain (editSale).
  final qtyCtrls = <String, TextEditingController>{
    for (final it in sale.items)
      it.productId: TextEditingController(text: '${it.qtyPieces}'),
  };
  final priceCtrls = <String, TextEditingController>{
    for (final it in sale.items)
      it.productId: TextEditingController(
        text: it.price == it.price.roundToDouble()
            ? '${it.price.toInt()}'
            : '${it.price}',
      ),
  };
  await showAppModal<void>(
    context,
    StatefulBuilder(
      builder: (ctx, setM) {
        var newTotal = 0.0;
        for (final it in sale.items) {
          newTotal +=
              (int.tryParse(qtyCtrls[it.productId]?.text ?? '') ?? 0) *
              (double.tryParse(priceCtrls[it.productId]?.text ?? '') ?? 0);
        }
        newTotal -= sale.discount;
        if (newTotal < 0) newTotal = 0;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${sale.number} — detail', style: oswaldStyle(size: 18)),
            const SizedBox(height: 4),
            Muted(
              trf(st.lang, 'sale_detail_line', {
                'b': rs(sale.total - sale.paid),
                'd': fmtDate(sale.date),
                't': rs(sale.total),
              }),
              size: 12,
            ),
            const SizedBox(height: 12),
            FieldLabel(tr(st.lang, 'common_customer_name')),
            TextField(controller: nameCtrl, decoration: fieldDecoration()),
            const SizedBox(height: 10),
            const FieldLabel('Mobile number'),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: fieldDecoration(),
            ),
            if (!isQuotation) ...[
              const SizedBox(height: 10),
              FieldLabel(tr(st.lang, 'sale_paid_now')),
              TextField(
                controller: paidCtrl,
                keyboardType: TextInputType.number,
                decoration: fieldDecoration(),
              ),
              const SizedBox(height: 10),
              const FieldLabel('Delivery status'),
              SegControl<String>(
                options: const [
                  ('pending', 'Pending'),
                  ('delivered', 'Delivered'),
                ],
                value: delivery,
                onChanged: (v) => setM(() => delivery = v),
              ),
            ],
            const SizedBox(height: 14),
            Text(
              tr(st.lang, 'sale_items_edit'),
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            Muted(tr(st.lang, 'sale_return_note'), size: 12),
            const SizedBox(height: 6),
            for (final it in sale.items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        it.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    SizedBox(
                      width: 72,
                      child: TextField(
                        controller: qtyCtrls[it.productId],
                        keyboardType: TextInputType.number,
                        decoration: fieldDecoration(
                          hint: tr(st.lang, 'tbl_qty'),
                        ),
                        onChanged: (_) => setM(() {}),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Text('×'),
                    const SizedBox(width: 6),
                    SizedBox(
                      width: 96,
                      child: TextField(
                        controller: priceCtrls[it.productId],
                        keyboardType: TextInputType.number,
                        decoration: fieldDecoration(
                          hint: tr(st.lang, 'tbl_rate'),
                        ),
                        onChanged: (_) => setM(() {}),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Text(
              '${tr(st.lang, 'tbl_total')}: ${rs(newTotal)}',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: FrostButton(
                    tr(st.lang, 'common_save'),
                    kind: BtnKind.primary,
                    onPressed: () {
                      final items = <String, (int, double)>{
                        for (final it in sale.items)
                          it.productId: (
                            int.tryParse(qtyCtrls[it.productId]?.text ?? '') ??
                                it.qtyPieces,
                            double.tryParse(
                                  priceCtrls[it.productId]?.text ?? '',
                                ) ??
                                it.price,
                          ),
                      };
                      final err = st.editSale(
                        sale,
                        name: nameCtrl.text,
                        phone: phoneCtrl.text,
                        paid: double.tryParse(paidCtrl.text) ?? sale.paid,
                        delivery: delivery,
                        items: items,
                      );
                      if (err != null) {
                        showToast(err);
                        return;
                      }
                      Navigator.of(ctx).pop();
                      showToast(
                        trf(st.lang, 'sale_updated', {'n': sale.number}),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FrostButton(
                    tr(st.lang, 'common_cancel'),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    ),
  );
}

// ---------------- KHATA ----------------
/// Khata: customer tabs + search, har customer ka ledger
/// (Date | Description | Quantity | Price per KG | Amount | Balance),
/// Kul / Diye / Baqaya / Bills summary, Payment/Bill/Saaman add,
/// PDF/Excel/PNG exports. Side par "Sab Customers ka Baqaya".
/// Udhaar Follow-up section build #11 mein hata diya gaya hai.
class KhataScreen extends StatefulWidget {
  const KhataScreen({super.key});
  @override
  State<KhataScreen> createState() => _KhataScreenState();
}

class _KhataScreenState extends State<KhataScreen> {
  String _query = '';
  String? _selId;
  late final TextEditingController _searchCtrl;

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final q = _query.trim().toLowerCase();
    final shown = st.db.customers
        .where(
          (c) =>
              q.isEmpty ||
              c.name.toLowerCase().contains(q) ||
              c.phone.contains(q) ||
              c.address.toLowerCase().contains(q),
        )
        .toList();
    Customer? sel;
    for (final c in shown) {
      if (c.id == _selId) sel = c;
    }
    sel ??= shown.isEmpty ? null : shown.first;
    final selIndex = sel == null ? 0 : shown.indexOf(sel);
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 110),
      children: [
        ScreenHeader(
          title: tr(st.lang, 'khata_title'),
          subtitle: tr(st.lang, 'khata_subtitle'),
        ),
        SearchField(
          controller: _searchCtrl,
          hint: tr(st.lang, 'khata_search'),
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: 12),
        if (st.db.customers.isEmpty)
          AppCard(
            child: EmptyState(
              icon: Icons.people,
              title: tr(st.lang, 'khata_no_customers'),
              actionLabel: tr(st.lang, 'khata_new_customer'),
              onAction: () => _addCustomer(context, st),
            ),
          )
        else if (shown.isEmpty)
          AppCard(
            child: EmptyState(
              icon: Icons.search_off,
              title: tr(st.lang, 'sale_search_none'),
            ),
          )
        else ...[
          ChromeTabs(
            labels: [for (final c in shown) c.name],
            selected: selIndex,
            onSelect: (i) => setState(() => _selId = shown[i].id),
            onAdd: () => _addCustomer(context, st),
            addTooltip: tr(st.lang, 'khata_add_customer'),
          ),
          const SizedBox(height: 12),
          _CustomerTab(customer: sel!),
        ],
        if (st.unlinkedSales.isNotEmpty) ...[
          const SizedBox(height: 8),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: CardTitle(
                        tr(st.lang, 'khata_unlinked_title'),
                        icon: Icons.link,
                      ),
                    ),
                    FrostButton(
                      tr(st.lang, 'prod_export_excel'),
                      small: true,
                      icon: Icons.table_view_outlined,
                      onPressed: () =>
                          _exportUnlinkedExcel(st, st.unlinkedSales),
                    ),
                  ],
                ),
                Muted(tr(st.lang, 'khata_unlinked_sub'), size: 12),
                const SizedBox(height: 6),
                _UnlinkedBillsTable(sales: st.unlinkedSales),
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// Unlinked bills Excel (F3): walk-in bills ki table export.
  Future<void> _exportUnlinkedExcel(AppState st, List<Sale> sales) async {
    var tot = 0.0, paid = 0.0;
    for (final s in sales) {
      tot += s.total;
      paid += s.paid;
    }
    final bytes = buildTableXlsx(
      sheetName: 'Unlinked Bills',
      titleLines: [
        '${st.db.profile.shortName} — ${tr(st.lang, 'khata_unlinked_title')}',
        'Date: ${fmtDate(todayStr())}',
      ],
      headers: const [
        'SR',
        'Bill No.',
        'Customer',
        'Date',
        'Total (Rs)',
        'Paid (Rs)',
        'Balance (Rs)',
      ],
      rows: [
        for (var i = 0; i < sales.length; i++)
          [
            i + 1,
            sales[i].number,
            sales[i].customerName,
            fmtDate(sales[i].date),
            sales[i].total,
            sales[i].paid,
            sales[i].total - sales[i].paid,
          ],
      ],
      summaryRows: [
        ['Bills', sales.length],
        ['Total (Rs)', tot],
        ['Paid (Rs)', paid],
        ['Balance (Rs)', tot - paid],
      ],
      colWidths: const [7, 14, 24, 13, 14, 14, 14],
    );
    await shareFile(bytes, 'Pak-Feroza-Unlinked-Bills.xlsx',
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
  }

  Future<void> _addCustomer(BuildContext context, AppState st) async {
    final before = st.db.customers.length;
    await showCustomerModal(context, st);
    if (st.db.customers.length > before) {
      setState(() => _selId = st.db.customers.last.id);
    }
  }
}

/// Walk-in bills ki table — khata mein jodne ke liye:
/// Bill | Customer | Date | Total | Baqaya | (Jodo button).
class _UnlinkedBillsTable extends StatelessWidget {
  final List<Sale> sales;
  const _UnlinkedBillsTable({required this.sales});

  @override
  Widget build(BuildContext context) {
    final st = context.read<AppState>();
    Widget cell(Widget child, {double? width, bool first = false}) {
      final c = Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          border: first
              ? null
              : const Border(left: BorderSide(color: AppColors.line)),
        ),
        child: child,
      );
      return width == null ? Expanded(child: c) : SizedBox(width: width, child: c);
    }

    Widget head(String t, {TextAlign align = TextAlign.left}) => Text(
      t,
      textAlign: align,
      style: const TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: AppColors.heading,
      ),
    );
    Widget txt(String t, {TextAlign align = TextAlign.left, bool bold = false, Color? color}) =>
        Text(
          t,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: align,
          style: TextStyle(
            fontSize: 13,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            color: color ?? AppColors.ink,
          ),
        );

    return LayoutBuilder(
      builder: (ctx, constraints) {
        final w = constraints.maxWidth < 640 ? 640.0 : constraints.maxWidth;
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
                      color: AppColors.tableHead,
                      border: Border(bottom: BorderSide(color: AppColors.line)),
                    ),
                    child: Row(
                      children: [
                        cell(head('Bill'), width: 104, first: true),
                        cell(head(tr(st.lang, 'common_customer_name'))),
                        cell(head(tr(st.lang, 'tbl_date')), width: 92),
                        cell(head(tr(st.lang, 'tbl_total'), align: TextAlign.right), width: 96),
                        cell(head(tr(st.lang, 'tbl_balance'), align: TextAlign.right), width: 96),
                        const SizedBox(width: 92),
                      ],
                    ),
                  ),
                  for (var i = 0; i < sales.length; i++)
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border(
                          top: BorderSide(
                            color: i == 0 ? Colors.transparent : AppColors.line,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          cell(txt(sales[i].number, bold: true), width: 104, first: true),
                          cell(
                            txt(
                              sales[i].customerName.isNotEmpty
                                  ? sales[i].customerName
                                  : 'Cash customer',
                            ),
                          ),
                          cell(txt(fmtDate(sales[i].date)), width: 92),
                          cell(
                            txt(rs(sales[i].total), align: TextAlign.right, bold: true, color: AppColors.heading),
                            width: 96,
                          ),
                          cell(
                            txt(
                              (sales[i].total - sales[i].paid) > 0
                                  ? rs(sales[i].total - sales[i].paid)
                                  : '${rs(0)} ✓',
                              align: TextAlign.right,
                              bold: true,
                              color: (sales[i].total - sales[i].paid) > 0
                                  ? AppColors.accent
                                  : AppColors.ok,
                            ),
                            width: 96,
                          ),
                          SizedBox(
                            width: 92,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                              child: FrostButton(
                                tr(st.lang, 'khata_attach'),
                                small: true,
                                kind: BtnKind.primary,
                                onPressed: () =>
                                    showAttachBillModal(context, st, sales[i]),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Walk-in bill ko kisi customer ke khata mein jodo — maujooda customer
/// chuno ya naya naam likho.
Future<void> showAttachBillModal(
  BuildContext context,
  AppState st,
  Sale sale,
) async {
  // Bill ka naam pehle se maujood ho to wahi default: matching customer
  // select karo, warna naam field mein bhar do — dobara likhna na pade.
  String? pickedId;
  final nameCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  final billName = sale.customerName.trim();
  if (billName.isNotEmpty) {
    final match = st.db.customers
        .where((c) => c.name.trim().toLowerCase() == billName.toLowerCase())
        .firstOrNull;
    if (match != null) {
      pickedId = match.id;
    } else {
      nameCtrl.text = billName;
    }
  }
  await showAppModal<void>(
    context,
    StatefulBuilder(
      builder: (ctx, setM) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(tr(st.lang, 'khata_attach_title'), style: oswaldStyle(size: 18)),
          const SizedBox(height: 6),
          Text(
            trf(st.lang, 'khata_attach_line', {
              'b': rs(sale.total - sale.paid),
              'n': sale.number,
              't': rs(sale.total),
            }),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          if (billName.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              trf(st.lang, 'khata_attach_confirm', {'n': billName}),
              style: const TextStyle(fontSize: 13),
            ),
          ],
          const SizedBox(height: 12),
          FieldLabel(tr(st.lang, 'khata_which_customer')),
          if (st.db.customers.isEmpty)
            Muted(tr(st.lang, 'khata_no_customer_new'), size: 12)
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in st.db.customers)
                  FrostChip(
                    label: c.name,
                    selected: pickedId == c.id,
                    onTap: () => setM(() {
                      pickedId = c.id;
                      nameCtrl.clear();
                      phoneCtrl.clear();
                    }),
                  ),
              ],
            ),
          const SizedBox(height: 10),
          FieldLabel(tr(st.lang, 'khata_or_new_name')),
          TextField(
            controller: nameCtrl,
            decoration: fieldDecoration(hint: tr(st.lang, 'common_name')),
            onChanged: (_) => setM(() => pickedId = null),
          ),
          const SizedBox(height: 10),
          const FieldLabel('Mobile number (optional)'),
          TextField(
            controller: phoneCtrl,
            keyboardType: TextInputType.phone,
            decoration: fieldDecoration(),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FrostButton(
                  tr(st.lang, 'khata_attach_btn'),
                  kind: BtnKind.primary,
                  onPressed: () {
                    final err = st.attachSaleToCustomer(
                      sale,
                      pickedId ?? '',
                      name: nameCtrl.text,
                      phone: phoneCtrl.text,
                    );
                    if (err != null) {
                      showToast(err);
                    } else {
                      Navigator.of(ctx).pop();
                      showToast(
                        trf(st.lang, 'khata_attached', {'n': sale.number}),
                      );
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FrostButton(
                  tr(st.lang, 'common_cancel'),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// Ledger ki ek row ka tayyar data (table + mobile cards dono ke liye).
class _LedgerRowData {
  final LedgerEntry e;
  final Sale? sale;
  final double run;
  final String desc;
  final String sub;
  final String qty;
  final String priceKg;
  const _LedgerRowData({
    required this.e,
    required this.sale,
    required this.run,
    required this.desc,
    required this.sub,
    required this.qty,
    required this.priceKg,
  });

  String get amountText => e.addsToBalance ? rs(e.amount) : '− ${rs(e.amount)}';
}

/// Ledger rows banao: running balance, Description (product naam / note),
/// Quantity (quantityLabel; sale par items se), Price per KG (sale par
/// items se derive). Opening Balance row nahi banti (change #11).
List<_LedgerRowData> _ledgerRows(AppState st, Customer c) {
  final indexed = c.entries.indexed.toList()
    ..sort((a, b) {
      final d = a.$2.date.compareTo(b.$2.date);
      return d != 0 ? d : a.$1.compareTo(b.$1);
    });
  var run = 0.0;
  final out = <_LedgerRowData>[];
  for (final (_, e) in indexed) {
    run += e.addsToBalance ? e.amount : -e.amount;
    final sale = e.saleId.isNotEmpty
        ? st.db.sales.where((x) => x.id == e.saleId).firstOrNull
        : null;
    String desc;
    var sub = '';
    var qty = e.quantityLabel;
    var priceKg = e.pricePerKg > 0 ? rs(e.pricePerKg) : '—';
    if (sale != null) {
      final products = e.productName.isNotEmpty
          ? e.productName
          : sale.items.map((i) => i.name).join(', ');
      desc = 'Bill ${sale.number} — $products';
      sub =
          '${tr(st.lang, 'tbl_total')} ${rs(sale.total)} · ${tr(st.lang, 'khata_diye')} ${rs(sale.paid)}';
      if (qty.isEmpty) {
        qty = sale.items
            .map((it) {
              if (it.qtyLabel.isNotEmpty) return it.qtyLabel;
              final p = st.findProduct(it.productId);
              return p != null
                  ? st.qtyLabelFor(p, it.qtyPieces)
                  : '${it.qtyPieces}';
            })
            .join(', ');
      }
      if (e.pricePerKg <= 0 && sale.items.isNotEmpty) {
        double? ppk;
        var same = true;
        for (final it in sale.items) {
          final p = st.findProduct(it.productId);
          final kg = p != null ? st.kgPerPiece(p) : 0.0;
          final v = kg > 0 ? it.price / kg : it.price;
          if (ppk == null) {
            ppk = v;
          } else if ((v - ppk).abs() > 0.01) {
            same = false;
          }
        }
        priceKg = (same && ppk != null) ? rs(ppk) : '—';
      }
    } else if (e.type == 'payment') {
      desc = 'Payment${e.method.isNotEmpty ? ' — ${e.method}' : ''}';
      sub = e.note;
      qty = '—';
      priceKg = '—';
    } else if (e.type == 'discount') {
      desc = 'Discount';
      sub = e.note;
      qty = '—';
      priceKg = '—';
    } else if (e.type == 'extra') {
      desc = 'Extra';
      sub = e.note;
      qty = '—';
      priceKg = '—';
    } else {
      desc = e.productName.isNotEmpty
          ? e.productName
          : (e.note.isNotEmpty ? e.note : 'Udhaar');
      sub =
          e.productName.isNotEmpty &&
              e.note.isNotEmpty &&
              e.note != 'Saaman: ${e.productName}'
          ? e.note
          : '';
      if (qty.isEmpty) qty = '—';
    }
    out.add(
      _LedgerRowData(
        e: e,
        sale: sale,
        run: run,
        desc: desc,
        sub: sub,
        qty: qty,
        priceKg: priceKg,
      ),
    );
  }
  return out;
}

/// Ledger table — laptop aur mobile dono par wahi columns:
/// Date | Description | Quantity | Price per KG | Amount | Balance
/// (running balance ke saath). Mobile par horizontally scroll
/// hoti hai, header hamesha nazar aata hai.
class _LedgerTable extends StatelessWidget {
  final List<_LedgerRowData> rows;
  final double kul;
  final double diye;
  final double bal;
  final ValueChanged<_LedgerRowData> onTap;
  const _LedgerTable({
    required this.rows,
    required this.kul,
    required this.diye,
    required this.bal,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final st = context.read<AppState>();

    Widget cell(Widget child, {double? width, bool first = false}) {
      final c = Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          border: first
              ? null
              : const Border(left: BorderSide(color: AppColors.line)),
        ),
        child: child,
      );
      return width == null ? Expanded(child: c) : SizedBox(width: width, child: c);
    }

    Widget head(String t, {TextAlign align = TextAlign.left}) => Text(
      t,
      textAlign: align,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: AppColors.heading,
      ),
    );
    Widget txt(
      String t, {
      TextAlign align = TextAlign.left,
      bool bold = false,
      Color? color,
      int maxLines = 2,
    }) => Text(
      t,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      textAlign: align,
      style: TextStyle(
        fontSize: 13.5,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
        color: color ?? AppColors.ink,
      ),
    );

    return LayoutBuilder(
      builder: (ctx, constraints) {
        final w = constraints.maxWidth < 760 ? 760.0 : constraints.maxWidth;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: w,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.line),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    decoration: const BoxDecoration(
                      color: AppColors.tableHead,
                      border: Border(bottom: BorderSide(color: AppColors.line)),
                    ),
                    child: Row(
                      children: [
                        cell(head(tr(st.lang, 'tbl_date'), align: TextAlign.center), width: 84, first: true),
                        cell(head('Description')),
                        cell(head('Quantity', align: TextAlign.center), width: 110),
                        cell(head('Price per KG', align: TextAlign.center), width: 104),
                        cell(head(tr(st.lang, 'tbl_amount'), align: TextAlign.center), width: 104),
                        cell(head(tr(st.lang, 'tbl_balance'), align: TextAlign.center), width: 104),
                      ],
                    ),
                  ),
                  for (var r = 0; r < rows.length; r++)
                    InkWell(
                      onTap: () => onTap(rows[r]),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border(
                            top: BorderSide(
                              color: r == 0 ? Colors.transparent : AppColors.line,
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            cell(txt(fmtDateShort(rows[r].e.date), align: TextAlign.center), width: 84, first: true),
                            cell(
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  txt(rows[r].desc, bold: true, color: AppColors.heading),
                                  if (rows[r].sub.isNotEmpty)
                                    Text(
                                      rows[r].sub,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            cell(txt(rows[r].qty, align: TextAlign.center), width: 110),
                            cell(txt(rows[r].priceKg, align: TextAlign.center), width: 104),
                            cell(
                              txt(
                                rows[r].amountText,
                                align: TextAlign.center,
                                bold: true,
                                color: rows[r].e.addsToBalance
                                    ? AppColors.heading
                                    : AppColors.ok,
                              ),
                              width: 104,
                            ),
                            cell(
                              txt(rs(rows[r].run), align: TextAlign.center, bold: true, color: AppColors.heading),
                              width: 104,
                            ),
                          ],
                        ),
                      ),
                    ),
                  Container(
                    decoration: const BoxDecoration(
                      color: AppColors.tableHead,
                      border: Border(
                        top: BorderSide(color: AppColors.line, width: 1.2),
                      ),
                    ),
                    child: Row(
                      children: [
                        cell(txt(''), width: 84, first: true),
                        cell(
                          txt(
                            '${tr(st.lang, 'khata_kul')} ${rs(kul)}    ${tr(st.lang, 'khata_diye')} ${rs(diye)}',
                            bold: true,
                            color: AppColors.heading,
                          ),
                        ),
                        cell(txt(''), width: 110),
                        cell(txt(''), width: 104),
                        cell(txt(''), width: 104),
                        cell(
                          txt(rs(bal), align: TextAlign.center, bold: true, color: AppColors.heading),
                          width: 104,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Ek customer ki tab: summary tiles, action buttons, ledger table.
class _CustomerTab extends StatelessWidget {
  final Customer customer;
  const _CustomerTab({required this.customer});

  @override
  Widget build(BuildContext context) {
    final st = context.read<AppState>();
    final c = customer;
    final bal = c.balance;
    final billCount = st.db.sales
        .where((s) => s.customerId == c.id && s.type != 'quotation')
        .length;
    final rows = _ledgerRows(st, c);
    var kul = 0.0, diye = 0.0;
    for (final r in rows) {
      if (r.sale != null) {
        kul += r.sale!.total;
        diye += r.sale!.paid;
      } else if (r.e.type == 'payment' || r.e.type == 'discount') {
        diye += r.e.amount;
      } else {
        kul += r.e.amount;
      }
    }
    final summary = _ledgerSummary(st, c);
    final missing = st.missingBillsFor(c);
    final balPill = bal > 0
        ? Pill.orange(trf(st.lang, 'khata_to_receive', {'b': rs(bal)}))
        : bal < 0
        ? Pill.blue(trf(st.lang, 'khata_to_pay', {'b': rs(-bal)}))
        : Pill.green(tr(st.lang, 'khata_clear'));
    Widget contactLine(IconData icon, String text) => Row(
      children: [
        Icon(icon, size: 14, color: AppColors.muted),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
          ),
        ),
      ],
    );
    final contactCol = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          c.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 20,
            color: AppColors.heading,
          ),
        ),
        if (c.phone.isNotEmpty) ...[
          const SizedBox(height: 3),
          contactLine(Icons.phone, c.phone),
        ],
        if (c.address.isNotEmpty) ...[
          const SizedBox(height: 2),
          contactLine(Icons.location_on, c.address),
        ],
        if (c.creditLimit > 0)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              'Credit limit: ${rs(c.creditLimit)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ),
      ],
    );
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (ctx, constraints) {
              final headRow = Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CustomerAvatar(c.name, size: 56),
                  const SizedBox(width: 12),
                  Expanded(child: contactCol),
                ],
              );
              if (constraints.maxWidth < 520) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [headRow, const SizedBox(height: 10), balPill],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: headRow),
                  const SizedBox(width: 10),
                  balPill,
                ],
              );
            },
          ),
          if (summary.isNotEmpty) ...[
            const SizedBox(height: 4),
            Muted(summary, size: 12),
          ],
          const SizedBox(height: 12),
          SummaryStrip(
            card: false,
            items: [
              (
                label: tr(st.lang, 'khata_kul'),
                value: rs(kul),
                color: null,
              ),
              (
                label: tr(st.lang, 'khata_diye'),
                value: rs(diye),
                color: AppColors.ok,
              ),
              (
                label: tr(st.lang, 'khata_baqaya'),
                value: rs(bal),
                color: bal > 0 ? AppColors.accent : AppColors.ok,
              ),
              (
                label: tr(st.lang, 'khata_bills'),
                value: '$billCount',
                color: null,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              FrostButton(
                tr(st.lang, 'khata_goods_add'),
                small: true,
                icon: Icons.inventory_2,
                onPressed: () => _showGoodsModal(context, st, c),
              ),
              FrostButton(
                'Khata PDF',
                small: true,
                icon: Icons.picture_as_pdf,
                onPressed: () async {
                  final logo = await _loadLogo(context);
                  final bytes = await buildLedgerPdf(
                    c,
                    st.db.sales,
                    logo: logo,
                    profile: st.db.profile,
                  );
                  await sharePdf(bytes, 'Pak-Feroza-Ledger-${c.name}.pdf');
                },
              ),
              FrostButton(
                'Excel',
                small: true,
                icon: Icons.table_chart,
                onPressed: () async {
                  final bytes = buildLedgerXlsx(c, st.db.sales, st.db.profile);
                  await shareFile(
                    bytes,
                    'Pak-Feroza-Ledger-${c.name}.xlsx',
                    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
                  );
                  showToast(tr(st.lang, 'khata_excel_done'));
                },
              ),
              FrostButton(
                'PNG',
                small: true,
                icon: Icons.image,
                onPressed: () => _showLedgerPngSheet(context, st, c),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              FrostButton(
                tr(st.lang, 'cust_edit'),
                small: true,
                icon: Icons.edit,
                onPressed: () => _editCustomer(context, st, c),
              ),
              FrostButton(
                'Discount / Extra',
                small: true,
                onPressed: () => showAdjustmentModal(context, st, c),
              ),
              FrostButton(
                'Credit limit',
                small: true,
                onPressed: () => _showCreditLimitSheet(context, st, c),
              ),
              FrostButton(
                tr(st.lang, 'khata_delete_customer'),
                small: true,
                kind: BtnKind.danger,
                icon: Icons.delete,
                onPressed: () async {
                  final ok = await confirmDeleteWithCode(
                    context,
                    st,
                    title: tr(st.lang, 'khata_delete_title'),
                    body: trf(st.lang, 'khata_delete_body', {'n': c.name}),
                  );
                  if (ok) st.deleteCustomer(c);
                },
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (rows.isEmpty)
            EmptyState(
              icon: Icons.menu_book,
              title: tr(st.lang, 'khata_no_entries'),
              actionLabel: tr(st.lang, 'khata_payment_add'),
              onAction: () => showKhataModal(context, st, c),
            )
          else
            _LedgerTable(
              rows: rows,
              kul: kul,
              diye: diye,
              bal: bal,
              onTap: (r) => _editKhataEntry(context, st, c, r.e),
            ),
          // Entry add karne ke dono options table ke bilkul neeche —
          // yahin se add karo, entry yahin neeche add hoti jayegi.
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FrostButton(
                  tr(st.lang, 'khata_payment_add'),
                  kind: BtnKind.primary,
                  icon: Icons.add_circle,
                  block: true,
                  onPressed: () => showKhataModal(context, st, c),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FrostButton(
                  tr(st.lang, 'khata_bill_add'),
                  icon: Icons.receipt,
                  block: true,
                  onPressed: () {
                    st.custNameCtrl.text = c.name;
                    st.custPhoneCtrl.text = c.phone;
                    st.addressCtrl.text = c.address;
                    st.applyCustomerRates();
                    st.setTab(AppState.tabBill);
                  },
                ),
              ),
            ],
          ),
          if (missing.isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    tr(st.lang, 'khata_missing_title'),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                FrostButton(
                  tr(st.lang, 'khata_add_all'),
                  small: true,
                  kind: BtnKind.primary,
                  onPressed: () {
                    final n = st.attachAllMissing(c);
                    showToast(
                      n > 0
                          ? trf(st.lang, 'khata_added_n', {'n': '$n'})
                          : tr(st.lang, 'khata_no_bill_found'),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 4),
            Muted(tr(st.lang, 'khata_missing_sub'), size: 12),
            const SizedBox(height: 6),
            LayoutBuilder(
              builder: (ctx, constraints) {
                final w = constraints.maxWidth < 560 ? 560.0 : constraints.maxWidth;
                Widget mCell(Widget child, {double? width, bool first = false}) {
                  final c = Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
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

                Widget mHead(String t, {TextAlign align = TextAlign.left}) => Text(
                  t,
                  textAlign: align,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.heading,
                  ),
                );
                Widget mTxt(String t, {TextAlign align = TextAlign.left, bool bold = false}) =>
                    Text(
                      t,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: align,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                        color: bold ? AppColors.heading : AppColors.ink,
                      ),
                    );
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
                              color: AppColors.tableHead,
                              border: Border(bottom: BorderSide(color: AppColors.line)),
                            ),
                            child: Row(
                              children: [
                                mCell(mHead('Bill'), width: 104, first: true),
                                mCell(mHead(tr(st.lang, 'tbl_date')), width: 92),
                                mCell(mHead(tr(st.lang, 'tbl_total'), align: TextAlign.right), width: 96),
                                mCell(mHead(tr(st.lang, 'tbl_balance'), align: TextAlign.right), width: 96),
                                const SizedBox(width: 92),
                              ],
                            ),
                          ),
                          for (var i = 0; i < missing.length; i++)
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                border: Border(
                                  top: BorderSide(
                                    color: i == 0
                                        ? Colors.transparent
                                        : AppColors.line,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  mCell(mTxt(missing[i].number, bold: true), width: 104, first: true),
                                  mCell(mTxt(fmtDate(missing[i].date)), width: 92),
                                  mCell(mTxt(rs(missing[i].total), align: TextAlign.right, bold: true), width: 96),
                                  mCell(
                                    mTxt(rs(missing[i].total - missing[i].paid), align: TextAlign.right, bold: true),
                                    width: 96,
                                  ),
                                  SizedBox(
                                    width: 92,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                                      child: FrostButton(
                                        tr(st.lang, 'khata_add_one'),
                                        small: true,
                                        onPressed: () {
                                          final err = st.attachSaleToCustomer(missing[i], c.id);
                                          if (err != null) {
                                            showToast(err);
                                          } else {
                                            showToast(
                                              trf(st.lang, 'khata_attached', {'n': missing[i].number}),
                                            );
                                          }
                                        },
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

/// Customer ki credit limit badlo (0 = koi limit nahi).
Future<void> _showCreditLimitSheet(
  BuildContext context,
  AppState st,
  Customer c,
) async {
  final ctrl = TextEditingController(text: '${c.creditLimit.toInt()}');
  await showAppModal<void>(
    context,
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Credit limit — ${c.name}', style: oswaldStyle(size: 18)),
        const SizedBox(height: 6),
        Muted(tr(st.lang, 'sale_credit_limit_note'), size: 12),
        const SizedBox(height: 12),
        const FieldLabel('Credit limit (Rs)'),
        TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: fieldDecoration(),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: FrostButton(
                tr(st.lang, 'common_save'),
                kind: BtnKind.primary,
                onPressed: () async {
                  await st.setCreditLimit(c, double.tryParse(ctrl.text) ?? 0);
                  if (context.mounted) Navigator.of(context).pop();
                  showToast(tr(st.lang, 'sale_credit_saved'));
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FrostButton(
                tr(st.lang, 'common_cancel'),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

/// Naya customer: naam, mobile, address, credit limit.
/// Opening Balance nahi hai (change #11) — khata zero se shuru hota hai.
Future<void> showCustomerModal(BuildContext context, AppState st) async {
  final nameCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  final addressCtrl = TextEditingController();
  final limitCtrl = TextEditingController(text: '0');
  String? pickedBillId;
  bool nameFromBill =
      false; // naam bill se bhara ho to dobara pick par badal do
  await showAppModal<void>(
    context,
    StatefulBuilder(
      builder: (ctx, setM) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(tr(st.lang, 'khata_new_title'), style: oswaldStyle(size: 18)),
          const SizedBox(height: 12),
          FieldLabel(tr(st.lang, 'common_name_star')),
          TextField(
            controller: nameCtrl,
            decoration: fieldDecoration(),
            onChanged: (_) => nameFromBill = false,
          ),
          const SizedBox(height: 10),
          const FieldLabel('Mobile number'),
          TextField(
            controller: phoneCtrl,
            keyboardType: TextInputType.phone,
            decoration: fieldDecoration(),
          ),
          const SizedBox(height: 10),
          const FieldLabel('Address'),
          TextField(controller: addressCtrl, decoration: fieldDecoration()),
          const SizedBox(height: 10),
          FieldLabel(tr(st.lang, 'khata_credit_limit')),
          TextField(
            controller: limitCtrl,
            keyboardType: TextInputType.number,
            decoration: fieldDecoration(),
          ),
          if (st.unlinkedSales.isNotEmpty) ...[
            const SizedBox(height: 14),
            FieldLabel(tr(st.lang, 'khata_link_old')),
            for (final s in st.unlinkedSales)
              _BillPickRow(
                sale: s,
                selected: pickedBillId == s.id,
                onTap: () => setM(() {
                  if (pickedBillId == s.id) {
                    // Unselect: bill se bhara naam bhi saaf kar do.
                    pickedBillId = null;
                    if (nameFromBill) {
                      nameCtrl.clear();
                      nameFromBill = false;
                    }
                  } else {
                    pickedBillId = s.id;
                    // Bill ka naam ho to naam field mein bhar do — dobara likhna na pade.
                    // Khud likha naam ho to use chhedo nahi.
                    if (s.customerName.isNotEmpty &&
                        (nameCtrl.text.trim().isEmpty || nameFromBill)) {
                      nameCtrl.text = s.customerName;
                      nameFromBill = true;
                    }
                  }
                }),
              ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FrostButton(
                  tr(st.lang, 'common_save'),
                  kind: BtnKind.primary,
                  onPressed: () {
                    final err = st.addCustomer(
                      nameCtrl.text,
                      phoneCtrl.text,
                      0,
                      creditLimit: double.tryParse(limitCtrl.text) ?? 0,
                      address: addressCtrl.text,
                    );
                    if (err != null) {
                      showToast(err);
                    } else {
                      if (pickedBillId != null) {
                        final sale = st.db.sales
                            .where((x) => x.id == pickedBillId)
                            .firstOrNull;
                        final created = st.db.customers
                            .where(
                              (x) =>
                                  x.name.toLowerCase() ==
                                  nameCtrl.text.trim().toLowerCase(),
                            )
                            .firstOrNull;
                        if (sale != null && created != null) {
                          st.attachSaleToCustomer(sale, created.id);
                        }
                      }
                      Navigator.of(context).pop();
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FrostButton(
                  tr(st.lang, 'common_cancel'),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// Unlinked bill ko tap kar ke chuno — naye customer ke khata mein
/// jodne ke liye.
class _BillPickRow extends StatelessWidget {
  final Sale sale;
  final bool selected;
  final VoidCallback onTap;
  const _BillPickRow({
    required this.sale,
    required this.selected,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final due = sale.total - sale.paid;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          border: Border.all(
            color: selected ? AppColors.brand : AppColors.line,
          ),
          borderRadius: BorderRadius.circular(10),
          color: selected ? AppColors.wash : null,
        ),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              size: 18,
              color: selected ? AppColors.brand : AppColors.ink2,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                trfc('sale_detail_line', {
                  'b': rs(due),
                  'd': fmtDate(sale.date),
                  't': rs(sale.total),
                }),
                style: const TextStyle(fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Khata entry: Payment aayi ya Udhaar diya (Payment Add Karo).
Future<void> showKhataModal(
  BuildContext context,
  AppState st,
  Customer c,
) async {
  var type = 'payment';
  var method = 'Cash';
  final amtCtrl = TextEditingController();
  final noteCtrl = TextEditingController();
  await showAppModal<void>(
    context,
    StatefulBuilder(
      builder: (ctx, setM) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            trf(st.lang, 'khata_entry_title', {'n': c.name}),
            style: oswaldStyle(size: 18),
          ),
          const SizedBox(height: 12),
          SegControl<String>(
            options: [
              ('payment', tr(st.lang, 'khata_payment_in')),
              ('udhaar', tr(st.lang, 'khata_credit_given')),
            ],
            value: type,
            onChanged: (v) => setM(() => type = v),
          ),
          // Payment par cap pehle se nazar aaye — baqaya se zyada nahi likh sakte.
          if (type == 'payment') ...[
            const SizedBox(height: 10),
            Text(
              trf(st.lang, 'khata_max_payment', {'b': rs(c.balance)}),
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.warn,
                fontSize: 13,
              ),
            ),
          ],
          if (type == 'payment') ...[
            const SizedBox(height: 12),
            FieldLabel(tr(st.lang, 'khata_pay_method')),
            SegControl<String>(
              options: const [
                ('Cash', 'Cash'),
                ('JazzCash', 'JazzCash'),
                ('Bank Transfer', 'Bank Transfer'),
              ],
              value: method,
              onChanged: (v) => setM(() => method = v),
            ),
          ],
          const SizedBox(height: 12),
          const FieldLabel('Raqam (Rs) *'),
          TextField(
            controller: amtCtrl,
            keyboardType: TextInputType.number,
            decoration: fieldDecoration(),
          ),
          const SizedBox(height: 10),
          const FieldLabel('Note'),
          TextField(
            controller: noteCtrl,
            decoration: fieldDecoration(hint: 'Detail (optional)'),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FrostButton(
                  tr(st.lang, 'common_save'),
                  kind: BtnKind.primary,
                  onPressed: () {
                    final err = st.addKhataEntry(
                      c,
                      type,
                      double.tryParse(amtCtrl.text) ?? 0,
                      noteCtrl.text,
                      method: type == 'payment' ? method : '',
                    );
                    if (err != null) {
                      showToast(err);
                    } else {
                      Navigator.of(ctx).pop();
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FrostButton(
                  tr(st.lang, 'common_cancel'),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// Discount (minus) ya Extra (plus) — khata ki adjustment entry.
Future<void> showAdjustmentModal(
  BuildContext context,
  AppState st,
  Customer c,
) async {
  var isDiscount = true;
  final amtCtrl = TextEditingController();
  final noteCtrl = TextEditingController();
  await showAppModal<void>(
    context,
    StatefulBuilder(
      builder: (ctx, setM) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Discount / Extra — ${c.name}', style: oswaldStyle(size: 18)),
          const SizedBox(height: 6),
          Muted(tr(st.lang, 'khata_discount_note'), size: 12),
          const SizedBox(height: 12),
          SegControl<bool>(
            options: [
              (true, tr(st.lang, 'khata_discount')),
              (false, tr(st.lang, 'khata_extra')),
            ],
            value: isDiscount,
            onChanged: (v) => setM(() => isDiscount = v),
          ),
          const SizedBox(height: 12),
          const FieldLabel('Raqam (Rs) *'),
          TextField(
            controller: amtCtrl,
            keyboardType: TextInputType.number,
            decoration: fieldDecoration(),
          ),
          const SizedBox(height: 10),
          const FieldLabel('Note'),
          TextField(
            controller: noteCtrl,
            decoration: fieldDecoration(hint: tr(st.lang, 'khata_entry_what')),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FrostButton(
                  tr(st.lang, 'common_save'),
                  kind: BtnKind.primary,
                  onPressed: () {
                    final err = st.addAdjustment(
                      c,
                      isDiscount,
                      double.tryParse(amtCtrl.text) ?? 0,
                      noteCtrl.text,
                    );
                    if (err != null) {
                      showToast(err);
                    } else {
                      Navigator.of(ctx).pop();
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FrostButton(
                  tr(st.lang, 'common_cancel'),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// Saaman khate mein add karo (change #10): product chuno, us ki saari
/// packagings dikhti hain (Products ki tarah variant chips), phir form
/// chuno (Piece / Carton / Bucket), quantity adjust karo — price
/// kg/packaging ke hisaab se khud banti hai (2 × 5kg = 1 carton ki
/// price). Price badli bhi ja sakti hai; save par stock nikalta hai
/// aur customer ka rate save ho jata hai (st.addKhataGoods).
/// Bina product ke manual entry bhi chalti hai (purani feature).
Future<void> _showGoodsModal(
  BuildContext context,
  AppState st,
  Customer c,
) async {
  final rows = groupProductRows(st.db.products);
  ProductRow? row = rows.isEmpty ? null : rows.first;
  Product? variant = row?.primary;
  var asBig = false;
  var manual = rows.isEmpty;
  var date = DateTime.now();
  final qtyCtrl = TextEditingController(text: '1');
  final priceCtrl = TextEditingController();
  final descCtrl = TextEditingController();

  double perUnitPrice(Product p) => c.rates[p.id] ?? st.priceFor(p);
  void syncPrice() {
    final p = variant;
    if (p == null) return;
    final pu = perUnitPrice(p);
    final disp = (asBig && p.hasBigUnit) ? pu * p.bigUnitSize : pu;
    priceCtrl.text = _numText(disp);
  }

  syncPrice();
  await showAppModal<void>(
    context,
    StatefulBuilder(
      builder: (ctx, setM) {
        final p = variant;
        final qty = int.tryParse(qtyCtrl.text) ?? 0;
        final formPrice = double.tryParse(priceCtrl.text) ?? 0;
        final size = (p != null && asBig && p.hasBigUnit) ? p.bigUnitSize : 1;
        final perUnit = size > 0 ? formPrice / size : formPrice;
        final kg = p != null ? st.kgPerPiece(p) : 0.0;
        final total = qty * formPrice;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${tr(st.lang, 'khata_goods_add')} — ${c.name}',
              style: oswaldStyle(size: 18),
            ),
            const SizedBox(height: 12),
            if (rows.isNotEmpty) ...[
              SegControl<bool>(
                options: const [(false, 'Product'), (true, 'Manual')],
                value: manual,
                onChanged: (v) => setM(() {
                  manual = v;
                  if (!manual) syncPrice();
                }),
              ),
              const SizedBox(height: 12),
            ],
            if (!manual && p != null) ...[
              FieldLabel(tr(st.lang, 'khata_pick_product')),
              DropdownButtonFormField<String>(
                initialValue: row?.groupKey,
                decoration: fieldDecoration(),
                dropdownColor: Colors.white.withValues(alpha: 0.97),
                borderRadius: BorderRadius.circular(14),
                items: [
                  for (final r in rows)
                    DropdownMenuItem(
                      value: r.groupKey,
                      child: Text(r.flavour, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => setM(() {
                  row = rows.where((r) => r.groupKey == v).firstOrNull;
                  variant = row?.primary;
                  asBig = false;
                  qtyCtrl.text = '1';
                  syncPrice();
                }),
              ),
              if (row != null && row!.variants.length > 1) ...[
                const SizedBox(height: 10),
                const FieldLabel('Packaging'),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final v in row!.variants)
                      FrostChip(
                        label: v.packagingShort,
                        selected: variant?.id == v.id,
                        onTap: () => setM(() {
                          variant = v;
                          asBig = false;
                          qtyCtrl.text = '1';
                          syncPrice();
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Muted(
                  row!.variants
                      .map((v) => '${v.packagingShort}: ${v.stockLabel}')
                      .join(' · '),
                  size: 12,
                ),
              ],
              if (p.hasBigUnit) ...[
                const SizedBox(height: 10),
                const FieldLabel('Form'),
                SegControl<bool>(
                  options: [(false, p.smallUnitLabel), (true, p.bigUnitLabel)],
                  value: asBig,
                  onChanged: (v) => setM(() {
                    // Price per base unit wahi rakho — form badalne par
                    // price packaging ke hisaab se khud adjust ho jaye.
                    final cur = double.tryParse(priceCtrl.text) ?? 0;
                    final pu = asBig ? cur / p.bigUnitSize : cur;
                    asBig = v;
                    priceCtrl.text = _numText(v ? pu * p.bigUnitSize : pu);
                  }),
                ),
                const SizedBox(height: 4),
                Muted('1 ${p.bigUnitName} = ${p.oneBigUnitText}', size: 12),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FieldLabel(
                          '${tr(st.lang, 'tbl_qty')} (${asBig ? p.bigUnitName : p.smallLabel})',
                        ),
                        Row(
                          children: [
                            _stepBtn(Icons.remove, () {
                              final n = (int.tryParse(qtyCtrl.text) ?? 1) - 1;
                              qtyCtrl.text = '${n < 1 ? 1 : n}';
                              setM(() {});
                            }),
                            const SizedBox(width: 6),
                            Expanded(
                              child: TextField(
                                controller: qtyCtrl,
                                keyboardType: TextInputType.number,
                                textAlign: TextAlign.center,
                                decoration: fieldDecoration(),
                                onChanged: (_) => setM(() {}),
                              ),
                            ),
                            const SizedBox(width: 6),
                            _stepBtn(Icons.add, () {
                              qtyCtrl.text =
                                  '${(int.tryParse(qtyCtrl.text) ?? 0) + 1}';
                              setM(() {});
                            }),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FieldLabel(
                          '${tr(st.lang, 'khata_price_each')} — ${asBig ? p.bigUnitName : p.pieceWord}',
                        ),
                        TextField(
                          controller: priceCtrl,
                          keyboardType: TextInputType.number,
                          decoration: fieldDecoration(),
                          onChanged: (_) => setM(() {}),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Muted('Stock: ${p.stockLabel}', size: 12),
              if (kg > 0) Muted('Price per KG: ${rs(perUnit / kg)}', size: 12),
              const SizedBox(height: 10),
              _DateField(
                label: tr(st.lang, 'common_date'),
                date: date,
                onChanged: (d) => setM(() => date = d),
              ),
            ] else ...[
              FieldLabel(tr(st.lang, 'khata_goods_desc')),
              TextField(controller: descCtrl, decoration: fieldDecoration()),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FieldLabel(tr(st.lang, 'tbl_qty')),
                        TextField(
                          controller: qtyCtrl,
                          keyboardType: TextInputType.number,
                          decoration: fieldDecoration(),
                          onChanged: (_) => setM(() {}),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FieldLabel(tr(st.lang, 'khata_price_each')),
                        TextField(
                          controller: priceCtrl,
                          keyboardType: TextInputType.number,
                          decoration: fieldDecoration(),
                          onChanged: (_) => setM(() {}),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Text(
              '${tr(st.lang, 'tbl_total')}: ${rs(total)}',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: FrostButton(
                    tr(st.lang, 'common_save'),
                    kind: BtnKind.primary,
                    onPressed: () {
                      if (!manual && p != null) {
                        if (qty <= 0 || formPrice < 0) {
                          showToast(tr(st.lang, 'store_amount_positive'));
                          return;
                        }
                        final err = st.addKhataGoods(
                          c,
                          p,
                          qty * size,
                          perUnit,
                          asBig: asBig,
                          date: _ds(date),
                        );
                        if (err != null) {
                          showToast(err);
                          return;
                        }
                        Navigator.of(ctx).pop();
                      } else {
                        final amount = qty * formPrice;
                        if (amount <= 0) {
                          showToast(tr(st.lang, 'store_amount_positive'));
                          return;
                        }
                        final desc = descCtrl.text.trim();
                        final err = st.addKhataEntry(
                          c,
                          'udhaar',
                          amount,
                          '${desc.isEmpty ? 'Saaman' : desc} x $qty @ ${rs(formPrice)}',
                        );
                        if (err != null) {
                          showToast(err);
                          return;
                        }
                        Navigator.of(ctx).pop();
                      }
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FrostButton(
                    tr(st.lang, 'common_cancel'),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    ),
  );
}

Widget _stepBtn(IconData icon, VoidCallback onTap) {
  return InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(10),
    child: Container(
      width: 38,
      height: 44,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.line),
      ),
      child: Icon(icon, size: 18, color: AppColors.navy),
    ),
  );
}

/// Khata entry edit karo (manual entries). Sale wali entry par tap
/// ho to bill ki detail khulti hai — wahan se edit hota hai.
Future<void> _editKhataEntry(
  BuildContext context,
  AppState st,
  Customer c,
  LedgerEntry e,
) async {
  if (e.saleId.isNotEmpty) {
    final sale = st.db.sales.where((s) => s.id == e.saleId).firstOrNull;
    if (sale != null) {
      showSaleDetailModal(context, st, sale);
      return;
    }
  }
  final amtCtrl = TextEditingController(text: _numText(e.amount));
  final noteCtrl = TextEditingController(text: e.note);
  var method = e.method.isEmpty ? 'Cash' : e.method;
  var date = DateTime.tryParse(e.date) ?? DateTime.now();
  await showAppModal<void>(
    context,
    StatefulBuilder(
      builder: (ctx, setM) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${tr(st.lang, 'khata_edit_entry')} — ${c.name}',
            style: oswaldStyle(size: 18),
          ),
          const SizedBox(height: 6),
          Muted(_ledgerDetail(st, e), size: 12),
          const SizedBox(height: 12),
          _DateField(
            label: tr(st.lang, 'common_date'),
            date: date,
            onChanged: (d) => setM(() => date = d),
          ),
          const SizedBox(height: 10),
          const FieldLabel('Raqam (Rs) *'),
          TextField(
            controller: amtCtrl,
            keyboardType: TextInputType.number,
            decoration: fieldDecoration(),
          ),
          if (e.type == 'payment') ...[
            const SizedBox(height: 10),
            FieldLabel(tr(st.lang, 'khata_pay_method')),
            SegControl<String>(
              options: const [
                ('Cash', 'Cash'),
                ('JazzCash', 'JazzCash'),
                ('Bank Transfer', 'Bank Transfer'),
              ],
              value: method,
              onChanged: (v) => setM(() => method = v),
            ),
          ],
          const SizedBox(height: 10),
          const FieldLabel('Note'),
          TextField(controller: noteCtrl, decoration: fieldDecoration()),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FrostButton(
                  tr(st.lang, 'common_save'),
                  kind: BtnKind.primary,
                  onPressed: () {
                    final err = st.updateKhataEntry(
                      c,
                      e,
                      amount: double.tryParse(amtCtrl.text) ?? 0,
                      note: noteCtrl.text,
                      date: _ds(date),
                      method: method,
                    );
                    if (err != null) {
                      showToast(err);
                    } else {
                      Navigator.of(ctx).pop();
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FrostButton(
                  tr(st.lang, 'common_delete'),
                  kind: BtnKind.danger,
                  onPressed: () async {
                    final ok = await confirmDeleteWithCode(
                      ctx,
                      st,
                      title: tr(st.lang, 'common_delete'),
                      body: '${fmtDate(e.date)} · ${rs(e.amount)}',
                    );
                    if (!ok) return;
                    final err = st.deleteKhataEntry(c, e);
                    if (err != null) {
                      showToast(err);
                    } else if (ctx.mounted) {
                      Navigator.of(ctx).pop();
                    }
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// Customer ki tafseel edit karo — naam, phone, address, credit limit.
Future<void> _editCustomer(
  BuildContext context,
  AppState st,
  Customer c,
) async {
  final nameCtrl = TextEditingController(text: c.name);
  final phoneCtrl = TextEditingController(text: c.phone);
  final addressCtrl = TextEditingController(text: c.address);
  final limitCtrl = TextEditingController(
    text: c.creditLimit == 0 ? '' : '${c.creditLimit.toInt()}',
  );
  await showAppModal<void>(
    context,
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(tr(st.lang, 'cust_edit'), style: oswaldStyle(size: 18)),
        const SizedBox(height: 12),
        FieldLabel(tr(st.lang, 'common_name_star')),
        TextField(controller: nameCtrl, decoration: fieldDecoration()),
        const SizedBox(height: 10),
        const FieldLabel('Mobile number'),
        TextField(
          controller: phoneCtrl,
          keyboardType: TextInputType.phone,
          decoration: fieldDecoration(),
        ),
        const SizedBox(height: 10),
        const FieldLabel('Address'),
        TextField(controller: addressCtrl, decoration: fieldDecoration()),
        const SizedBox(height: 10),
        const FieldLabel('Credit limit (Rs, 0 = koi limit nahi)'),
        TextField(
          controller: limitCtrl,
          keyboardType: TextInputType.number,
          decoration: fieldDecoration(),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: FrostButton(
                tr(st.lang, 'common_save'),
                kind: BtnKind.primary,
                onPressed: () async {
                  final err = st.updateCustomer(
                    c,
                    name: nameCtrl.text,
                    phone: phoneCtrl.text,
                    creditLimit: double.tryParse(limitCtrl.text) ?? 0,
                  );
                  if (err != null) {
                    showToast(err);
                    return;
                  }
                  // updateCustomer mein address param nahi — yahin set kar do.
                  c.address = addressCtrl.text.trim();
                  await st.persist();
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FrostButton(
                tr(st.lang, 'common_cancel'),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

/// Khata row ki detail (edit modal ke subtitle ke liye).
String _ledgerDetail(AppState st, LedgerEntry e) {
  if (e.saleId.isNotEmpty) {
    final s = st.db.sales.where((x) => x.id == e.saleId).firstOrNull;
    if (s != null) {
      final due = s.total - s.paid;
      return trf(st.lang, 'khata_bill_note', {
        'd': rs(due),
        'n': s.number,
        'p': rs(s.paid),
        't': rs(s.total),
      });
    }
    return 'Bill${e.note.isNotEmpty ? '\n${e.note}' : ''}';
  }
  switch (e.type) {
    case 'payment':
      return 'Payment${e.method.isNotEmpty ? ' — ${e.method}' : ''}${e.note.isNotEmpty ? '\n${e.note}' : ''}';
    case 'discount':
      return 'Discount${e.note.isNotEmpty ? '\n${e.note}' : ''}';
    case 'extra':
      return 'Extra${e.note.isNotEmpty ? '\n${e.note}' : ''}';
    case 'udhaar':
      return e.productName.isNotEmpty
          ? e.productName
          : trf(st.lang, 'khata_credit_note', {
              'note': e.note.isNotEmpty ? '\n${e.note}' : '',
            });
    default:
      return e.note;
  }
}

/// Customer ke saare bills ka khulasa: kitne bills, kul kitna, kitna
/// mila, kitna baqaya.
String _ledgerSummary(AppState st, Customer c) {
  final bills = st.db.sales
      .where((s) => s.customerId == c.id && s.type != 'quotation')
      .toList();
  if (bills.isEmpty) return '';
  var total = 0.0, paid = 0.0;
  for (final s in bills) {
    total += s.total;
    paid += s.paid;
  }
  return trf(st.lang, 'khata_summary', {
    'd': rs(total - paid),
    'n': '${bills.length}',
    'p': rs(paid),
    's': bills.length > 1 ? 's' : '',
    't': rs(total),
  });
}

/// Ledger PNG sheet: poora ledger letterhead image ki tarah dikhao,
/// phir PNG save/share karo.
Future<void> _showLedgerPngSheet(
  BuildContext context,
  AppState st,
  Customer c,
) async {
  final boundaryKey = GlobalKey();
  await showAppModal<void>(
    context,
    Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Ledger — ${c.name}', style: oswaldStyle(size: 18)),
        const SizedBox(height: 6),
        Muted(tr(st.lang, 'khata_png_note'), size: 12),
        const SizedBox(height: 14),
        RepaintBoundary(
          key: boundaryKey,
          child: _LedgerImageCard(
            customer: c,
            sales: st.db.sales,
            profile: st.db.profile,
          ),
        ),
        const SizedBox(height: 14),
        FrostButton(
          tr(st.lang, 'khata_png_save'),
          kind: BtnKind.primary,
          block: true,
          onPressed: () async {
            final boundary =
                boundaryKey.currentContext?.findRenderObject()
                    as RenderRepaintBoundary?;
            if (boundary == null) {
              showToast(tr(st.lang, 'khata_ledger_fail'));
              return;
            }
            final image = await boundary.toImage(pixelRatio: 3.0);
            final byteData = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            if (byteData == null) return;
            final dir = await getTemporaryDirectory();
            final file = File('${dir.path}/Pak-Feroza-Ledger-${c.name}.png');
            await file.writeAsBytes(byteData.buffer.asUint8List());
            await Share.shareXFiles([
              XFile(file.path, mimeType: 'image/png'),
            ], text: 'Pak Feroza — Ledger (${c.name})');
            showToast(tr(st.lang, 'khata_png_done'));
          },
        ),
      ],
    ),
  );
}

/// Ledger ki image — template header, LEDGER heading, customer naam,
/// Date | Description | Quantity | Price per KG | Amount | Balance
/// table, Balance Due, Contact us, footer bar. Poori English.
class _LedgerImageCard extends StatelessWidget {
  final Customer customer;
  final List<Sale> sales;
  final CompanyProfile profile;
  const _LedgerImageCard({
    required this.customer,
    required this.sales,
    required this.profile,
  });

  @override
  Widget build(BuildContext context) {
    final st = context.read<AppState>();
    final c = customer;
    final rows = _ledgerRows(st, c);
    return Container(
      width: double.infinity,
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PfTemplateTop(),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const PfDocTitle('LEDGER', 'Customer Ledger Statement'),
                Text(
                  'Customer: ${c.name}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (c.phone.isNotEmpty)
                  Text(
                    'Phone: ${c.phone}',
                    style: const TextStyle(fontSize: 12),
                  ),
                if (c.address.isNotEmpty)
                  Text(
                    'Address: ${c.address}',
                    style: const TextStyle(fontSize: 12),
                  ),
                const SizedBox(height: 10),
                Table(
                  border: TableBorder.all(color: AppColors.line),
                  columnWidths: const {
                    0: FlexColumnWidth(1),
                    1: FlexColumnWidth(2.4),
                    2: FlexColumnWidth(1.1),
                    3: FlexColumnWidth(1),
                    4: FlexColumnWidth(1),
                    5: FlexColumnWidth(1),
                  },
                  children: [
                    TableRow(
                      decoration: const BoxDecoration(color: pfTableTeal),
                      children: [
                        _rlCell('Date', bold: true, header: true),
                        _rlCell('Description', bold: true, header: true),
                        _rlCell('Quantity', bold: true, header: true),
                        _rlCell(
                          'Price per KG',
                          bold: true,
                          right: true,
                          header: true,
                        ),
                        _rlCell(
                          'Amount',
                          bold: true,
                          right: true,
                          header: true,
                        ),
                        _rlCell(
                          'Balance',
                          bold: true,
                          right: true,
                          header: true,
                        ),
                      ],
                    ),
                    for (var i = 0; i < rows.length; i++)
                      TableRow(
                        decoration: BoxDecoration(
                          color: i.isOdd ? pfZebra : Colors.white,
                        ),
                        children: [
                          _rlCell(fmtDate(rows[i].e.date)),
                          _rlCell(_ledgerDetailEnglish(rows[i].e, sales)),
                          _rlCell(rows[i].qty),
                          _rlCell(rows[i].priceKg, right: true),
                          _rlCell(rows[i].amountText, right: true),
                          _rlCell(rs(rows[i].run), right: true, bold: true),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      'BALANCE DUE: ${rs(c.balance)}',
                      style: oswaldStyle(size: 16, color: AppColors.brand3),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                PfContactBlock(profile: profile),
              ],
            ),
          ),
          const PfTemplateBottom(),
        ],
      ),
    );
  }
}

Widget _rlCell(
  String text, {
  bool bold = false,
  bool right = false,
  bool header = false,
}) {
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    child: Text(
      text,
      textAlign: right
          ? TextAlign.right
          : (header ? TextAlign.center : TextAlign.left),
      style: TextStyle(
        fontSize: 11.5,
        color: header ? Colors.white : AppColors.ink,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      ),
    ),
  );
}

/// Ledger row ki English detail (PNG ke liye) — Opening Balance nahi.
String _ledgerDetailEnglish(LedgerEntry e, List<Sale> sales) {
  if (e.saleId.isNotEmpty) {
    final s = sales.where((x) => x.id == e.saleId).firstOrNull;
    if (s != null) {
      final products = e.productName.isNotEmpty
          ? e.productName
          : s.items.map((i) => i.name).join(', ');
      return 'Bill ${s.number} — $products';
    }
    return 'Bill${e.note.isNotEmpty ? ' — ${e.note}' : ''}';
  }
  switch (e.type) {
    case 'payment':
      return 'Payment${e.method.isNotEmpty ? ' — ${e.method}' : ''}${e.note.isNotEmpty ? ' — ${e.note}' : ''}';
    case 'discount':
      return 'Discount${e.note.isNotEmpty ? ' — ${e.note}' : ''}';
    case 'extra':
      return 'Extra Charge${e.note.isNotEmpty ? ' — ${e.note}' : ''}';
    case 'udhaar':
      return e.productName.isNotEmpty
          ? e.productName
          : (e.note.isNotEmpty ? e.note : 'Credit');
    default:
      return e.note;
  }
}

// ---------------- EXPENSES ----------------
/// Expenses: Entry Year 2026-27 ke 9 registers tabs mein (Petrol,
/// Purchase, Electricity-Networks, Gas Cylinder, Cargo Billti, Mess
/// Grocery, Other Expenses, Store Material, Transport Numbers) —
/// columns bilkul Excel jaise, Cash/Online payment, New Tab apne
/// columns ke saath. Upar chhoti patti: Total This Month + Cash + Online.
class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});
  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  String _month = monthStr(DateTime.now());
  int _regIndex = 0;

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final regIds = [
      for (final r in AppState.builtinRegisters) r.id,
      for (final t in st.expenseCustomTabs) t.id,
    ];
    if (_regIndex >= regIds.length) _regIndex = 0;
    final regId = regIds[_regIndex];
    final cols = st.registerColumns(regId);
    // Transport Numbers ek directory hai (naam/number) — mahine se
    // filter nahi hoti, saare numbers hamesha dikhte hain.
    final entries = st.registerEntries(
      regId,
      month: regId == 'transport' ? null : _month,
    );
    final regTotal = st.registerTotal(
      regId,
      month: regId == 'transport' ? null : _month,
    );
    final amountCol = cols.contains('Amount')
        ? 'Amount'
        : (cols.contains('Paid Amount') ? 'Paid Amount' : null);

    List<String>? footer;
    if (amountCol != null) {
      footer = List<String>.filled(cols.length + 1, '');
      final labelIdx = cols.indexWhere(
        (c) => c == 'Description' || c == 'Descriptions' || c == 'Name',
      );
      footer[(labelIdx >= 0 ? labelIdx : 0) + 1] = tr(st.lang, 'tbl_total');
      footer[cols.indexOf(amountCol) + 1] = rs(regTotal);
    }

    final table = entries.isEmpty
        ? AppCard(
            child: EmptyState(
              icon: Icons.account_balance_wallet,
              title: tr(st.lang, 'exp_none'),
              message: st.registerName(regId),
              actionLabel: tr(st.lang, 'exp_add_entry'),
              onAction: () => _showRegisterEntryForm(context, st, regId),
            ),
          )
        : AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LayoutBuilder(
                  builder: (ctx, constraints) {
                    final need = (cols.length + 1) * 104.0 + 84;
                    final w = need > constraints.maxWidth
                        ? need
                        : constraints.maxWidth;
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: w,
                        child: _RegisterTable(
                          cols: cols,
                          entries: entries,
                          footer: footer,
                          onEdit: (x) => _showRegisterEntryForm(
                            context,
                            st,
                            regId,
                            existing: x,
                          ),
                          onDelete: (x) async {
                            final ok = await confirmDeleteWithCode(
                              context,
                              st,
                              title: tr(st.lang, 'exp_delete_title'),
                              body: trf(st.lang, 'exp_delete_body', {
                                'a': rs(x.amount),
                                'c': x.category,
                                'd': fmtDate(x.date),
                              }),
                            );
                            if (ok) await st.deleteExpense(x);
                          },
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 6),
                Muted(tr(st.lang, 'exp_tap_edit_hint'), size: 12),
                if (st.expenseCustomTabs.any((t) => t.id == regId)) ...[
                  const SizedBox(height: 8),
                  FrostButton(
                    'Tab delete karo',
                    small: true,
                    kind: BtnKind.danger,
                    icon: Icons.delete,
                    onPressed: () async {
                      final tab = st.expenseCustomTabs
                          .where((t) => t.id == regId)
                          .firstOrNull;
                      if (tab == null) return;
                      final ok = await confirmDeleteWithCode(
                        context,
                        st,
                        title: 'Tab delete karo?',
                        body:
                            '“${tab.name}” tab aur us ki saari entries delete ho jayengi.',
                      );
                      if (ok) {
                        await st.deleteCustomTab(tab);
                        setState(() => _regIndex = 0);
                      }
                    },
                  ),
                ],
              ],
            ),
          );

    final monthTotal = st.expenseTotalFor(_month);
    var cash = 0.0, online = 0.0;
    for (final e in st.expensesForMonth(_month)) {
      final ch = e.paidChannel.isNotEmpty
          ? e.paidChannel
          : (e.values['Paid Channel'] ?? '');
      if (ch == 'Online') {
        online += e.amount;
      } else {
        cash += e.amount;
      }
    }
    final summary = SummaryStrip(
      items: [
        (
          label: tr(st.lang, 'exp_total_month'),
          value: rs(monthTotal),
          color: null,
        ),
        (label: tr(st.lang, 'exp_cash'), value: rs(cash), color: null),
        (label: tr(st.lang, 'exp_online'), value: rs(online), color: null),
      ],
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 110),
      children: [
        ScreenHeader(
          title: tr(st.lang, 'set_expenses'),
          subtitle: trf(st.lang, 'exp_month_total', {'t': rs(regTotal)}),
          actions: [
            FrostButton(
              tr(st.lang, 'prod_export_excel'),
              small: true,
              icon: Icons.table_view_outlined,
              onPressed: () => _exportRegisterExcel(
                  st, regId, cols, entries, regTotal),
            ),
            FrostButton(
              tr(st.lang, 'exp_add_entry'),
              kind: BtnKind.primary,
              small: true,
              icon: Icons.add,
              onPressed: () => _showRegisterEntryForm(context, st, regId),
            ),
          ],
        ),
        Row(
          children: [
            Flexible(
              flex: 3,
              child: _MonthSelector(
                month: _month,
                onChanged: (m) => setState(() => _month = m),
              ),
            ),
            Expanded(
              flex: 2,
              child: Text(
                '${st.registerName(regId)} · ${entries.length} entries',
                textAlign: TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: AppColors.ink2),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ChromeTabs(
          labels: [for (final id in regIds) st.registerName(id)],
          selected: _regIndex,
          onSelect: (i) => setState(() => _regIndex = i),
          onAdd: () async {
            final created = await _showNewTabModal(context, st);
            if (created) {
              setState(
                () => _regIndex =
                    AppState.builtinRegisters.length +
                    st.expenseCustomTabs.length -
                    1,
              );
            }
          },
          addTooltip: tr(st.lang, 'exp_new_tab'),
        ),
        const SizedBox(height: 12),
        summary,
        table,
      ],
    );
  }
  /// Register Excel (F3): chuna hua register tab + mahina export
  /// hota hai; raqam walay columns numbers mein aate hain.
  Future<void> _exportRegisterExcel(AppState st, String regId,
      List<String> cols, List<Expense> entries, double regTotal) async {
    Object? cellOf(Expense x, String col) {
      if (col == 'Amount' || col == 'Paid Amount') return x.amount;
      if (_isNumericCol(col)) {
        final v = double.tryParse(
            (x.values[col] ?? '').replaceAll(',', ''));
        if (v != null) return v;
      }
      final t = _regCell(st, x, col);
      return t == '—' ? null : t;
    }

    final bytes = buildTableXlsx(
      sheetName: st.registerName(regId),
      titleLines: [
        '${st.db.profile.shortName} — ${st.registerName(regId)}',
        if (regId != 'transport') 'Month: ${monthLabel(_month)}',
        'Date: ${fmtDate(todayStr())}',
      ],
      headers: ['SR', ...cols],
      rows: [
        for (var i = 0; i < entries.length; i++)
          [i + 1, for (final c in cols) cellOf(entries[i], c)],
      ],
      summaryRows: [
        ['Entries', entries.length],
        if (cols.contains('Amount') || cols.contains('Paid Amount'))
          ['Total (Rs)', regTotal],
      ],
      colWidths: [7, for (final c in cols) _regFlex(c) * 4.2],
    );
    await shareFile(
        bytes,
        'Pak-Feroza-${st.registerName(regId).replaceAll(' ', '-')}.xlsx',
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
  }
}

int _regFlex(String col) {
  switch (col) {
    case 'Description':
    case 'Descriptions':
    case 'Recharges Address':
      return 6;
    case 'Remarks':
      return 5;
    case 'Name':
    case 'City':
    case 'Number':
    case 'Receiver':
    case 'From/To':
      return 4;
    default:
      return 3;
  }
}

bool _isNumericCol(String col) =>
    col == 'Amount' ||
    col == 'Paid Amount' ||
    col == 'Qty' ||
    col == 'Qty/Ltr' ||
    col == 'Rate' ||
    col == 'Unit Price';

/// Register table ka cell: values se, purani entries par fallback
/// (Description = category, Remarks = note).
String _regCell(AppState st, Expense x, String col) {
  switch (col) {
    case 'Date':
      return fmtDate(x.date);
    case 'Bill Month':
      final v = x.values[col] ?? '';
      if (v.length >= 7) return monthLabel(v.substring(0, 7));
      return x.date.length >= 7 ? monthLabel(x.date.substring(0, 7)) : '—';
    case 'Amount':
    case 'Paid Amount':
      return rs(x.amount);
    case 'Paid Channel':
      final v = x.paidChannel.isNotEmpty
          ? x.paidChannel
          : (x.values[col] ?? '');
      return v.isEmpty ? '—' : v;
    case 'Description':
    case 'Descriptions':
      final v = x.values[col] ?? '';
      return v.isNotEmpty ? v : x.category;
    case 'Remarks':
      final v = x.values[col] ?? '';
      return v.isNotEmpty ? v : (x.note.isNotEmpty ? x.note : '—');
    default:
      final v = x.values[col] ?? '';
      return v.isEmpty ? '—' : v;
  }
}

/// Register table (spec style): SR chip | exact register columns |
/// edit/delete frosted squares. Paid Channel aur Paid pastel chips
/// mein, raqam bold navy right-aligned.
class _RegisterTable extends StatelessWidget {
  final List<String> cols;
  final List<Expense> entries;
  final List<String>? footer;
  final ValueChanged<Expense> onEdit;
  final ValueChanged<Expense> onDelete;
  const _RegisterTable({
    required this.cols,
    required this.entries,
    required this.footer,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final st = context.read<AppState>();
    final flexes = [1, for (final c in cols) _regFlex(c)];
    Widget cell(int col, Widget child) => Expanded(
      flex: flexes[col],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          border: col == 0
              ? null
              : const Border(left: BorderSide(color: AppColors.line)),
        ),
        child: child,
      ),
    );
    Widget txt(
      String t, {
      TextAlign align = TextAlign.left,
      bool bold = false,
      Color? color,
    }) => Text(
      t,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      textAlign: align,
      style: TextStyle(
        fontSize: 13.5,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
        color: color ?? AppColors.ink,
      ),
    );
    Widget valueCell(Expense x, String col) {
      final v = _regCell(st, x, col);
      switch (col) {
        case 'Paid Channel':
          return _channelChip(v == '—' ? '' : v);
        case 'Paid':
          return txt(
            v,
            bold: true,
            color: v == 'Yes' ? AppColors.ok : AppColors.accent,
          );
        case 'Amount':
        case 'Paid Amount':
          return txt(
            v,
            align: TextAlign.right,
            bold: true,
            color: AppColors.heading,
          );
        case 'Description':
        case 'Descriptions':
          return txt(v, bold: true, color: AppColors.heading);
        default:
          return txt(
            v,
            align: _isNumericCol(col) ? TextAlign.right : TextAlign.left,
            bold: _isNumericCol(col),
          );
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: const BoxDecoration(
              color: AppColors.tableHead,
              border: Border(bottom: BorderSide(color: AppColors.line)),
            ),
            child: Row(
              children: [
                cell(
                  0,
                  Text(
                    tr(st.lang, 'tbl_serial'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.heading,
                    ),
                  ),
                ),
                for (var c = 0; c < cols.length; c++)
                  cell(
                    c + 1,
                    Text(
                      cols[c],
                      textAlign: _isNumericCol(cols[c])
                          ? TextAlign.right
                          : TextAlign.left,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.heading,
                      ),
                    ),
                  ),
                const SizedBox(width: 84),
              ],
            ),
          ),
          for (var r = 0; r < entries.length; r++)
            InkWell(
              onTap: () => onEdit(entries[r]),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border(
                    top: BorderSide(
                      color: r == 0
                          ? Colors.transparent
                          : const Color(0xFFEDF2F9),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    cell(
                      0,
                      Align(
                        alignment: Alignment.centerLeft,
                        child: _srChip('${r + 1}'),
                      ),
                    ),
                    for (var c = 0; c < cols.length; c++)
                      cell(c + 1, valueCell(entries[r], cols[c])),
                    SizedBox(
                      width: 84,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _iconBtn(
                            Icons.edit,
                            () => onEdit(entries[r]),
                            tooltip: tr(st.lang, 'common_edit'),
                          ),
                          const SizedBox(width: 6),
                          _iconBtn(
                            Icons.delete_outline,
                            () => onDelete(entries[r]),
                            tooltip: tr(st.lang, 'common_delete'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (footer != null)
            Container(
              decoration: const BoxDecoration(
                color: AppColors.tableHead,
                border: Border(
                  top: BorderSide(color: AppColors.line, width: 1.2),
                ),
              ),
              child: Row(
                children: [
                  for (var c = 0; c < flexes.length; c++)
                    cell(
                      c,
                      txt(
                        c < footer!.length ? footer![c] : '',
                        align: c == 0
                            ? TextAlign.left
                            : (c - 1 < cols.length && _isNumericCol(cols[c - 1])
                                  ? TextAlign.right
                                  : TextAlign.left),
                        bold: true,
                        color: AppColors.heading,
                      ),
                    ),
                  const SizedBox(width: 84),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Register entry add/edit form: har column ka apna field —
/// Date/Bill Month picker, Paid Channel Cash/Online, Paid Yes/No,
/// Qty × Rate se Amount khud banta hai (Amount badla bhi ja sakta hai).
Future<void> _showRegisterEntryForm(
  BuildContext context,
  AppState st,
  String registerId, {
  Expense? existing,
}) async {
  final cols = st.registerColumns(registerId);
  final ctrls = {for (final col in cols) col: TextEditingController()};
  var channel = 'Cash';
  var paidYes = 'Yes';
  var date = DateTime.now();
  var amountTouched = false;
  final amountCol = cols.contains('Amount')
      ? 'Amount'
      : (cols.contains('Paid Amount') ? 'Paid Amount' : '');
  final qtyCol = cols.contains('Qty')
      ? 'Qty'
      : (cols.contains('Qty/Ltr') ? 'Qty/Ltr' : '');
  final rateCol = cols.contains('Rate')
      ? 'Rate'
      : (cols.contains('Unit Price') ? 'Unit Price' : '');

  if (existing != null) {
    date = DateTime.tryParse(existing.date) ?? date;
    channel = existing.paidChannel.isNotEmpty
        ? existing.paidChannel
        : (existing.values['Paid Channel'] ?? 'Cash');
    if (channel != 'Online') channel = 'Cash';
    paidYes = existing.values['Paid'] ?? 'Yes';
    for (final col in cols) {
      if (col == 'Date' ||
          col == 'Bill Month' ||
          col == 'Paid Channel' ||
          col == 'Paid') {
        continue;
      }
      if (col == 'Amount' || col == 'Paid Amount') {
        ctrls[col]!.text = _numText(existing.amount);
      } else if (col == 'Description' || col == 'Descriptions') {
        final v = existing.values[col] ?? '';
        ctrls[col]!.text = v.isNotEmpty ? v : existing.category;
      } else if (col == 'Remarks') {
        final v = existing.values[col] ?? '';
        ctrls[col]!.text = v.isNotEmpty ? v : existing.note;
      } else {
        ctrls[col]!.text = existing.values[col] ?? '';
      }
    }
  }

  await showAppModal<void>(
    context,
    StatefulBuilder(
      builder: (ctx, setM) {
        void autoAmount() {
          if (amountTouched ||
              amountCol.isEmpty ||
              qtyCol.isEmpty ||
              rateCol.isEmpty) {
            return;
          }
          final q = double.tryParse(ctrls[qtyCol]!.text) ?? 0;
          final r = double.tryParse(ctrls[rateCol]!.text) ?? 0;
          if (q > 0 && r > 0) ctrls[amountCol]!.text = _numText(q * r);
        }

        Widget fieldFor(String col) {
          switch (col) {
            case 'Date':
              return _DateField(
                label: col,
                date: date,
                onChanged: (d) => setM(() => date = d),
              );
            case 'Bill Month':
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FieldLabel(col),
                  InkWell(
                    onTap: () => _pickMonthModal(ctx, monthStr(date), (m) {
                      final parts = m.split('-');
                      setM(
                        () => date = DateTime(
                          int.tryParse(parts[0]) ?? date.year,
                          int.tryParse(parts[1]) ?? date.month,
                          1,
                        ),
                      );
                    }),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        border: Border.all(color: AppColors.line),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Expanded(child: Text(monthLabel(monthStr(date)))),
                          const Icon(
                            Icons.calendar_month,
                            size: 17,
                            color: AppColors.ink2,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            case 'Paid Channel':
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FieldLabel(col),
                  SegControl<String>(
                    options: const [('Cash', 'Cash'), ('Online', 'Online')],
                    value: channel,
                    onChanged: (v) => setM(() => channel = v),
                  ),
                ],
              );
            case 'Paid':
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FieldLabel(col),
                  SegControl<String>(
                    options: const [('Yes', 'Yes'), ('No', 'No')],
                    value: paidYes,
                    onChanged: (v) => setM(() => paidYes = v),
                  ),
                ],
              );
            case 'Amount':
            case 'Paid Amount':
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FieldLabel('$col (Rs)'),
                  TextField(
                    controller: ctrls[col],
                    keyboardType: TextInputType.number,
                    decoration: fieldDecoration(hint: '0'),
                    onChanged: (_) => setM(() => amountTouched = true),
                  ),
                ],
              );
            case 'Qty':
            case 'Qty/Ltr':
            case 'Rate':
            case 'Unit Price':
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FieldLabel(col),
                  TextField(
                    controller: ctrls[col],
                    keyboardType: TextInputType.number,
                    decoration: fieldDecoration(hint: '0'),
                    onChanged: (_) => setM(autoAmount),
                  ),
                ],
              );
            case 'Number':
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FieldLabel(col),
                  TextField(
                    controller: ctrls[col],
                    keyboardType: TextInputType.phone,
                    decoration: fieldDecoration(),
                  ),
                ],
              );
            default:
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FieldLabel(col),
                  TextField(
                    controller: ctrls[col],
                    decoration: fieldDecoration(),
                  ),
                ],
              );
          }
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${existing == null ? tr(st.lang, 'exp_add_entry') : tr(st.lang, 'exp_edit_title')} — ${st.registerName(registerId)}',
              style: oswaldStyle(size: 18),
            ),
            const SizedBox(height: 12),
            for (final col in cols) ...[
              fieldFor(col),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: FrostButton(
                    tr(st.lang, 'common_save'),
                    kind: BtnKind.primary,
                    onPressed: () {
                      final values = <String, String>{};
                      for (final col in cols) {
                        if (col == 'Date') {
                          values[col] = _ds(date);
                        } else if (col == 'Bill Month') {
                          values[col] = monthStr(date);
                        } else if (col == 'Paid Channel') {
                          values[col] = channel;
                        } else if (col == 'Paid') {
                          values[col] = paidYes;
                        } else {
                          values[col] = ctrls[col]!.text.trim();
                        }
                      }
                      final amount = amountCol.isEmpty
                          ? 0.0
                          : (double.tryParse(ctrls[amountCol]!.text) ?? 0);
                      if (amountCol.isNotEmpty && amount <= 0) {
                        showToast(tr(st.lang, 'store_amount_positive'));
                        return;
                      }
                      final entryDate = cols.contains('Bill Month')
                          ? '${monthStr(date)}-01'
                          : _ds(date);
                      final pc = cols.contains('Paid Channel') ? channel : '';
                      final err = existing == null
                          ? st.addRegisterEntry(
                              registerId,
                              entryDate,
                              values,
                              amount,
                              pc,
                            )
                          : st.updateRegisterEntry(
                              existing,
                              entryDate,
                              values,
                              amount,
                              pc,
                            );
                      if (err != null) {
                        showToast(err);
                      } else {
                        Navigator.of(ctx).pop();
                      }
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FrostButton(
                    tr(st.lang, 'common_cancel'),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ),
              ],
            ),
            if (existing != null) ...[
              const SizedBox(height: 10),
              FrostButton(
                tr(st.lang, 'common_delete'),
                kind: BtnKind.danger,
                block: true,
                icon: Icons.delete,
                onPressed: () async {
                  final ok = await confirmDeleteWithCode(
                    ctx,
                    st,
                    title: tr(st.lang, 'exp_delete_title'),
                    body: trf(st.lang, 'exp_delete_body', {
                      'a': rs(existing.amount),
                      'c': existing.category,
                      'd': fmtDate(existing.date),
                    }),
                  );
                  if (ok) {
                    await st.deleteExpense(existing);
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  }
                },
              ),
            ],
          ],
        );
      },
    ),
  );
}

/// New Tab: naam + standard columns mein se chuno, apna column bhi
/// add kar sakte ho. Returns true jab tab ban gaya.
Future<bool> _showNewTabModal(BuildContext context, AppState st) async {
  const standard = [
    'Date',
    'Description',
    'Qty',
    'Rate',
    'Unit Price',
    'Amount',
    'Paid Channel',
    'Remarks',
    'Bill Month',
    'Paid Amount',
    'Recharges Address',
    'Billti No',
    'Receiver',
    'From/To',
    'Invoice No.',
    'Bilti No',
    'Name',
    'City',
    'Number',
    'Paid',
  ];
  final selected = <String>{
    'Date',
    'Description',
    'Amount',
    'Paid Channel',
    'Remarks',
  };
  final customCols = <String>[];
  final nameCtrl = TextEditingController();
  final ownCtrl = TextEditingController();
  var created = false;
  await showAppModal<void>(
    context,
    StatefulBuilder(
      builder: (ctx, setM) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(tr(st.lang, 'exp_new_tab'), style: oswaldStyle(size: 18)),
          const SizedBox(height: 12),
          FieldLabel(tr(st.lang, 'exp_tab_name')),
          TextField(controller: nameCtrl, decoration: fieldDecoration()),
          const SizedBox(height: 12),
          FieldLabel(tr(st.lang, 'exp_choose_columns')),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final col in [...standard, ...customCols])
                FrostChip(
                  label: col,
                  selected: selected.contains(col),
                  onTap: () => setM(() {
                    if (selected.contains(col)) {
                      selected.remove(col);
                    } else {
                      selected.add(col);
                    }
                  }),
                ),
            ],
          ),
          const SizedBox(height: 12),
          FieldLabel(tr(st.lang, 'exp_add_column')),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: ownCtrl,
                  decoration: fieldDecoration(),
                ),
              ),
              const SizedBox(width: 8),
              FrostButton(
                tr(st.lang, 'common_add'),
                small: true,
                icon: Icons.add,
                onPressed: () {
                  final v = ownCtrl.text.trim();
                  if (v.isEmpty) return;
                  setM(() {
                    if (!standard.contains(v) && !customCols.contains(v)) {
                      customCols.add(v);
                    }
                    selected.add(v);
                    ownCtrl.clear();
                  });
                },
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FrostButton(
                  tr(st.lang, 'common_save'),
                  kind: BtnKind.primary,
                  onPressed: () {
                    final cols = [
                      for (final c in [...standard, ...customCols])
                        if (selected.contains(c)) c,
                    ];
                    if (nameCtrl.text.trim().isEmpty) {
                      showToast(tr(st.lang, 'common_name_required'));
                      return;
                    }
                    if (cols.isEmpty) {
                      showToast(tr(st.lang, 'exp_choose_columns'));
                      return;
                    }
                    final err = st.addCustomTab('expense', nameCtrl.text, cols);
                    if (err != null) {
                      showToast(err);
                      return;
                    }
                    created = true;
                    Navigator.of(ctx).pop();
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FrostButton(
                  tr(st.lang, 'common_cancel'),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
  return created;
}

// ---------------- REPORT ----------------
/// Month Report (change #1 fix): Scaffold + ScreenHeader(showBack)
/// ke saath khulti hai — back hamesha kaam karta hai. Cards: Total
/// Sales / Total Kharcha / Munafa / Baqaya Lena Hai, Daily Sales
/// graph, Top Products, Expenses Summary, PDF/Excel. Purani tafseel
/// (profit split, top customers, product-wise munafa, kharchay)
/// neeche cards mein rehti hai.
class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});
  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final month = st.reportMonth;
    final r = st.reportFor(month);
    final top = st.topCustomers();
    final prodAll = st.productProfitAllTime();
    final wide = _isWide(context);

    final topProducts = [...r.perProd]
      ..sort((a, b) => (b['rev'] as double).compareTo(a['rev'] as double));
    final prevR = st.reportFor(_shiftMonth(month, -1));
    final dueParties = st.db.customers.where((c) => c.balance > 0).length;
    final daily = st.dailySales(month);
    final dailyLabels = [
      for (var i = 0; i < daily.length; i++)
        (i == 0 || (i + 1) % 5 == 0 || i == daily.length - 1) ? '${i + 1}' : '',
    ];

    final dailyCard = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bar_chart, size: 22, color: AppColors.navy2),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr(st.lang, 'report_daily_sales'),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.heading,
                      ),
                    ),
                    Text(
                      monthLabel(month),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Pill.blue(rs(daily.fold(0.0, (a, b) => a + b))),
            ],
          ),
          const SizedBox(height: 14),
          _SpecBars(values: daily, height: 148, labels: dailyLabels),
        ],
      ),
    );

    final topProductsCard = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CardTitle(
            tr(st.lang, 'report_top_products'),
            icon: Icons.emoji_events,
          ),
          if (topProducts.isEmpty)
            EmptyState(
              icon: Icons.shopping_cart,
              title: tr(st.lang, 'report_no_month_sales'),
            )
          else
            _TopProductsTable(products: topProducts),
        ],
      ),
    );

    final expRegs = [
      ...AppState.builtinRegisters.map((e) => (id: e.id, name: e.name)),
      for (final t in st.expenseCustomTabs) (id: t.id, name: t.name),
    ].where((reg) => st.registerTotal(reg.id, month: month) > 0).toList();
    final expSummaryCard = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CardTitle(
            tr(st.lang, 'report_expenses_summary'),
            icon: Icons.account_balance_wallet,
          ),
          if (r.exps.isEmpty)
            EmptyState(
              icon: Icons.wallet,
              title: tr(st.lang, 'report_no_month_exp'),
            )
          else ...[
            ExcelTable(
              headers: [
                tr(st.lang, 'tbl_serial'),
                'Register',
                tr(st.lang, 'tbl_amount'),
              ],
              flexes: const [1, 5, 3],
              numericCols: const {0, 2},
              rows: [
                for (var i = 0; i < expRegs.length; i++)
                  [
                    '${i + 1}',
                    expRegs[i].name,
                    rs(st.registerTotal(expRegs[i].id, month: month)),
                  ],
              ],
              footer: ['', tr(st.lang, 'report_total_kharcha'), rs(r.totalExp)],
              onRowTap: (_) {
                st.setTab(AppState.tabExpenses);
                Navigator.of(context).maybePop();
              },
            ),
          ],
        ],
      ),
    );

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 110),
        children: [
          ScreenHeader(
            title: 'Month Report',
            subtitle:
                '${monthLabel(month)} · ${tr(st.lang, 'settings_month_report_sub')}',
            showBack: true,
            actions: [
              if (wide) ...[
                FrostButton(
                  'Report PDF',
                  small: true,
                  kind: BtnKind.primary,
                  icon: Icons.picture_as_pdf,
                  onPressed: () async {
                    final logo = await _loadLogo(context);
                    final bytes = await buildReportPdf(
                      r,
                      logo,
                      profile: st.db.profile,
                    );
                    await sharePdf(bytes, 'Pak-Feroza-Report-${r.month}.pdf');
                  },
                ),
                const SizedBox(width: 6),
                FrostButton(
                  'Excel',
                  small: true,
                  kind: BtnKind.primary,
                  icon: Icons.table_chart,
                  onPressed: () async {
                    final bytes = _buildReportXlsx(r, st);
                    await shareFile(
                      bytes,
                      'Pak-Feroza-Report-${r.month}.xlsx',
                      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
                    );
                  },
                ),
              ],
            ],
          ),
          _MonthSelector(
            month: month,
            onChanged: (m) {
              st.reportMonth = m;
              st.refresh();
            },
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (ctx, constraints) {
              final cols = constraints.maxWidth >= 900 ? 4 : 2;
              final w = (constraints.maxWidth - (cols - 1) * 10) / cols;
              final statH = cols == 4 ? 130.0 : 156.0;
              final salePct = _pctText(r.totalSale, prevR.totalSale);
              final expPct = _pctText(r.totalExp, prevR.totalExp);
              final profitPct = _pctText(r.netRealised, prevR.netRealised);
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  SizedBox(
                    width: w,
                    height: statH,
                    child: StatCard(
                      icon: Icons.shopping_cart,
                      label: tr(st.lang, 'report_total_sales'),
                      value: rs(r.totalSale),
                      chip: salePct,
                      sub: salePct == null ? monthLabel(month) : null,
                    ),
                  ),
                  SizedBox(
                    width: w,
                    height: statH,
                    child: StatCard(
                      icon: Icons.wallet,
                      label: tr(st.lang, 'report_total_kharcha'),
                      value: rs(r.totalExp),
                      chip: expPct,
                      chipBg: AppColors.wash,
                      chipFg: AppColors.navy2,
                      sub: expPct == null ? monthLabel(month) : null,
                    ),
                  ),
                  SizedBox(
                    width: w,
                    height: statH,
                    child: StatCard(
                      icon: Icons.trending_up,
                      label: tr(st.lang, 'report_munafa'),
                      value: rs(r.netRealised),
                      valueColor: AppColors.ok,
                      chip: profitPct,
                      sub: profitPct == null ? monthLabel(month) : null,
                    ),
                  ),
                  SizedBox(
                    width: w,
                    height: statH,
                    child: StatCard(
                      icon: Icons.schedule,
                      label: tr(st.lang, 'report_baqaya_lena'),
                      value: rs(r.due),
                      valueColor: r.due > 0
                          ? AppColors.warn
                          : AppColors.ok,
                      chip: r.due > 0 ? null : tr(st.lang, 'khata_clear'),
                      sub: r.due > 0 ? '$dueParties customers' : null,
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Column(children: [dailyCard, topProductsCard])),
                const SizedBox(width: 12),
                SizedBox(width: 320, child: expSummaryCard),
              ],
            )
          else ...[
            dailyCard,
            topProductsCard,
            expSummaryCard,
          ],
          // ---- Purani tafseel (old features stay) ----
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CardTitle(tr(st.lang, 'report_by_product')),
                LayoutBuilder(
                  builder: (ctx, constraints) {
                    final cols = constraints.maxWidth >= 700 ? 3 : 2;
                    final w = (constraints.maxWidth - (cols - 1) * 10) / cols;
                    Widget tile(
                      String label,
                      String value, {
                      Color? color,
                      IconData icon = Icons.payments,
                      bool peach = false,
                    }) => SizedBox(
                      width: w,
                      height: cols >= 3 ? 118 : 142,
                      child: StatCard(
                        label: label,
                        value: value,
                        valueColor: color,
                        icon: icon,
                        peachIcon: peach,
                      ),
                    );
                    return Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        tile(
                          tr(st.lang, 'report_purchase'),
                          rs(r.totalCost),
                          icon: Icons.shopping_bag,
                          peach: true,
                        ),
                        tile(
                          tr(st.lang, 'home_profit_received'),
                          rs(r.grossRealised),
                          color: AppColors.ok,
                          icon: Icons.check_circle,
                        ),
                        tile(
                          tr(st.lang, 'report_profit_pending'),
                          rs(r.grossPending),
                          color: AppColors.warn,
                          icon: Icons.schedule,
                          peach: true,
                        ),
                        tile(
                          tr(st.lang, 'report_real_profit'),
                          rs(r.netRealised),
                          color: AppColors.ok,
                          icon: Icons.trending_up,
                        ),
                        tile(
                          tr(st.lang, 'report_credit_due'),
                          rs(r.due),
                          color: AppColors.warn,
                          icon: Icons.account_balance_wallet,
                          peach: true,
                        ),
                        tile(
                          'Kul munafa (kharchay ke baad)',
                          rs(r.net),
                          icon: Icons.bar_chart,
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 8),
                Muted(tr(st.lang, 'report_profit_note'), size: 12),
                Muted(
                  trf(st.lang, 'report_counts', {
                    'b': '${r.billsCount}',
                    'q': '${r.quotsCount}',
                  }),
                  size: 12,
                ),
              ],
            ),
          ),
          if (r.noCost)
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Text.rich(
                TextSpan(
                  style: const TextStyle(fontSize: 12, color: AppColors.warn),
                  children: [
                    const TextSpan(
                      text: 'Note: ',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    TextSpan(text: tr(st.lang, 'report_cost_warning')),
                  ],
                ),
              ),
            ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CardTitle(tr(st.lang, 'report_by_product')),
                if (r.perProd.isEmpty)
                  EmptyState(
                    icon: Icons.shopping_cart,
                    title: tr(st.lang, 'report_no_month_sales'),
                  )
                else
                  ExcelTable(
                    headers: [
                      tr(st.lang, 'tbl_serial'),
                      'Product',
                      'Qty',
                      'Sale',
                      tr(st.lang, 'common_purchase'),
                      tr(st.lang, 'common_profit'),
                    ],
                    flexes: const [1, 5, 2, 3, 3, 3],
                    numericCols: const {0, 2, 3, 4, 5},
                    rows: [
                      for (var i = 0; i < r.perProd.length; i++)
                        [
                          '${i + 1}',
                          r.perProd[i]['name'] as String,
                          '${r.perProd[i]['qty']}',
                          rs(r.perProd[i]['rev'] as double),
                          rs(r.perProd[i]['cost'] as double),
                          rs(
                            (r.perProd[i]['rev'] as double) -
                                (r.perProd[i]['cost'] as double),
                          ),
                        ],
                    ],
                  ),
              ],
            ),
          ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CardTitle(tr(st.lang, 'report_top_customers')),
                if (top.isEmpty)
                  EmptyState(
                    icon: Icons.people,
                    title: tr(st.lang, 'report_no_top_customers'),
                  )
                else
                  ExcelTable(
                    headers: [
                      tr(st.lang, 'tbl_serial'),
                      'Customer',
                      'Bills',
                      tr(st.lang, 'report_baqaya_lena'),
                      'Total',
                    ],
                    flexes: const [1, 5, 2, 3, 3],
                    numericCols: const {0, 2, 3, 4},
                    rows: [
                      for (var i = 0; i < top.length; i++)
                        [
                          '${i + 1}',
                          top[i]['name'] as String,
                          '${top[i]['bills']}',
                          rs(top[i]['due'] as double),
                          rs(top[i]['total'] as double),
                        ],
                    ],
                  ),
              ],
            ),
          ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CardTitle(tr(st.lang, 'report_profit_by_product')),
                if (prodAll.isEmpty)
                  EmptyState(
                    icon: Icons.bar_chart,
                    title: tr(st.lang, 'sale_none'),
                  )
                else
                  ExcelTable(
                    headers: [
                      tr(st.lang, 'tbl_serial'),
                      'Product',
                      'Qty',
                      'Sale',
                      tr(st.lang, 'common_purchase'),
                      tr(st.lang, 'common_profit'),
                    ],
                    flexes: const [1, 5, 2, 3, 3, 3],
                    numericCols: const {0, 2, 3, 4, 5},
                    rows: [
                      for (var i = 0; i < prodAll.length; i++)
                        [
                          '${i + 1}',
                          prodAll[i]['name'] as String,
                          '${prodAll[i]['qty']}',
                          rs(prodAll[i]['rev'] as double),
                          rs(prodAll[i]['cost'] as double),
                          rs(
                            (prodAll[i]['rev'] as double) -
                                (prodAll[i]['cost'] as double),
                          ),
                        ],
                    ],
                  ),
              ],
            ),
          ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CardTitle(tr(st.lang, 'report_month_exp')),
                if (r.exps.isEmpty)
                  EmptyState(
                    icon: Icons.wallet,
                    title: tr(st.lang, 'report_no_month_exp'),
                  )
                else
                  ExcelTable(
                    headers: [
                      tr(st.lang, 'tbl_serial'),
                      tr(st.lang, 'tbl_date'),
                      'Register',
                      tr(st.lang, 'tbl_desc'),
                      tr(st.lang, 'tbl_amount'),
                    ],
                    flexes: const [1, 3, 4, 6, 3],
                    numericCols: const {0, 4},
                    rows: [
                      for (var i = 0; i < r.exps.length; i++)
                        [
                          '${i + 1}',
                          fmtDate(r.exps[i].date),
                          st.registerName(st.effectiveRegister(r.exps[i])),
                          '${r.exps[i].category}${r.exps[i].note.isNotEmpty ? ' — ${r.exps[i].note}' : ''}',
                          rs(r.exps[i].amount),
                        ],
                    ],
                    footer: [
                      '',
                      '',
                      '',
                      tr(st.lang, 'tbl_total'),
                      rs(r.totalExp),
                    ],
                  ),
              ],
            ),
          ),
          Row(
            children: [
              Expanded(
                child: FrostButton(
                  tr(st.lang, 'report_print'),
                  kind: BtnKind.primary,
                  icon: Icons.picture_as_pdf,
                  onPressed: () async {
                    final logo = await _loadLogo(context);
                    final bytes = await buildReportPdf(
                      r,
                      logo,
                      profile: st.db.profile,
                    );
                    await sharePdf(bytes, 'Pak-Feroza-Report-${r.month}.pdf');
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FrostButton(
                  'Excel (.xlsx)',
                  kind: BtnKind.primary,
                  icon: Icons.table_chart,
                  onPressed: () async {
                    final bytes = _buildReportXlsx(r, st);
                    await shareFile(
                      bytes,
                      'Pak-Feroza-Report-${r.month}.xlsx',
                      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
                    );
                  },
                ),
              ),
            ],
          ),
        ],
        ),
      ),
    );
  }
}

/// Top Products table (spec style): SR chip | Product | Qty | Sale |
/// Munafa — pehle 5 products.
class _TopProductsTable extends StatelessWidget {
  final List<Map<String, dynamic>> products;
  const _TopProductsTable({required this.products});

  @override
  Widget build(BuildContext context) {
    final st = context.read<AppState>();
    const flexes = [1, 5, 2, 3, 3];
    Widget cell(int col, Widget child) => Expanded(
      flex: flexes[col],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
        decoration: BoxDecoration(
          border: Border(
            right: col == flexes.length - 1
                ? BorderSide.none
                : const BorderSide(color: AppColors.line),
          ),
        ),
        child: child,
      ),
    );
    Widget head(String t, {bool right = false}) => Text(
      t,
      textAlign: right ? TextAlign.right : TextAlign.left,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppColors.heading,
      ),
    );
    Widget txt(
      String t, {
      TextAlign align = TextAlign.left,
      bool bold = false,
      Color? color,
    }) => Text(
      t,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: align,
      style: TextStyle(
        fontSize: 13.5,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
        color: color ?? AppColors.ink,
      ),
    );
    final shown = products.length > 5 ? products.sublist(0, 5) : products;
    final table = Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: const BoxDecoration(
              color: AppColors.tableHead,
              border: Border(bottom: BorderSide(color: AppColors.line)),
            ),
            child: Row(
              children: [
                cell(0, head(tr(st.lang, 'tbl_serial'))),
                cell(1, head('Product')),
                cell(2, head('Qty', right: true)),
                cell(3, head('Sale', right: true)),
                cell(4, head(tr(st.lang, 'common_profit'), right: true)),
              ],
            ),
          ),
          for (var i = 0; i < shown.length; i++)
            Container(
              decoration: BoxDecoration(
                color: i.isOdd ? AppColors.zebra : Colors.white,
                border: Border(
                  top: BorderSide(
                    color: i == 0 ? Colors.transparent : AppColors.line,
                  ),
                ),
              ),
              child: Row(
                children: [
                  cell(
                    0,
                    txt('${i + 1}', bold: true, color: AppColors.heading),
                  ),
                  cell(
                    1,
                    txt(
                      shown[i]['name'] as String,
                      bold: true,
                      color: AppColors.heading,
                    ),
                  ),
                  cell(2, txt('${shown[i]['qty']}', align: TextAlign.right)),
                  cell(
                    3,
                    txt(
                      rs(shown[i]['rev'] as double),
                      align: TextAlign.right,
                      bold: true,
                      color: AppColors.heading,
                    ),
                  ),
                  cell(
                    4,
                    txt(
                      rs(
                        (shown[i]['rev'] as double) -
                            (shown[i]['cost'] as double),
                      ),
                      align: TextAlign.right,
                      bold: true,
                      color: AppColors.ok,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 560) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(width: 560, child: table),
          );
        }
        return table;
      },
    );
  }
}

// ---------- Month Report Excel (.xlsx) ----------}

// ---------- Month Report Excel (.xlsx) ----------
// xlsx.dart ke buildZip se banta hai; saare cells center-aligned
// (change #6), headings proper, dates apni jagah.

String _xEsc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

String _xCol(int i) {
  var s = '';
  var n = i;
  do {
    s = String.fromCharCode(65 + (n % 26)) + s;
    n = n ~/ 26 - 1;
  } while (n >= 0);
  return s;
}

String _xCell(int col, int row, Object? value, {int style = 0}) {
  final ref = '${_xCol(col)}$row';
  if (value == null) return '<c r="$ref" s="$style"/>';
  if (value is num) {
    final v = value == value.truncateToDouble() ? '${value.toInt()}' : '$value';
    return '<c r="$ref" s="$style"><v>$v</v></c>';
  }
  return '<c r="$ref" s="$style" t="inlineStr"><is><t>${_xEsc(value.toString())}</t></is></c>';
}

const _reportStylesXml =
    '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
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

Uint8List _buildReportXlsx(ReportData r, AppState st) {
  final rows = <List<Object?>>[];
  final headerRows = <int>{};
  void addHeader(List<Object?> row) {
    rows.add(row);
    headerRows.add(rows.length); // 1-based row number
  }

  rows.add(['${st.db.profile.shortName} — Month Report']);
  rows.add([monthLabel(r.month)]);
  rows.add(['Date: ${fmtDate(todayStr())}']);
  rows.add([]);
  addHeader(['Summary', 'Amount (Rs)']);
  rows.add(['Total Sales', r.totalSale]);
  rows.add(['Total Kharcha', r.totalExp]);
  rows.add(['Munafa (Profit) — mila hua', r.netRealised]);
  rows.add(['Baqaya Lena Hai', r.due]);
  rows.add(['Maal ki khareed (cost)', r.totalCost]);
  rows.add(['Mila hua munafa', r.grossRealised]);
  rows.add(['Baqaya munafa', r.grossPending]);
  rows.add(['Bills + Invoices', r.billsCount]);
  rows.add(['Quotations', r.quotsCount]);
  rows.add([]);
  addHeader(['SR', 'Product', 'Qty', 'Sale (Rs)', 'Profit (Rs)']);
  final prods = [...r.perProd]
    ..sort((a, b) => (b['rev'] as double).compareTo(a['rev'] as double));
  for (var i = 0; i < prods.length; i++) {
    rows.add([
      i + 1,
      prods[i]['name'] as String,
      prods[i]['qty'] as int,
      prods[i]['rev'] as double,
      (prods[i]['rev'] as double) - (prods[i]['cost'] as double),
    ]);
  }
  rows.add([]);
  addHeader(['Expenses Summary', 'Amount (Rs)']);
  for (final reg in [
    ...AppState.builtinRegisters.map((e) => (id: e.id, name: e.name)),
    for (final t in st.expenseCustomTabs) (id: t.id, name: t.name),
  ]) {
    final t = st.registerTotal(reg.id, month: r.month);
    if (t > 0) rows.add([reg.name, t]);
  }
  rows.add(['Total Kharcha', r.totalExp]);
  rows.add([]);
  addHeader(['Date', 'Daily Sales (Rs)']);
  final daily = st.dailySales(r.month);
  for (var i = 0; i < daily.length; i++) {
    rows.add([
      fmtDate('${r.month}-${(i + 1).toString().padLeft(2, '0')}'),
      daily[i],
    ]);
  }

  final sheet = StringBuffer();
  sheet.writeln('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>');
  sheet.writeln(
    '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">',
  );
  sheet.writeln(
    '<cols><col min="1" max="1" width="30"/><col min="2" max="2" width="18"/><col min="3" max="3" width="12"/><col min="4" max="4" width="16"/><col min="5" max="5" width="16"/></cols>',
  );
  sheet.writeln('<sheetData>');
  for (var ri = 0; ri < rows.length; ri++) {
    final row = rows[ri];
    final rowNum = ri + 1;
    final isHeader = headerRows.contains(rowNum);
    final cells = <String>[];
    for (var col = 0; col < row.length; col++) {
      final v = row[col];
      var style = 0;
      if (isHeader) {
        style = 1;
      } else if (v is num) {
        style = row.length == 2 ? 3 : 2;
      }
      cells.add(_xCell(col, rowNum, v, style: style));
    }
    sheet.writeln('<row r="$rowNum">${cells.join()}</row>');
  }
  sheet.writeln('</sheetData>');
  sheet.writeln('</worksheet>');

  const contentTypes =
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/></Types>''';
  const rels = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>''';
  const workbook = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="Month Report" sheetId="1" r:id="rId1"/></sheets></workbook>''';
  const workbookRels =
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/><Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>''';

  return buildZip({
    '[Content_Types].xml': utf8.encode(contentTypes),
    '_rels/.rels': utf8.encode(rels),
    'xl/workbook.xml': utf8.encode(workbook),
    'xl/_rels/workbook.xml.rels': utf8.encode(workbookRels),
    'xl/worksheets/sheet1.xml': utf8.encode(sheet.toString()),
    'xl/styles.xml': utf8.encode(_reportStylesXml),
  });
}
