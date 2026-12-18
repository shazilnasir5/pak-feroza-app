// Arif Account (build #11 change #15) — alag section.
// Tabs: Amount Transfer | Weight Summary | Arif Report | custom tabs.
// Excel sheets jaisa saaf hisaab: transfers, weight summary ke saath
// "Point to be Noted", mahine ki daily reports. Naam har jagah
// manually likhe jate hain (suggestions sirf madad ke liye).
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../helpers.dart';
import '../lang.dart';
import '../models.dart';
import '../pdf_docs.dart';
import '../store.dart';
import '../theme.dart';
import 'security.dart';
import 'xlsx.dart';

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

/// Saada square icon button (table actions).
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

/// Spec table shell: halka-neela header, safed rows, footer strip.
Widget _specTable({
  required List<Widget> headerCells,
  required List<Widget> rows,
  Widget? footer,
  double minWidth = 0,
}) {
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
          child: Row(children: headerCells),
        ),
        ...rows,
        if (footer != null)
          Container(
            decoration: const BoxDecoration(
              color: AppColors.tableHead,
              border: Border(
                top: BorderSide(color: AppColors.line, width: 1.2),
              ),
            ),
            child: footer,
          ),
      ],
    ),
  );
  if (minWidth <= 0) return table;
  return LayoutBuilder(
    builder: (ctx, constraints) {
      final w = constraints.maxWidth < minWidth
          ? minWidth
          : constraints.maxWidth;
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(width: w, child: table),
      );
    },
  );
}

Widget _headCell(String t, {bool right = false, bool center = false}) => Text(
  t,
  textAlign: center
      ? TextAlign.center
      : (right ? TextAlign.right : TextAlign.left),
  style: const TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.heading,
  ),
);

Widget _txtCell(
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

Widget _cellWrap(int flex, Widget child) => Expanded(
  flex: flex,
  child: Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
    decoration: const BoxDecoration(
      border: Border(left: BorderSide(color: AppColors.line)),
    ),
    child: child,
  ),
);

Widget _rowWrap(int index, VoidCallback onTap, List<Widget> cells) => InkWell(
  onTap: onTap,
  child: Container(
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border(
        top: BorderSide(
          color: index == 0 ? Colors.transparent : const Color(0xFFEDF2F9),
        ),
      ),
    ),
    child: Row(children: cells),
  ),
);

class ArifScreen extends StatefulWidget {
  const ArifScreen({super.key});
  @override
  State<ArifScreen> createState() => _ArifScreenState();
}

class _ArifScreenState extends State<ArifScreen> {
  int _tab = 0; // 0 transfers, 1 summary, 2 report, 3+ custom
  String _reportMonth = monthStr(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final custom = st.arifCustomTabs;
    final totalTabs = 3 + custom.length;
    if (_tab >= totalTabs) _tab = totalTabs - 1;
    final wide = MediaQuery.of(context).size.width >= 900;
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 110),
      children: [
        ScreenHeader(
          title: tr(st.lang, 'arif_title'),
          subtitle: '${tr(st.lang, 'arif_advance')}: ${rs(st.arifAdvance)}',
          actions: [
            FrostButton(
              tr(st.lang, 'prod_export_excel'),
              small: true,
              icon: Icons.table_view_outlined,
              onPressed: () => _exportArifExcel(st, custom),
            ),
            if (_tab == 0)
              FrostButton(
                tr(st.lang, 'arif_add_transfer'),
                icon: Icons.add,
                kind: BtnKind.primary,
                small: true,
                onPressed: () => _transferForm(context, st),
              ),
            if (_tab == 1)
              FrostButton(
                tr(st.lang, 'arif_add_row'),
                icon: Icons.add,
                kind: BtnKind.primary,
                small: true,
                onPressed: () => _summaryForm(context, st),
              ),
            if (_tab == 2)
              FrostButton(
                tr(st.lang, 'arif_add_report'),
                icon: Icons.add,
                kind: BtnKind.primary,
                small: true,
                onPressed: () => _reportForm(context, st),
              ),
            if (_tab >= 3)
              FrostButton(
                tr(st.lang, 'common_add'),
                icon: Icons.add,
                kind: BtnKind.primary,
                small: true,
                onPressed: () =>
                    _customEntryForm(context, st, custom[_tab - 3]),
              ),
          ],
        ),
        ChromeTabs(
          labels: [
            tr(st.lang, 'arif_transfers'),
            tr(st.lang, 'arif_summary'),
            tr(st.lang, 'arif_report'),
            for (final t in custom) t.name,
          ],
          selected: _tab,
          onSelect: (i) => setState(() => _tab = i),
          onAdd: () => _newTabForm(context, st),
          addTooltip: tr(st.lang, 'exp_new_tab'),
        ),
        const SizedBox(height: 12),
        if (_tab == 0) _transfersTab(context, st, wide),
        if (_tab == 1) _summaryTab(context, st, wide),
        if (_tab == 2) _reportTab(context, st, wide),
        if (_tab >= 3) _customTab(context, st, custom[_tab - 3]),
      ],
    );
  }

  String _kg(double v) =>
      v == v.roundToDouble() ? '${v.toInt()}' : v.toStringAsFixed(1);

  /// Arif Excel (F3): jo tab khula hai wahi export hota hai.
  Future<void> _exportArifExcel(AppState st, List<CustomTab> custom) async {
    final title = '${st.db.profile.shortName} — Arif Account';
    final today = 'Date: ${fmtDate(todayStr())}';
    late final List<int> bytes;
    late final String fileName;
    if (_tab == 0) {
      final transfers = st.db.arifTransfers.toList()
        ..sort((a, b) => a.date.compareTo(b.date));
      bytes = buildTableXlsx(
        sheetName: 'Amount Transfer',
        titleLines: [title, 'Amount Transfer', today],
        headers: const [
          'SR',
          'Date',
          'From/To',
          'Channel',
          'Amount Paid (Rs)',
          'Remarks',
        ],
        rows: [
          for (var i = 0; i < transfers.length; i++)
            [
              i + 1,
              fmtDate(transfers[i].date),
              transfers[i].fromTo,
              transfers[i].channel,
              transfers[i].amount,
              transfers[i].remarks.isEmpty ? null : transfers[i].remarks,
            ],
        ],
        summaryRows: [
          ['Total Transferred (Rs)', st.arifTotalTransferred],
          ['Advance (Rs)', st.arifAdvance],
        ],
        colWidths: const [7, 13, 26, 12, 17, 24],
      );
      fileName = 'Pak-Feroza-Arif-Transfers.xlsx';
    } else if (_tab == 1) {
      final rows = st.db.arifSummary;
      // Year-wise block bhi sheet mein (screen par bhi dikhta hai).
      final years = <String>{};
      final transferByYear = <String, double>{};
      for (final t in st.db.arifTransfers) {
        if (t.date.length < 4) continue;
        final y = t.date.substring(0, 4);
        years.add(y);
        transferByYear[y] = (transferByYear[y] ?? 0) + t.amount;
      }
      final weightByYear = <String, double>{};
      for (final r in st.db.arifReports) {
        if (r.date.length < 4) continue;
        final y = r.date.substring(0, 4);
        years.add(y);
        weightByYear[y] = (weightByYear[y] ?? 0) + r.weightKg;
      }
      final sortedYears = years.toList()..sort();
      bytes = buildTableXlsx(
        sheetName: 'Weight Summary',
        titleLines: [title, 'Weight Summary', today],
        headers: const [
          'SR',
          'Description',
          'Amount Transfer to Arif (Rs)',
          'Weight (kg)',
          'Amount (Rs)',
        ],
        rows: [
          for (var i = 0; i < rows.length; i++)
            [
              i + 1,
              rows[i].description,
              rows[i].transferAmount,
              rows[i].weightKg,
              rows[i].amount,
            ],
        ],
        summaryRows: [
          ['Total Transfer (Rs)', st.arifSummaryTransfer],
          ['Total Weight (kg)', st.arifTotalWeight],
          ['Weight Amount (Rs)', st.arifWeightAmount],
          ['Advance (Rs)', st.arifAdvance],
          if (sortedYears.isNotEmpty) ['Year-wise Summary'],
          for (final y in sortedYears)
            ['Year $y — Transfer (Rs)', transferByYear[y] ?? 0],
          for (final y in sortedYears)
            ['Year $y — Weight (kg)', weightByYear[y] ?? 0],
        ],
        colWidths: const [7, 26, 26, 14, 16],
      );
      fileName = 'Pak-Feroza-Arif-Summary.xlsx';
    } else if (_tab == 2) {
      final reports = st.arifReportsFor(_reportMonth);
      const days = [
        'Monday',
        'Tuesday',
        'Wednesday',
        'Thursday',
        'Friday',
        'Saturday',
        'Sunday',
      ];
      String dayName(String date) {
        final d = DateTime.tryParse(date);
        return d == null ? '' : days[d.weekday - 1];
      }

      bytes = buildTableXlsx(
        sheetName: 'Arif Report',
        titleLines: [title, 'Arif Report', 'Month: ${monthLabel(_reportMonth)}'],
        headers: const ['SR', 'Day', 'Date', 'Weight (kg)', 'Status'],
        rows: [
          for (var i = 0; i < reports.length; i++)
            [
              i + 1,
              dayName(reports[i].date),
              fmtDate(reports[i].date),
              reports[i].weightKg,
              reports[i].status,
            ],
        ],
        summaryRows: [
          ['Month Weight (kg)', st.arifReportWeight(_reportMonth)],
          ['Reports Received', reports.length],
          ['Advance (Rs)', st.arifAdvance],
        ],
        colWidths: const [7, 14, 13, 14, 24],
      );
      fileName = 'Pak-Feroza-Arif-Report.xlsx';
    } else {
      final tab = custom[_tab - 3];
      final entries =
          st.db.arifTabEntries.where((e) => e.tabId == tab.id).toList()
            ..sort((a, b) => a.date.compareTo(b.date));
      Object? cellOf(ArifTabEntry e, String col) {
        if (col == 'Date') return fmtDate(e.date);
        if (col == 'Amount') return e.amount;
        if (col == 'Weight') {
          return double.tryParse((e.values[col] ?? '').replaceAll(',', '')) ??
              e.values[col];
        }
        final v = e.values[col] ?? '';
        return v.isEmpty ? null : v;
      }

      bytes = buildTableXlsx(
        sheetName: tab.name,
        titleLines: [title, tab.name, today],
        headers: ['SR', ...tab.columns],
        rows: [
          for (var i = 0; i < entries.length; i++)
            [i + 1, for (final c in tab.columns) cellOf(entries[i], c)],
        ],
        summaryRows: [
          ['Entries', entries.length],
          if (tab.columns.contains('Amount'))
            ['Total (Rs)', entries.fold<double>(0.0, (s, e) => s + e.amount)],
        ],
      );
      fileName = 'Pak-Feroza-Arif-${tab.name.replaceAll(' ', '-')}.xlsx';
    }
    await shareFile(bytes, fileName,
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
  }
  String _num(double v) =>
      v == v.roundToDouble() ? '${v.toInt()}' : v.toStringAsFixed(1);

  // ---------- Amount Transfer ----------

  Widget _transfersTab(BuildContext context, AppState st, bool wide) {
    final transfers = st.db.arifTransfers.toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    Future<void> deleteTransfer(ArifTransfer t) async {
      final ok = await confirmDeleteWithCode(
        context,
        st,
        title: tr(st.lang, 'common_delete'),
        body: '${fmtDate(t.date)} · ${t.fromTo} · ${rs(t.amount)}',
      );
      if (ok) await st.deleteArifTransfer(t);
    }

    final table = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CardTitle(tr(st.lang, 'arif_transfers'), icon: Icons.swap_horiz),
          if (transfers.isEmpty)
            EmptyState(
              icon: Icons.swap_horiz,
              title: 'Abhi koi entry nahi',
              actionLabel: tr(st.lang, 'arif_add_transfer'),
              onAction: () => _transferForm(context, st),
            )
          else
            _specTable(
              minWidth: 620,
              headerCells: [
                _cellWrap(1, _headCell(tr(st.lang, 'tbl_serial'))),
                _cellWrap(2, _headCell(tr(st.lang, 'tbl_date'))),
                _cellWrap(
                  4,
                  _headCell(
                    '${tr(st.lang, 'arif_from')}/${tr(st.lang, 'arif_to').replaceAll('Transfer ', '')}',
                  ),
                ),
                _cellWrap(2, _headCell(tr(st.lang, 'arif_channel'))),
                _cellWrap(
                  3,
                  _headCell(tr(st.lang, 'arif_amount_paid'), right: true),
                ),
                const SizedBox(width: 84),
              ],
              rows: [
                for (var i = 0; i < transfers.length; i++)
                  _rowWrap(
                    i,
                    () => _transferForm(context, st, existing: transfers[i]),
                    [
                      _cellWrap(
                        1,
                        Align(
                          alignment: Alignment.centerLeft,
                          child: _srChip('${i + 1}'),
                        ),
                      ),
                      _cellWrap(2, _txtCell(fmtDate(transfers[i].date))),
                      _cellWrap(
                        4,
                        Row(
                          children: [
                            CustomerAvatar(
                              transfers[i].fromName.isEmpty
                                  ? '?'
                                  : transfers[i].fromName,
                              size: 30,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _txtCell(
                                    transfers[i].fromTo,
                                    bold: true,
                                    color: AppColors.heading,
                                  ),
                                  if (transfers[i].remarks.isNotEmpty)
                                    Text(
                                      transfers[i].remarks,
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
                          ],
                        ),
                      ),
                      _cellWrap(
                        2,
                        Align(
                          alignment: Alignment.centerLeft,
                          child: _channelChip(transfers[i].channel),
                        ),
                      ),
                      _cellWrap(
                        3,
                        _txtCell(
                          rs(transfers[i].amount),
                          align: TextAlign.right,
                          bold: true,
                          color: AppColors.heading,
                        ),
                      ),
                      SizedBox(
                        width: 84,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _iconBtn(
                              Icons.edit,
                              () => _transferForm(
                                context,
                                st,
                                existing: transfers[i],
                              ),
                              tooltip: tr(st.lang, 'common_edit'),
                            ),
                            const SizedBox(width: 6),
                            _iconBtn(
                              Icons.delete_outline,
                              () => deleteTransfer(transfers[i]),
                              tooltip: tr(st.lang, 'common_delete'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
              footer: Row(
                children: [
                  _cellWrap(1, _txtCell('')),
                  _cellWrap(2, _txtCell('')),
                  _cellWrap(
                    4,
                    _txtCell(
                      tr(st.lang, 'common_total'),
                      bold: true,
                      color: AppColors.heading,
                    ),
                  ),
                  _cellWrap(2, _txtCell('')),
                  _cellWrap(
                    3,
                    _txtCell(
                      rs(st.arifTotalTransferred),
                      align: TextAlign.right,
                      bold: true,
                      color: AppColors.heading,
                    ),
                  ),
                  const SizedBox(width: 84),
                ],
              ),
            ),
          const SizedBox(height: 12),
          FrostButton(
            tr(st.lang, 'arif_add_transfer'),
            icon: Icons.add,
            kind: BtnKind.primary,
            block: !wide,
            onPressed: () => _transferForm(context, st),
          ),
        ],
      ),
    );
    return Column(
      children: [
        _topStrip(st),
        table,
        _yearWiseCard(st),
      ],
    );
  }

  /// Upar wali patti: Total Transferred + Total Weight + Weight
  /// Amount + Advance — bare numbers side par nahi, upar.
  Widget _topStrip(AppState st) {
    return SummaryStrip(
      items: [
        (
          label: tr(st.lang, 'arif_total_transferred'),
          value: rs(st.arifAllOver),
          color: null,
        ),
        (
          label: tr(st.lang, 'arif_total_weight'),
          value: '${_kg(st.arifTotalWeight)} kg',
          color: null,
        ),
        (
          label: tr(st.lang, 'arif_weight_amount'),
          value: rs(st.arifWeightAmount),
          color: null,
        ),
        (
          label: tr(st.lang, 'arif_advance'),
          value: rs(st.arifAdvance),
          color: st.arifAdvance >= 0 ? AppColors.ok : AppColors.accent,
        ),
      ],
    );
  }

  /// Approved Add Transfer form: Date, From, To, Amount Paid (bara),
  /// Cash/Online, Remarks, live New Advance Balance.
  Future<void> _transferForm(
    BuildContext context,
    AppState st, {
    ArifTransfer? existing,
  }) async {
    final fromCtrl = TextEditingController(text: existing?.fromName ?? '');
    final toCtrl = TextEditingController(text: existing?.toName ?? 'Arif');
    final amtCtrl = TextEditingController(
      text: existing == null ? '' : _num(existing.amount),
    );
    final remCtrl = TextEditingController(text: existing?.remarks ?? '');
    var date = existing?.date ?? todayStr();
    var channel = existing?.channel ?? 'Cash';
    // Naam ki suggestions: pehle use hue naam (manual likhna bhi chalega).
    final fromNames = <String>{
      for (final t in st.db.arifTransfers) t.fromName,
    }.where((s) => s.isNotEmpty).toList();
    final toNames = <String>{
      for (final t in st.db.arifTransfers) t.toName,
    }.where((s) => s.isNotEmpty).toList();

    await showAppModal<void>(
      context,
      StatefulBuilder(
        builder: (ctx, setLocal) {
          final entered =
              double.tryParse(amtCtrl.text.replaceAll(',', '')) ?? 0;
          // Live balance: all-over + ye raqam − weight amount
          // (edit mein purani raqam pehle ghata di jati hai).
          final base = st.arifAllOver - (existing?.amount ?? 0);
          final newAdvance = base + entered - st.arifWeightAmount;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                existing == null
                    ? tr(st.lang, 'arif_add_transfer')
                    : tr(st.lang, 'common_edit'),
                style: oswaldStyle(size: 18),
              ),
              const SizedBox(height: 12),
              FieldLabel(tr(st.lang, 'tbl_date')),
              _DateField(date: date, onPicked: (d) => setLocal(() => date = d)),
              const SizedBox(height: 10),
              FieldLabel(tr(st.lang, 'arif_from')),
              TextField(
                controller: fromCtrl,
                decoration: fieldDecoration(icon: Icons.person),
              ),
              if (fromNames.isNotEmpty) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final n in fromNames)
                      FrostChip(
                        label: n,
                        selected: fromCtrl.text == n,
                        onTap: () => setLocal(() => fromCtrl.text = n),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              FieldLabel(tr(st.lang, 'arif_to')),
              TextField(
                controller: toCtrl,
                decoration: fieldDecoration(icon: Icons.person_outline),
              ),
              if (toNames.isNotEmpty) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final n in toNames)
                      FrostChip(
                        label: n,
                        selected: toCtrl.text == n,
                        onTap: () => setLocal(() => toCtrl.text = n),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              FieldLabel(tr(st.lang, 'arif_amount_paid')),
              TextField(
                controller: amtCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navy,
                ),
                decoration: fieldDecoration(hint: 'Rs 0', icon: Icons.payments),
                onChanged: (_) => setLocal(() {}),
              ),
              const SizedBox(height: 10),
              FieldLabel(tr(st.lang, 'arif_channel')),
              SegControl<String>(
                options: const [('Cash', 'Cash'), ('Online', 'Online')],
                value: channel,
                onChanged: (v) => setLocal(() => channel = v),
              ),
              const SizedBox(height: 10),
              FieldLabel(tr(st.lang, 'arif_remarks')),
              TextField(
                controller: remCtrl,
                decoration: fieldDecoration(icon: Icons.notes),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: AppColors.wash,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.line),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.account_balance_wallet,
                      size: 20,
                      color: AppColors.accent,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        tr(st.lang, 'arif_new_advance'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.heading,
                        ),
                      ),
                    ),
                    Text(
                      rs(newAdvance),
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: AppColors.heading,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: FrostButton(
                      tr(st.lang, 'common_cancel'),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: FrostButton(
                      tr(st.lang, 'arif_save_transfer'),
                      icon: Icons.check,
                      kind: BtnKind.primary,
                      onPressed: () {
                        final amount =
                            double.tryParse(amtCtrl.text.replaceAll(',', '')) ??
                            0;
                        final err = existing == null
                            ? st.addArifTransfer(
                                date,
                                fromCtrl.text,
                                toCtrl.text,
                                amount,
                                channel,
                                remCtrl.text,
                              )
                            : st.updateArifTransfer(
                                existing,
                                date,
                                fromCtrl.text,
                                toCtrl.text,
                                amount,
                                channel,
                                remCtrl.text,
                              );
                        if (err != null) {
                          showToast(err);
                        } else {
                          Navigator.of(ctx).pop();
                        }
                      },
                    ),
                  ),
                ],
              ),
              if (existing != null) ...[
                const SizedBox(height: 8),
                FrostButton(
                  tr(st.lang, 'common_delete'),
                  kind: BtnKind.danger,
                  block: true,
                  onPressed: () async {
                    final ok = await confirmDeleteWithCode(
                      ctx,
                      st,
                      title: tr(st.lang, 'common_delete'),
                      body:
                          '${fmtDate(existing.date)} · ${existing.fromTo} · ${rs(existing.amount)}',
                    );
                    if (!ok) return;
                    await st.deleteArifTransfer(existing);
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  },
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  // ---------- Weight Summary ----------

  Widget _summaryTab(BuildContext context, AppState st, bool wide) {
    final rows = st.db.arifSummary;
    Future<void> deleteRow(ArifSummaryRow r) async {
      final ok = await confirmDeleteWithCode(
        context,
        st,
        title: tr(st.lang, 'common_delete'),
        body: r.description,
      );
      if (ok) await st.deleteArifSummaryRow(r);
    }

    final table = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CardTitle(tr(st.lang, 'arif_summary'), icon: Icons.scale),
          if (rows.isEmpty)
            EmptyState(
              icon: Icons.scale,
              title: 'Abhi koi entry nahi',
              actionLabel: tr(st.lang, 'arif_add_row'),
              onAction: () => _summaryForm(context, st),
            )
          else
            _specTable(
              minWidth: 620,
              headerCells: [
                _cellWrap(1, _headCell(tr(st.lang, 'tbl_serial'))),
                _cellWrap(3, _headCell(tr(st.lang, 'arif_description'))),
                _cellWrap(3, _headCell('Amount Transfer to Arif', right: true)),
                _cellWrap(2, _headCell('Weight', right: true)),
                _cellWrap(3, _headCell(tr(st.lang, 'tbl_amount'), right: true)),
                const SizedBox(width: 84),
              ],
              rows: [
                for (var i = 0; i < rows.length; i++)
                  _rowWrap(
                    i,
                    () => _summaryForm(context, st, existing: rows[i]),
                    [
                      _cellWrap(
                        1,
                        Align(
                          alignment: Alignment.centerLeft,
                          child: _srChip('${i + 1}'),
                        ),
                      ),
                      _cellWrap(
                        3,
                        _txtCell(
                          rows[i].description,
                          bold: true,
                          color: AppColors.heading,
                        ),
                      ),
                      _cellWrap(
                        3,
                        _txtCell(
                          rs(rows[i].transferAmount),
                          align: TextAlign.right,
                        ),
                      ),
                      _cellWrap(
                        2,
                        _txtCell(
                          '${_kg(rows[i].weightKg)} kg',
                          align: TextAlign.right,
                          bold: true,
                        ),
                      ),
                      _cellWrap(
                        3,
                        _txtCell(
                          rs(rows[i].amount),
                          align: TextAlign.right,
                          bold: true,
                          color: AppColors.heading,
                        ),
                      ),
                      SizedBox(
                        width: 84,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _iconBtn(
                              Icons.edit,
                              () =>
                                  _summaryForm(context, st, existing: rows[i]),
                              tooltip: tr(st.lang, 'common_edit'),
                            ),
                            const SizedBox(width: 6),
                            _iconBtn(
                              Icons.delete_outline,
                              () => deleteRow(rows[i]),
                              tooltip: tr(st.lang, 'common_delete'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
              footer: Row(
                children: [
                  _cellWrap(1, _txtCell('')),
                  _cellWrap(
                    3,
                    _txtCell(
                      tr(st.lang, 'common_total'),
                      bold: true,
                      color: AppColors.heading,
                    ),
                  ),
                  _cellWrap(
                    3,
                    _txtCell(
                      rs(st.arifSummaryTransfer),
                      align: TextAlign.right,
                      bold: true,
                      color: AppColors.heading,
                    ),
                  ),
                  _cellWrap(
                    2,
                    _txtCell(
                      '${_kg(st.arifTotalWeight)} kg',
                      align: TextAlign.right,
                      bold: true,
                      color: AppColors.heading,
                    ),
                  ),
                  _cellWrap(
                    3,
                    _txtCell(
                      rs(st.arifWeightAmount),
                      align: TextAlign.right,
                      bold: true,
                      color: AppColors.heading,
                    ),
                  ),
                  const SizedBox(width: 84),
                ],
              ),
            ),
          const SizedBox(height: 12),
          FrostButton(
            tr(st.lang, 'arif_add_row'),
            icon: Icons.add,
            kind: BtnKind.primary,
            block: !wide,
            onPressed: () => _summaryForm(context, st),
          ),
        ],
      ),
    );
    return Column(
      children: [
        _topStrip(st),
        table,
        _yearWiseCard(st),
      ],
    );
  }

  /// Saal-wise summary table — main table ke neeche, poori width par.
  Widget _yearWiseCard(AppState st) {
    // Year-wise: har saal ke transfers + report weights.
    final years = <String>{};
    final transferByYear = <String, double>{};
    for (final t in st.db.arifTransfers) {
      if (t.date.length < 4) continue;
      final y = t.date.substring(0, 4);
      years.add(y);
      transferByYear[y] = (transferByYear[y] ?? 0) + t.amount;
    }
    final weightByYear = <String, double>{};
    for (final r in st.db.arifReports) {
      if (r.date.length < 4) continue;
      final y = r.date.substring(0, 4);
      years.add(y);
      weightByYear[y] = (weightByYear[y] ?? 0) + r.weightKg;
    }
    final sortedYears = years.toList()..sort();
    if (sortedYears.isEmpty) return const SizedBox.shrink();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CardTitle('Year-wise Summary', icon: Icons.calendar_month),
          _specTable(
              minWidth: 620,
              headerCells: [
                _cellWrap(2, _headCell('Year')),
                _cellWrap(3, _headCell('Transfer', right: true)),
                _cellWrap(3, _headCell('Weight', right: true)),
              ],
              rows: [
                for (var i = 0; i < sortedYears.length; i++)
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border(
                        top: BorderSide(
                          color: i == 0
                              ? Colors.transparent
                              : const Color(0xFFEDF2F9),
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        _cellWrap(2, _txtCell(sortedYears[i], bold: true)),
                        _cellWrap(
                          3,
                          _txtCell(
                            rs(transferByYear[sortedYears[i]] ?? 0),
                            align: TextAlign.right,
                          ),
                        ),
                        _cellWrap(
                          3,
                          _txtCell(
                            '${_kg(weightByYear[sortedYears[i]] ?? 0)} kg',
                            align: TextAlign.right,
                            bold: true,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _summaryForm(
    BuildContext context,
    AppState st, {
    ArifSummaryRow? existing,
  }) async {
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final transferCtrl = TextEditingController(
      text: existing == null ? '' : _num(existing.transferAmount),
    );
    final weightCtrl = TextEditingController(
      text: existing == null ? '' : _kg(existing.weightKg),
    );
    final amtCtrl = TextEditingController(
      text: existing == null ? '' : _num(existing.amount),
    );
    await showAppModal<void>(
      context,
      StatefulBuilder(
        builder: (ctx, setLocal) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              existing == null
                  ? tr(st.lang, 'arif_add_row')
                  : tr(st.lang, 'common_edit'),
              style: oswaldStyle(size: 18),
            ),
            const SizedBox(height: 12),
            FieldLabel(tr(st.lang, 'arif_description')),
            TextField(
              controller: descCtrl,
              autofocus: true,
              decoration: fieldDecoration(hint: '2026'),
            ),
            const SizedBox(height: 10),
            FieldLabel('Amount Transfer to Arif'),
            TextField(
              controller: transferCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: fieldDecoration(),
            ),
            const SizedBox(height: 10),
            FieldLabel(tr(st.lang, 'arif_weight_kg')),
            TextField(
              controller: weightCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: fieldDecoration(),
            ),
            const SizedBox(height: 10),
            FieldLabel(tr(st.lang, 'tbl_amount')),
            TextField(
              controller: amtCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: fieldDecoration(),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: FrostButton(
                    tr(st.lang, 'common_save'),
                    kind: BtnKind.primary,
                    onPressed: () {
                      final transfer =
                          double.tryParse(
                            transferCtrl.text.replaceAll(',', ''),
                          ) ??
                          0;
                      final weight = double.tryParse(weightCtrl.text) ?? 0;
                      final amount =
                          double.tryParse(amtCtrl.text.replaceAll(',', '')) ??
                          0;
                      final err = existing == null
                          ? st.addArifSummaryRow(
                              descCtrl.text,
                              transfer,
                              weight,
                              amount,
                            )
                          : st.updateArifSummaryRow(
                              existing,
                              descCtrl.text,
                              transfer,
                              weight,
                              amount,
                            );
                      if (err != null) {
                        showToast(err);
                      } else {
                        Navigator.of(ctx).pop();
                      }
                    },
                  ),
                ),
                if (existing != null) ...[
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
                          body: existing.description,
                        );
                        if (!ok) return;
                        await st.deleteArifSummaryRow(existing);
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ---------- Arif Report ----------

  Widget _reportTab(BuildContext context, AppState st, bool wide) {
    final reports = st.arifReportsFor(_reportMonth);
    const days = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    String dayName(String date) {
      final d = DateTime.tryParse(date);
      return d == null ? '' : days[d.weekday - 1];
    }

    Future<void> deleteReport(ArifReportEntry r) async {
      final ok = await confirmDeleteWithCode(
        context,
        st,
        title: tr(st.lang, 'common_delete'),
        body: '${fmtDate(r.date)} · ${_kg(r.weightKg)} kg',
      );
      if (ok) await st.deleteArifReport(r);
    }

    Widget statusChip(String status) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.check_circle, size: 15, color: AppColors.ok),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            status,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.ok,
            ),
          ),
        ),
      ],
    );

    final table = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: CardTitle(
                  tr(st.lang, 'arif_report'),
                  icon: Icons.description,
                ),
              ),
              _MonthSelector(
                month: _reportMonth,
                onChanged: (m) => setState(() => _reportMonth = m),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (reports.isEmpty)
            EmptyState(
              icon: Icons.description,
              title: 'Abhi koi entry nahi',
              message: monthLabel(_reportMonth),
              actionLabel: tr(st.lang, 'arif_add_report'),
              onAction: () => _reportForm(context, st),
            )
          else
            _specTable(
              minWidth: 620,
              headerCells: [
                _cellWrap(1, _headCell('S.No', center: true)),
                _cellWrap(2, _headCell('Day')),
                _cellWrap(2, _headCell(tr(st.lang, 'tbl_date'))),
                _cellWrap(
                  2,
                  _headCell(tr(st.lang, 'arif_weight_kg'), right: true),
                ),
                _cellWrap(3, _headCell(tr(st.lang, 'arif_status'))),
                const SizedBox(width: 84),
              ],
              rows: [
                for (var i = 0; i < reports.length; i++)
                  _rowWrap(
                    i,
                    () => _reportForm(context, st, existing: reports[i]),
                    [
                      _cellWrap(
                        1,
                        Align(
                          alignment: Alignment.centerLeft,
                          child: _srChip('${i + 1}'),
                        ),
                      ),
                      _cellWrap(
                        2,
                        _txtCell(
                          dayName(reports[i].date),
                          bold: true,
                          color: AppColors.heading,
                        ),
                      ),
                      _cellWrap(2, _txtCell(fmtDate(reports[i].date))),
                      _cellWrap(
                        2,
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: _kg(reports[i].weightKg),
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.heading,
                                ),
                              ),
                              const TextSpan(
                                text: ' kg',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                          textAlign: TextAlign.right,
                        ),
                      ),
                      _cellWrap(
                        3,
                        Align(
                          alignment: Alignment.centerLeft,
                          child: statusChip(reports[i].status),
                        ),
                      ),
                      SizedBox(
                        width: 84,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _iconBtn(
                              Icons.edit,
                              () => _reportForm(
                                context,
                                st,
                                existing: reports[i],
                              ),
                              tooltip: tr(st.lang, 'common_edit'),
                            ),
                            const SizedBox(width: 6),
                            _iconBtn(
                              Icons.delete_outline,
                              () => deleteReport(reports[i]),
                              tooltip: tr(st.lang, 'common_delete'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
              footer: Row(
                children: [
                  _cellWrap(1, _txtCell('')),
                  _cellWrap(2, _txtCell('')),
                  _cellWrap(
                    2,
                    _txtCell(
                      tr(st.lang, 'common_total'),
                      bold: true,
                      color: AppColors.heading,
                    ),
                  ),
                  _cellWrap(
                    2,
                    _txtCell(
                      '${_kg(st.arifReportWeight(_reportMonth))} kg',
                      align: TextAlign.right,
                      bold: true,
                      color: AppColors.heading,
                    ),
                  ),
                  _cellWrap(3, _txtCell('')),
                  const SizedBox(width: 84),
                ],
              ),
            ),
          const SizedBox(height: 12),
          FrostButton(
            tr(st.lang, 'arif_add_report'),
            icon: Icons.add,
            kind: BtnKind.primary,
            block: !wide,
            onPressed: () => _reportForm(context, st),
          ),
        ],
      ),
    );

    final strip = SummaryStrip(
      items: [
        (
          label: tr(st.lang, 'arif_month_weight'),
          value: '${_kg(st.arifReportWeight(_reportMonth))} kg',
          color: null,
        ),
        (
          label: tr(st.lang, 'arif_reports_received'),
          value: '${reports.length}',
          color: null,
        ),
        (
          label: tr(st.lang, 'arif_advance'),
          value: rs(st.arifAdvance),
          color: st.arifAdvance >= 0 ? AppColors.ok : AppColors.accent,
        ),
      ],
    );
    return Column(children: [strip, table]);
  }

  Future<void> _reportForm(
    BuildContext context,
    AppState st, {
    ArifReportEntry? existing,
  }) async {
    final weightCtrl = TextEditingController(
      text: existing == null ? '' : _kg(existing.weightKg),
    );
    final statusCtrl = TextEditingController(
      text: existing?.status ?? 'Report received',
    );
    var date = existing?.date ?? todayStr();
    await showAppModal<void>(
      context,
      StatefulBuilder(
        builder: (ctx, setLocal) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              existing == null
                  ? tr(st.lang, 'arif_add_report')
                  : tr(st.lang, 'common_edit'),
              style: oswaldStyle(size: 18),
            ),
            const SizedBox(height: 12),
            FieldLabel(tr(st.lang, 'tbl_date')),
            _DateField(date: date, onPicked: (d) => setLocal(() => date = d)),
            const SizedBox(height: 10),
            FieldLabel(tr(st.lang, 'arif_weight_kg')),
            TextField(
              controller: weightCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: fieldDecoration(),
            ),
            const SizedBox(height: 10),
            FieldLabel(tr(st.lang, 'arif_status')),
            TextField(controller: statusCtrl, decoration: fieldDecoration()),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: FrostButton(
                    tr(st.lang, 'common_save'),
                    kind: BtnKind.primary,
                    onPressed: () {
                      final weight = double.tryParse(weightCtrl.text) ?? 0;
                      final err = existing == null
                          ? st.addArifReport(date, weight, statusCtrl.text)
                          : st.updateArifReport(
                              existing,
                              date,
                              weight,
                              statusCtrl.text,
                            );
                      if (err != null) {
                        showToast(err);
                      } else {
                        Navigator.of(ctx).pop();
                      }
                    },
                  ),
                ),
                if (existing != null) ...[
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
                          body:
                              '${fmtDate(existing.date)} · ${_kg(existing.weightKg)} kg',
                        );
                        if (!ok) return;
                        await st.deleteArifReport(existing);
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ---------- Custom tabs ----------

  Widget _customTab(BuildContext context, AppState st, CustomTab tab) {
    final entries =
        st.db.arifTabEntries.where((e) => e.tabId == tab.id).toList()
          ..sort((a, b) => a.date.compareTo(b.date));
    String cell(ArifTabEntry e, String col) {
      if (col == 'Date') return fmtDate(e.date);
      final v = e.values[col] ?? '';
      if (col == 'Amount' && v.isEmpty && e.amount != 0) return rs(e.amount);
      return v.isEmpty ? '—' : v;
    }

    final hasAmount = tab.columns.contains('Amount');
    final total = entries.fold(0.0, (s, e) => s + e.amount);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: CardTitle(tab.name, icon: Icons.table_chart)),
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
                onSelected: (v) async {
                  if (v == 'delete') {
                    final ok = await confirmDeleteWithCode(
                      context,
                      st,
                      title: tr(st.lang, 'common_delete'),
                      body: tab.name,
                    );
                    if (ok) {
                      await st.deleteCustomTab(tab);
                      setState(() => _tab = 0);
                    }
                  }
                },
                itemBuilder: (ctx) => [
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(tr(st.lang, 'common_delete')),
                  ),
                ],
              ),
            ],
          ),
          if (entries.isEmpty)
            EmptyState(
              icon: Icons.table_chart,
              title: 'Abhi koi entry nahi',
              actionLabel: tr(st.lang, 'common_add'),
              onAction: () => _customEntryForm(context, st, tab),
            )
          else
            LayoutBuilder(
              builder: (ctx, constraints) {
                final need = (tab.columns.length + 1) * 120.0;
                final w = need > constraints.maxWidth
                    ? need
                    : constraints.maxWidth;
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: w,
                    child: ExcelTable(
                      headers: [tr(st.lang, 'tbl_serial'), ...tab.columns],
                      numericCols: {
                        for (var i = 0; i < tab.columns.length; i++)
                          if (tab.columns[i] == 'Amount' ||
                              tab.columns[i] == 'Weight')
                            i + 1,
                      },
                      rows: [
                        for (var i = 0; i < entries.length; i++)
                          [
                            '${i + 1}',
                            for (final c in tab.columns) cell(entries[i], c),
                          ],
                      ],
                      footer: hasAmount
                          ? [
                              '',
                              for (final c in tab.columns)
                                c == 'Amount'
                                    ? rs(total)
                                    : (c == tab.columns.first
                                          ? tr(st.lang, 'common_total')
                                          : ''),
                            ]
                          : null,
                      onRowTap: (i) => _customEntryForm(
                        context,
                        st,
                        tab,
                        existing: entries[i],
                      ),
                    ),
                  ),
                );
              },
            ),
          const SizedBox(height: 12),
          FrostButton(
            tr(st.lang, 'common_add'),
            icon: Icons.add,
            kind: BtnKind.primary,
            onPressed: () => _customEntryForm(context, st, tab),
          ),
        ],
      ),
    );
  }

  Future<void> _customEntryForm(
    BuildContext context,
    AppState st,
    CustomTab tab, {
    ArifTabEntry? existing,
  }) async {
    final ctrls = <String, TextEditingController>{
      for (final c in tab.columns)
        if (c != 'Date')
          c: TextEditingController(text: existing?.values[c] ?? ''),
    };
    var date = existing?.date ?? todayStr();
    await showAppModal<void>(
      context,
      StatefulBuilder(
        builder: (ctx, setLocal) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${existing == null ? tr(st.lang, 'common_add') : tr(st.lang, 'common_edit')} — ${tab.name}',
              style: oswaldStyle(size: 18),
            ),
            const SizedBox(height: 12),
            FieldLabel(tr(st.lang, 'tbl_date')),
            _DateField(date: date, onPicked: (d) => setLocal(() => date = d)),
            for (final c in tab.columns)
              if (c != 'Date') ...[
                const SizedBox(height: 10),
                FieldLabel(c),
                TextField(
                  controller: ctrls[c],
                  keyboardType: (c == 'Amount' || c == 'Weight')
                      ? const TextInputType.numberWithOptions(decimal: true)
                      : TextInputType.text,
                  decoration: fieldDecoration(),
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
                      final values = {
                        for (final e in ctrls.entries)
                          e.key: e.value.text.trim(),
                      };
                      final amount =
                          double.tryParse(
                            (values['Amount'] ?? '').replaceAll(',', ''),
                          ) ??
                          0;
                      final err = existing == null
                          ? st.addArifTabEntry(tab.id, date, values, amount)
                          : st.updateArifTabEntry(
                              existing,
                              date,
                              values,
                              amount,
                            );
                      if (err != null) {
                        showToast(err);
                      } else {
                        Navigator.of(ctx).pop();
                      }
                    },
                  ),
                ),
                if (existing != null) ...[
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
                          body: fmtDate(existing.date),
                        );
                        if (!ok) return;
                        await st.deleteArifTabEntry(existing);
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// New Tab: naam + standard columns chunno + apna column add karo.
  Future<void> _newTabForm(BuildContext context, AppState st) async {
    final nameCtrl = TextEditingController();
    final ownCtrl = TextEditingController();
    const standard = ['Date', 'Description', 'Amount', 'Weight', 'Remarks'];
    final chosen = <String>{'Date', 'Description', 'Amount'};
    final own = <String>[];
    await showAppModal<void>(
      context,
      StatefulBuilder(
        builder: (ctx, setLocal) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr(st.lang, 'exp_new_tab'), style: oswaldStyle(size: 18)),
            const SizedBox(height: 12),
            FieldLabel(tr(st.lang, 'common_name')),
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: fieldDecoration(),
            ),
            const SizedBox(height: 12),
            FieldLabel('Columns'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in standard)
                  FrostChip(
                    label: c,
                    selected: chosen.contains(c),
                    onTap: () => setLocal(
                      () =>
                          chosen.contains(c) ? chosen.remove(c) : chosen.add(c),
                    ),
                  ),
                for (final c in own)
                  FrostChip(
                    label: c,
                    selected: true,
                    onTap: () => setLocal(() => own.remove(c)),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: ownCtrl,
                    decoration: fieldDecoration(hint: 'Apna column'),
                  ),
                ),
                const SizedBox(width: 8),
                FrostButton(
                  tr(st.lang, 'common_add'),
                  small: true,
                  onPressed: () {
                    final c = ownCtrl.text.trim();
                    if (c.isEmpty) return;
                    setLocal(() {
                      own.add(c);
                      ownCtrl.clear();
                    });
                  },
                ),
              ],
            ),
            const SizedBox(height: 14),
            FrostButton(
              tr(st.lang, 'common_save'),
              kind: BtnKind.primary,
              block: true,
              onPressed: () {
                final columns = [
                  for (final c in standard)
                    if (chosen.contains(c)) c,
                  ...own,
                ];
                final err = st.addCustomTab('arif', nameCtrl.text, columns);
                if (err != null) {
                  showToast(err);
                } else {
                  setState(() => _tab = 3 + st.arifCustomTabs.length - 1);
                  Navigator.of(ctx).pop();
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Mahina chunne wala control: ‹ January 2026 › (tap par date picker).
class _MonthSelector extends StatelessWidget {
  final String month;
  final ValueChanged<String> onChanged;
  const _MonthSelector({required this.month, required this.onChanged});

  DateTime get _dt => DateTime(
    int.parse(month.substring(0, 4)),
    int.parse(month.substring(5, 7)),
  );

  @override
  Widget build(BuildContext context) {
    Widget arrow(IconData icon, int delta) => GlassIconButton(
          icon,
          onTap: () =>
              onChanged(monthStr(DateTime(_dt.year, _dt.month + delta))),
        );
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.85),
            Colors.white.withValues(alpha: 0.6),
          ],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.7)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          arrow(Icons.chevron_left, -1),
          Flexible(
            child: InkWell(
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _dt,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                );
                if (picked != null) onChanged(monthStr(picked));
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.calendar_month,
                      size: 17,
                      color: AppColors.navy,
                    ),
                    const SizedBox(width: 6),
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
                    const SizedBox(width: 3),
                    const Icon(
                      Icons.keyboard_arrow_down,
                      size: 16,
                      color: AppColors.muted,
                    ),
                  ],
                ),
              ),
            ),
          ),
          arrow(Icons.chevron_right, 1),
        ],
      ),
    );
  }
}

/// Date chunne wala field (forms mein).
class _DateField extends StatelessWidget {
  final String date;
  final ValueChanged<String> onPicked;
  const _DateField({required this.date, required this.onPicked});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: DateTime.tryParse(date) ?? DateTime.now(),
          firstDate: DateTime(2020),
          lastDate: DateTime(2100),
        );
        if (picked != null) onPicked(picked.toIso8601String().substring(0, 10));
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Text(fmtDate(date)),
            const Spacer(),
            const Icon(Icons.calendar_month, size: 18, color: AppColors.ink2),
          ],
        ),
      ),
    );
  }
}
