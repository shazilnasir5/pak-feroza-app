// Gilgit Work — Chanti and Machine Updates (build #11 change #8).
// Har worker ka apna tab (Excel sheet ki tarah): kis date ko kitna
// Machine kg / Chanti kg aaya. Sirf weight — payment/rate bilkul
// nahi (Answer A). Month selector se mahina badlo, Total Weight
// bara number mein Machine/Chanti split ke saath.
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

class GilgitScreen extends StatefulWidget {
  const GilgitScreen({super.key});
  @override
  State<GilgitScreen> createState() => _GilgitScreenState();
}

/// Purana naam — kahin reference reh jaye to compile na toote.
typedef ExtraScreen = GilgitScreen;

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

/// Weight cell: saada bold text (table mein chip nahi).
Widget _kgChip(double v, {required bool machine}) {
  if (v <= 0) {
    return const Text(
      '—',
      style: TextStyle(fontSize: 13.5, color: AppColors.muted),
    );
  }
  final t = v == v.roundToDouble() ? '${v.toInt()}' : v.toStringAsFixed(1);
  return Text(
    '$t kg',
    style: const TextStyle(
      fontSize: 13.5,
      fontWeight: FontWeight.w600,
      color: AppColors.ink,
    ),
  );
}

class _GilgitScreenState extends State<GilgitScreen> {
  int _sel = 0;
  String _month = monthStr(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final workers = st.db.workers;
    if (_sel >= workers.length) _sel = workers.isEmpty ? 0 : workers.length - 1;
    final wide = MediaQuery.of(context).size.width >= 900;
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 110),
      children: [
        ScreenHeader(
          title: tr(st.lang, 'gilgit_title'),
          actions: [
            if (workers.isNotEmpty)
              FrostButton(
                tr(st.lang, 'prod_export_excel'),
                small: true,
                icon: Icons.table_view_outlined,
                onPressed: () =>
                    _exportGilgitExcel(st, workers[_sel]),
              ),
            if (workers.isNotEmpty)
              FrostButton(
                tr(st.lang, 'gilgit_add_entry'),
                icon: Icons.add,
                kind: BtnKind.primary,
                small: true,
                onPressed: () => _entryForm(context, st, workers[_sel]),
              ),
          ],
        ),
        LayoutBuilder(
          builder: (ctx, constraints) {
            final heading = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(st.lang, 'gilgit_heading'),
                  style: oswaldStyle(size: 22, weight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                const Text(
                  'Daily weight entries by worker',
                  style: TextStyle(fontSize: 13.5, color: AppColors.muted),
                ),
              ],
            );
            final selector = _MonthSelector(
              month: _month,
              onChanged: (m) => setState(() => _month = m),
            );
            if (constraints.maxWidth < 560) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [heading, const SizedBox(height: 10), selector],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: heading),
                selector,
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        if (workers.isEmpty)
          AppCard(
            child: EmptyState(
              icon: Icons.people,
              title: tr(st.lang, 'gilgit_none'),
              actionLabel: tr(st.lang, 'gilgit_add_worker'),
              onAction: () => _addWorker(context, st),
            ),
          )
        else ...[
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (var i = 0; i < workers.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: InkWell(
                            onTap: () => setState(() => _sel = i),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(6, 5, 14, 5),
                              decoration: BoxDecoration(
                                color: i == _sel
                                    ? AppColors.accent
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: i == _sel
                                      ? AppColors.accent
                                      : AppColors.line,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CustomerAvatar(workers[i].name, size: 28),
                                  const SizedBox(width: 7),
                                  Text(
                                    workers[i].name,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: i == _sel
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      color: i == _sel
                                          ? Colors.white
                                          : AppColors.heading,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      Tooltip(
                        message: tr(st.lang, 'gilgit_add_worker'),
                        child: InkWell(
                          onTap: () => _addWorker(context, st),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.line),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.add,
                                  size: 16,
                                  color: AppColors.navy,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'New',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.navy,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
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
                tooltip: workers[_sel].name,
                onSelected: (v) async {
                  if (v == 'rename') {
                    await _renameWorker(context, st, workers[_sel]);
                  } else if (v == 'delete') {
                    final ok = await confirmDeleteWithCode(
                      context,
                      st,
                      title: tr(st.lang, 'worker_delete_title'),
                      body: trf(st.lang, 'worker_delete_body', {
                        'n': workers[_sel].name,
                      }),
                    );
                    if (ok) await st.deleteWorker(workers[_sel]);
                  }
                },
                itemBuilder: (ctx) => [
                  PopupMenuItem(
                    value: 'rename',
                    child: Text(tr(st.lang, 'common_edit')),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(tr(st.lang, 'common_delete')),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          SummaryStrip(
            items: [
              (
                label: 'Machine',
                value: '${_kg(workers[_sel].machineInMonth(_month))} kg',
                color: null,
              ),
              (
                label: 'Chanti',
                value: '${_kg(workers[_sel].chantiInMonth(_month))} kg',
                color: null,
              ),
              (
                label: tr(st.lang, 'gilgit_total_weight'),
                value: '${_kg(workers[_sel].kgInMonth(_month))} kg',
                color: null,
              ),
              (
                label: 'Entries',
                value: '${_monthEntries(workers[_sel]).length}',
                color: null,
              ),
            ],
          ),
          _tableCard(context, st, workers[_sel]),
          if (!wide) ...[
            const SizedBox(height: 12),
            FrostButton(
              tr(st.lang, 'gilgit_add_entry'),
              icon: Icons.add,
              kind: BtnKind.primary,
              block: true,
              onPressed: () => _entryForm(context, st, workers[_sel]),
            ),
          ],
        ],
      ],
    );
  }

  /// Gilgit Excel (F3): chuna hua worker + mahina export hota hai.
  Future<void> _exportGilgitExcel(AppState st, Worker w) async {
    final entries = _monthEntries(w);
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    String dayName(String date) {
      final d = DateTime.tryParse(date);
      return d == null ? '' : days[d.weekday - 1];
    }

    final bytes = buildTableXlsx(
      sheetName: w.name,
      titleLines: [
        '${st.db.profile.shortName} — Gilgit Work',
        'Worker: ${w.name}',
        'Month: ${monthLabel(_month)}',
      ],
      headers: const [
        'SR',
        'Date',
        'Day',
        'Machine (kg)',
        'Chanti (kg)',
        'Total (kg)',
      ],
      rows: [
        for (var i = 0; i < entries.length; i++)
          [
            i + 1,
            fmtDate(entries[i].date),
            dayName(entries[i].date),
            entries[i].machineKg > 0 ? entries[i].machineKg : null,
            entries[i].chantiKg > 0 ? entries[i].chantiKg : null,
            entries[i].machineKg + entries[i].chantiKg,
          ],
      ],
      summaryRows: [
        ['Machine Total (kg)', w.machineInMonth(_month)],
        ['Chanti Total (kg)', w.chantiInMonth(_month)],
        ['Total Weight (kg)', w.kgInMonth(_month)],
        ['Entries', entries.length],
      ],
      colWidths: const [7, 13, 10, 15, 15, 14],
    );
    await shareFile(bytes, 'Pak-Feroza-Gilgit-${w.name}.xlsx',
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
  }

  List<WorkerEntry> _monthEntries(Worker w) {
    final list = w.entries.where((e) => e.date.startsWith(_month)).toList();
    list.sort((a, b) => a.date.compareTo(b.date));
    return list;
  }

  String _kg(double v) =>
      v == v.roundToDouble() ? '${v.toInt()}' : v.toStringAsFixed(1);

  Widget _tableCard(BuildContext context, AppState st, Worker w) {
    final entries = _monthEntries(w);
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    String dayName(String date) {
      final d = DateTime.tryParse(date);
      return d == null ? '' : days[d.weekday - 1];
    }

    Widget head(String t, {bool right = false}) => Text(
      t,
      textAlign: right ? TextAlign.right : TextAlign.left,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppColors.heading,
      ),
    );
    Future<void> deleteEntry(WorkerEntry e) async {
      final ok = await confirmDeleteWithCode(
        context,
        st,
        title: tr(st.lang, 'common_delete'),
        body:
            '${fmtDate(e.date)} · Machine ${_kg(e.machineKg)} kg · Chanti ${_kg(e.chantiKg)} kg',
      );
      if (!ok) return;
      final err = st.deleteGilgitEntry(w, e);
      if (err != null) showToast(err);
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CustomerAvatar(w.name, size: 36),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      w.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.heading,
                      ),
                    ),
                    Text(
                      monthLabel(_month),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Pill.blue('${entries.length} entries'),
            ],
          ),
          const SizedBox(height: 14),
          if (entries.isEmpty)
            EmptyState(
              icon: Icons.scale,
              title: 'Abhi koi entry nahi',
              message: monthLabel(_month),
              actionLabel: tr(st.lang, 'gilgit_add_entry'),
              onAction: () => _entryForm(context, st, w),
            )
          else
            LayoutBuilder(
              builder: (ctx, constraints) {
                final tw = constraints.maxWidth < 560
                    ? 560.0
                    : constraints.maxWidth;
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: tw,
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
                              border: Border(
                                bottom: BorderSide(color: AppColors.line),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 4,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 10,
                                    ),
                                    child: head(tr(st.lang, 'tbl_date')),
                                  ),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 10,
                                    ),
                                    decoration: const BoxDecoration(
                                      border: Border(
                                        left: BorderSide(color: AppColors.line),
                                      ),
                                    ),
                                    child: head('Machine'),
                                  ),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 10,
                                    ),
                                    decoration: const BoxDecoration(
                                      border: Border(
                                        left: BorderSide(color: AppColors.line),
                                      ),
                                    ),
                                    child: head('Chanti'),
                                  ),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 10,
                                    ),
                                    decoration: const BoxDecoration(
                                      border: Border(
                                        left: BorderSide(color: AppColors.line),
                                      ),
                                    ),
                                    child: head('Total Weight', right: true),
                                  ),
                                ),
                                const SizedBox(width: 84),
                              ],
                            ),
                          ),
                          for (var r = 0; r < entries.length; r++)
                            InkWell(
                              onTap: () => _entryForm(
                                context,
                                st,
                                w,
                                existing: entries[r],
                              ),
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
                                    Expanded(
                                      flex: 4,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 8,
                                        ),
                                        child: Row(
                                          children: [
                                            _srChip(
                                              entries[r].date.substring(8, 10),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text.rich(
                                                TextSpan(
                                                  children: [
                                                    TextSpan(
                                                      text: fmtDate(
                                                        entries[r].date,
                                                      ),
                                                      style: const TextStyle(
                                                        fontSize: 13.5,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color:
                                                            AppColors.heading,
                                                      ),
                                                    ),
                                                    TextSpan(
                                                      text:
                                                          '  ${dayName(entries[r].date)}',
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        color: AppColors.muted,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 3,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 8,
                                        ),
                                        decoration: const BoxDecoration(
                                          border: Border(
                                            left: BorderSide(
                                              color: AppColors.line,
                                            ),
                                          ),
                                        ),
                                        child: Align(
                                          alignment: Alignment.centerLeft,
                                          child: _kgChip(
                                            entries[r].machineKg,
                                            machine: true,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 3,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 8,
                                        ),
                                        decoration: const BoxDecoration(
                                          border: Border(
                                            left: BorderSide(
                                              color: AppColors.line,
                                            ),
                                          ),
                                        ),
                                        child: Align(
                                          alignment: Alignment.centerLeft,
                                          child: _kgChip(
                                            entries[r].chantiKg,
                                            machine: false,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 3,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 8,
                                        ),
                                        decoration: const BoxDecoration(
                                          border: Border(
                                            left: BorderSide(
                                              color: AppColors.line,
                                            ),
                                          ),
                                        ),
                                        child: Text(
                                          '${_kg(entries[r].totalKg)} kg',
                                          textAlign: TextAlign.right,
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.heading,
                                          ),
                                        ),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 84,
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          _iconBtn(
                                            Icons.edit,
                                            () => _entryForm(
                                              context,
                                              st,
                                              w,
                                              existing: entries[r],
                                            ),
                                            tooltip: tr(st.lang, 'common_edit'),
                                          ),
                                          const SizedBox(width: 6),
                                          _iconBtn(
                                            Icons.delete_outline,
                                            () => deleteEntry(entries[r]),
                                            tooltip: tr(
                                              st.lang,
                                              'common_delete',
                                            ),
                                          ),
                                        ],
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
                                top: BorderSide(
                                  color: AppColors.line,
                                  width: 1.2,
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 4,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 10,
                                    ),
                                    child: Text(
                                      tr(st.lang, 'common_total'),
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.heading,
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 10,
                                    ),
                                    child: Text(
                                      '${_kg(w.machineInMonth(_month))} kg',
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.heading,
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 10,
                                    ),
                                    child: Text(
                                      '${_kg(w.chantiInMonth(_month))} kg',
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.heading,
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 3,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 10,
                                    ),
                                    child: Text(
                                      '${_kg(w.kgInMonth(_month))} kg',
                                      textAlign: TextAlign.right,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.heading,
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 84,
                                  child: Text(
                                    '${entries.length} entries',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.muted,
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
      ),
    );
  }

  Future<void> _addWorker(BuildContext context, AppState st) async {
    final nameCtrl = TextEditingController();
    final ok = await showAppModal<bool>(
      context,
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr(st.lang, 'gilgit_add_worker'), style: oswaldStyle(size: 18)),
          const SizedBox(height: 12),
          FieldLabel(tr(st.lang, 'gilgit_worker_name')),
          TextField(
            controller: nameCtrl,
            autofocus: true,
            decoration: fieldDecoration(),
          ),
          const SizedBox(height: 14),
          FrostButton(
            tr(st.lang, 'common_save'),
            kind: BtnKind.primary,
            block: true,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (ok == true) {
      final err = st.addWorker(nameCtrl.text);
      if (err != null) {
        showToast(err);
      } else {
        setState(() => _sel = st.db.workers.length - 1);
      }
    }
  }

  Future<void> _renameWorker(
    BuildContext context,
    AppState st,
    Worker w,
  ) async {
    final nameCtrl = TextEditingController(text: w.name);
    final ok = await showAppModal<bool>(
      context,
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr(st.lang, 'common_edit'), style: oswaldStyle(size: 18)),
          const SizedBox(height: 12),
          FieldLabel(tr(st.lang, 'gilgit_worker_name')),
          TextField(
            controller: nameCtrl,
            autofocus: true,
            decoration: fieldDecoration(),
          ),
          const SizedBox(height: 14),
          FrostButton(
            tr(st.lang, 'common_save'),
            kind: BtnKind.primary,
            block: true,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (ok == true) await st.updateWorker(w, name: nameCtrl.text);
  }

  /// Entry add/edit: date, Machine kg, Chanti kg, note.
  Future<void> _entryForm(
    BuildContext context,
    AppState st,
    Worker w, {
    WorkerEntry? existing,
  }) async {
    final machineCtrl = TextEditingController(
      text: existing == null || existing.machineKg == 0
          ? ''
          : _kg(existing.machineKg),
    );
    final chantiCtrl = TextEditingController(
      text: existing == null || existing.chantiKg == 0
          ? ''
          : _kg(existing.chantiKg),
    );
    final noteCtrl = TextEditingController(text: existing?.note ?? '');
    var date = existing?.date ?? todayStr();
    await showAppModal<void>(
      context,
      StatefulBuilder(
        builder: (ctx, setLocal) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${existing == null ? tr(st.lang, 'gilgit_add_entry') : tr(st.lang, 'common_edit')} — ${w.name}',
              style: oswaldStyle(size: 18),
            ),
            const SizedBox(height: 12),
            FieldLabel(tr(st.lang, 'tbl_date')),
            _DateField(date: date, onPicked: (d) => setLocal(() => date = d)),
            const SizedBox(height: 10),
            FieldLabel(tr(st.lang, 'gilgit_machine')),
            TextField(
              controller: machineCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: fieldDecoration(
                hint: '0',
                icon: Icons.precision_manufacturing,
              ),
            ),
            const SizedBox(height: 10),
            FieldLabel(tr(st.lang, 'gilgit_chanti')),
            TextField(
              controller: chantiCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: fieldDecoration(hint: '0', icon: Icons.layers),
            ),
            const SizedBox(height: 10),
            FieldLabel(tr(st.lang, 'tbl_note')),
            TextField(
              controller: noteCtrl,
              decoration: fieldDecoration(icon: Icons.notes),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: FrostButton(
                    tr(st.lang, 'common_save'),
                    kind: BtnKind.primary,
                    onPressed: () {
                      final machine = double.tryParse(machineCtrl.text) ?? 0;
                      final chanti = double.tryParse(chantiCtrl.text) ?? 0;
                      final err = existing == null
                          ? st.addGilgitEntry(
                              w,
                              date,
                              machine,
                              chanti,
                              noteCtrl.text,
                            )
                          : st.updateGilgitEntry(
                              w,
                              existing,
                              date: date,
                              machineKg: machine,
                              chantiKg: chanti,
                              note: noteCtrl.text,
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
                              '${fmtDate(existing.date)} · Machine ${_kg(existing.machineKg)} kg · Chanti ${_kg(existing.chantiKg)} kg',
                        );
                        if (!ok) return;
                        final err = st.deleteGilgitEntry(w, existing);
                        if (err != null) {
                          showToast(err);
                        } else if (ctx.mounted) {
                          Navigator.of(ctx).pop();
                        }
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
          color: Colors.white,
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_month, size: 18, color: AppColors.muted),
            const SizedBox(width: 9),
            Text(
              fmtDate(date),
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: AppColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
