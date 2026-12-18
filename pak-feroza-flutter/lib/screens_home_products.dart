// Home + Products + Rate List + Settings screens (build #10 simple theme).
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:barcode_widget/barcode_widget.dart' as bw;
import 'package:flutter/foundation.dart' show kIsWeb;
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
import 'cloud_sync.dart';
import 'csv_export.dart';
import 'xlsx.dart';
import 'guide_screen.dart';
import 'pf_letterhead.dart';
import 'screens_rest.dart';
import 'screens_scan.dart';
import 'security.dart';

Future<Uint8List?> _loadLogoStatic(BuildContext context) async {
  try {
    final data = await DefaultAssetBundle.of(context).load('assets/logo.png');
    return data.buffer.asUint8List();
  } catch (_) {
    return null;
  }
}

String _todayLabel() {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  final now = DateTime.now();
  return '${days[now.weekday - 1]}, ${now.day} ${months[now.month - 1]} ${now.year}';
}

/// Product ki Rs/kg qeemat ka label: packaging mein kg/gm ho to
/// qeemat ko kg par taqseem karo (5 kg bucket ki qeemat / 5),
/// kg wale product par qeemat hi per-kg hai, warna sirf Rs qeemat.
String _priceLabel(Product p) {
  if (p.pieceWord == 'kg') return '${rs(p.price)} /kg';
  final text = '${p.packagingLabel} ${p.detail} ${p.name}'.toLowerCase();
  final kgMatch = RegExp(r'(\d+(?:\.\d+)?)\s*kg').firstMatch(text);
  double? kg;
  if (kgMatch != null) {
    kg = double.tryParse(kgMatch.group(1)!);
  } else {
    final gmMatch = RegExp(r'(\d+)\s*(?:gm|g)\b').firstMatch(text);
    if (gmMatch != null) kg = (double.tryParse(gmMatch.group(1)!) ?? 0) / 1000;
  }
  if (kg != null && kg > 0) return '${rs(p.price / kg)} /kg';
  return rs(p.price);
}

/// Stock kam hai ya nahi — 5 piece ya kam par Low Stock note.
bool _isLowStock(Product p) => p.totalPieces <= 5;

String _dateKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Packaging selector: plain bordered segments — chuna hua segment
/// navy, baqi safed. Product table aur detail dono yahi use karte
/// hain (build #10 simple look, koi gradient/shadow nahi).
class _PackagingSeg extends StatelessWidget {
  final ProductRow row;
  final Product selected;
  final ValueChanged<Product> onSelect;
  final bool compact;
  const _PackagingSeg({
    required this.row,
    required this.selected,
    required this.onSelect,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          for (final v in row.variants)
            Expanded(
              child: InkWell(
                onTap: row.hasMultipleVariants ? () => onSelect(v) : null,
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  padding: EdgeInsets.symmetric(vertical: compact ? 6 : 8),
                  alignment: Alignment.center,
                  decoration: v.id == selected.id
                      ? BoxDecoration(
                          color: AppColors.navy,
                          borderRadius: BorderRadius.circular(6),
                        )
                      : null,
                  child: Text(
                    v.packagingShort,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: compact ? 12 : 13,
                      fontWeight: v.id == selected.id
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: v.id == selected.id
                          ? Colors.white
                          : AppColors.ink2,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Plain bordered chip — chuna hua navy, baqi safed (Add Stock form
/// choice ke liye). Koi gradient/glow nahi.
class _PlainChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  const _PlainChip({required this.label, this.selected = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.navy : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: selected ? AppColors.navy : AppColors.line),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppColors.ink,
          ),
        ),
      ),
    );
  }
}

// ---------------- HOME ----------------
/// Admin button: account ki maloomat + logout (wapas login).
/// Sidebar, icon-rail, topbar avatar — sab yahi kholte hain.
void showAccountSheet(BuildContext context) {
  final st = context.read<AppState>();
  final user = CloudSync.currentUser;
  final name = user?.displayName ?? st.db.profile.shortName;
  showAppModal(
    context,
    Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            CustomerAvatar(name, size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.heading,
                    ),
                  ),
                  Text(
                    user?.email ?? tr(st.lang, 'account_offline'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        FrostButton(
          tr(st.lang, 'nav_settings'),
          icon: Icons.settings_outlined,
          block: true,
          onPressed: () {
            Navigator.of(context).pop();
            Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
          },
        ),
        const SizedBox(height: 8),
        FrostButton(
          tr(st.lang, 'account_signout'),
          icon: Icons.logout,
          kind: BtnKind.danger,
          block: true,
          onPressed: () async {
            Navigator.of(context).pop();
            if (user != null) {
              await CloudSync.signOut();
            }
            // Offline mode se bhi login screen par wapas.
            CloudSync.backToLogin();
          },
        ),
      ],
    ),
  );
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final s = st.homeStats(month: st.homeMonth);
    final overall = st.overallTotals();
    final months = st.availableMonths();
    final monthIdx = months.indexOf(st.homeMonth);
    final isCurrentMonth = st.homeMonth == monthStr(DateTime.now());
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 110),
      children: [
        _HomeTopBar(st: st),
        LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final mainCol = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _TotalSalesCard(st: st),
                const SizedBox(height: 14),
                _RefStatCards(st: st),
                const SizedBox(height: 14),
                _QuickActions(st: st),
              ],
            );
            final sideCol = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _RecentBillsCard(st: st),
                const SizedBox(height: 14),
                _WeeklySalesCard(st: st),
              ],
            );
            if (w >= 1020) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 62, child: mainCol),
                  const SizedBox(width: 16),
                  Expanded(flex: 38, child: sideCol),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [mainCol, const SizedBox(height: 14), sideCol],
            );
          },
        ),
        const SizedBox(height: 14),

        // Month switcher: current month default; ‹ › se pichle mahine dekho.
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              _MonthChevron(
                icon: Icons.chevron_left,
                tooltip: tr(st.lang, 'home_prev_month'),
                onPressed: monthIdx >= 0 && monthIdx < months.length - 1
                    ? () {
                        st.homeMonth = months[monthIdx + 1];
                        st.refresh();
                      }
                    : null,
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      monthLabel(st.homeMonth),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.heading,
                      ),
                    ),
                    if (isCurrentMonth)
                      Text(
                        tr(st.lang, 'home_this_month'),
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.muted,
                        ),
                      ),
                  ],
                ),
              ),
              _MonthChevron(
                icon: Icons.chevron_right,
                tooltip: tr(st.lang, 'home_next_month'),
                onPressed: monthIdx > 0
                    ? () {
                        st.homeMonth = months[monthIdx - 1];
                        st.refresh();
                      }
                    : null,
              ),
              if (!isCurrentMonth)
                TextButton(
                  onPressed: () {
                    st.homeMonth = monthStr(DateTime.now());
                    st.refresh();
                  },
                  child: Text(
                    tr(st.lang, 'home_this_month'),
                    style: const TextStyle(
                      color: AppColors.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final todayProfit = _ProfitCard(
              title: tr(st.lang, 'home_today_profit'),
              realised: s.todayProfitRealised,
              pending: s.todayProfitPending,
              showCostWarning: s.todayNoCost,
              onTap: () => showTodayProfitModal(context, st),
            );
            final monthProfit = _ProfitCard(
              title: isCurrentMonth
                  ? tr(st.lang, 'home_month_profit')
                  : trf(st.lang, 'home_month_profit_named', {
                      'm': monthLabel(st.homeMonth),
                    }),
              realised: s.monthProfitRealised,
              pending: s.monthProfitPending,
              showCostWarning: s.monthNoCost,
            );
            if (constraints.maxWidth >= 900) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: todayProfit),
                  const SizedBox(width: 12),
                  Expanded(child: monthProfit),
                ],
              );
            }
            return Column(children: [todayProfit, monthProfit]);
          },
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            // Aaj mile hue paise — cash, munafa nahi: bills se + khata se.
            final moneyIn = AppCard(
              child: Row(
                children: [
                  const Icon(Icons.payments, color: AppColors.ok, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr(st.lang, 'home_money_in'),
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: AppColors.muted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          rs(s.todayMoneyIn),
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: AppColors.heading,
                          ),
                        ),
                        Muted(
                          trf(st.lang, 'home_moneyin_split', {
                            'a': rs(s.todayMoneyInBills),
                            'b': rs(s.todayMoneyInKhata),
                          }),
                          size: 12,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
            final stockValue = AppCard(
              child: Row(
                children: [
                  const Icon(
                    Icons.inventory_2,
                    color: AppColors.navy2,
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr(st.lang, 'home_stock_value'),
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: AppColors.muted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          rs(st.stockValue()),
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: AppColors.heading,
                          ),
                        ),
                        Muted(tr(st.lang, 'home_stock_value_sub'), size: 12),
                      ],
                    ),
                  ),
                ],
              ),
            );
            if (constraints.maxWidth >= 900) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: moneyIn),
                  const SizedBox(width: 12),
                  Expanded(child: stockValue),
                ],
              );
            }
            return Column(children: [moneyIn, stockValue]);
          },
        ),
        _StockListCard(st: st),
        // Ab tak ka kul hisaab — ek nazar mein.
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CardTitle(
                tr(st.lang, 'home_overall_title'),
                icon: Icons.bar_chart,
              ),
              Row(
                children: [
                  Expanded(
                    child: _MiniTile(
                      icon: Icons.shopping_bag,
                      label: tr(st.lang, 'home_sold_total'),
                      value: '${overall.productsSold}',
                      color: AppColors.navy2,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MiniTile(
                      icon: Icons.payments,
                      label: tr(st.lang, 'home_money_total'),
                      value: rs(overall.moneyIn),
                      color: AppColors.ok,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MiniTile(
                      icon: Icons.trending_up,
                      label: tr(st.lang, 'home_total_profit'),
                      value: rs(overall.profitRealised + overall.profitPending),
                      color: AppColors.ok,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Mahina badalne wala gol frosted chevron button.
class _MonthChevron extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  const _MonthChevron({
    required this.icon,
    required this.tooltip,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return GlassIconButton(
      icon,
      tooltip: tooltip,
      onTap: onPressed,
      color: onPressed == null ? AppColors.muted : AppColors.navy2,
    );
  }
}

/// Home top bar (reference): search pill + date pill + avatar.
/// Neeche salaam + sync status ki chhoti patti (purani maloomat).
class _HomeTopBar extends StatelessWidget {
  final AppState st;
  const _HomeTopBar({required this.st});

  @override
  Widget build(BuildContext context) {
    final datePill = GlassSurface(
      radius: 999,
      fill: const [Color(0xE6FFFFFF), Color(0xCCFFFFFF)],
      borderColor: const Color(0xE6FFFFFF),
      blur: 14,
      shadowColor: const Color(0x140A2A5E),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.calendar_month_outlined,
              size: 17,
              color: AppColors.heading,
            ),
            const SizedBox(width: 8),
            Text(
              _todayLabel(),
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppColors.heading,
              ),
            ),
          ],
        ),
      ),
    );
    final avatar = GestureDetector(
      onTap: () => showAccountSheet(context),
      child: Container(
        width: 42,
        height: 42,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1B3A6B), Color(0xFF0A2A5E)],
          ),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Color(0x330A2A5E),
              blurRadius: 10,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: const Icon(Icons.person, size: 22, color: Colors.white),
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 700;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (wide)
              Row(
                children: [
                  Expanded(child: _HomeSearch(st: st)),
                  const SizedBox(width: 14),
                  datePill,
                  const SizedBox(width: 12),
                  avatar,
                ],
              )
            else ...[
              _HomeSearch(st: st),
              const SizedBox(height: 10),
              Row(children: [datePill]),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: const BoxDecoration(
                    color: AppColors.ok,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    tr(st.lang, 'common_greeting'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.ink2,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(child: _SyncPill(st: st)),
              ],
            ),
            const SizedBox(height: 14),
          ],
        );
      },
    );
  }
}

/// Bara navy Total Sales card (reference): aaj ki sales, pichle
/// hafte se asal % farq, aur pichle 7 din ki wave line.
class _TotalSalesCard extends StatelessWidget {
  final AppState st;
  const _TotalSalesCard({required this.st});

  @override
  Widget build(BuildContext context) {
    final trend = st.salesTrendPct();
    final values = st.weeklySales();
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF123A7A), Color(0xFF0A2A5E), Color(0xFF071F45)],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x330A2A5E),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            // Upar wali glass sheen.
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.center,
                    colors: [
                      Colors.white.withValues(alpha: 0.10),
                      Colors.white.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Icon(Icons.bar_chart, size: 56, color: Colors.white),
                  ),
                  const SizedBox(width: 18),
                  // Text apni jagah mein; wave sirf is ke baad wali
                  // jagah mein banti hai, text par kabhi nahi aati.
                  Expanded(
                    flex: 5,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr(st.lang, 'home_total_sales'),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: Colors.white.withValues(alpha: 0.75),
                          ),
                        ),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            rs(st.todaySales),
                            style: const TextStyle(
                              fontSize: 40,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        if (trend != null) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(
                                trend >= 0
                                    ? Icons.arrow_upward
                                    : Icons.arrow_downward,
                                size: 16,
                                color: trend >= 0
                                    ? const Color(0xFF4ADE80)
                                    : AppColors.accent,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  trf(
                                    st.lang,
                                    trend >= 0
                                        ? 'home_trend_up'
                                        : 'home_trend_down',
                                    {'p': '${trend.abs()}'},
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: trend >= 0
                                        ? const Color(0xFF4ADE80)
                                        : AppColors.accent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 4,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 30),
                      child: SizedBox(
                        height: 62,
                        child: CustomPaint(painter: _WavePainter(values)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 7 din ki sales ki smooth wave line (asal data; zero ho to seedhi).
class _WavePainter extends CustomPainter {
  final List<double> values;
  const _WavePainter(this.values);

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    var maxV = 0.0;
    for (final v in values) {
      if (v > maxV) maxV = v;
    }
    final pts = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      // Kinaron se halki jagah chhodo taake aakhri dot na kate.
      final x = 4 + (size.width - 12) * i / (values.length - 1);
      final t = maxV <= 0 ? 0.0 : values[i] / maxV;
      final y = size.height - 10 - t * (size.height - 26);
      pts.add(Offset(x, y));
    }
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 0; i < pts.length - 1; i++) {
      final p0 = i == 0 ? pts[i] : pts[i - 1];
      final p1 = pts[i];
      final p2 = pts[i + 1];
      final p3 = i + 2 < pts.length ? pts[i + 2] : p2;
      final c1 = Offset(
        p1.dx + (p2.dx - p0.dx) / 6,
        p1.dy + (p2.dy - p0.dy) / 6,
      );
      final c2 = Offset(
        p2.dx - (p3.dx - p1.dx) / 6,
        p2.dy - (p3.dy - p1.dy) / 6,
      );
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }
    final fill = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.refBlueLight.withValues(alpha: 0.35),
            AppColors.refBlueLight.withValues(alpha: 0.02),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.refBlueLight
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(pts.last, 5, Paint()..color = Colors.white);
    canvas.drawCircle(
      pts.last,
      5,
      Paint()
        ..color = AppColors.refBlueLight
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.values != values;
}

/// Home search: bill number, product ya customer dhoondo — result
/// par tap karne se wahi screen khulti hai (bill ki detail bhi).
class _HomeSearch extends StatefulWidget {
  final AppState st;
  const _HomeSearch({required this.st});
  @override
  State<_HomeSearch> createState() => _HomeSearchState();
}

class _HomeSearchState extends State<_HomeSearch> {
  final _ctrl = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _clear() {
    _ctrl.clear();
    setState(() => _q = '');
  }

  Widget _row(IconData icon, String title, String sub, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.wash,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 18, color: AppColors.navy2),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.heading,
                    ),
                  ),
                  Text(
                    sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, size: 17, color: AppColors.muted),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.st;
    final products = _q.isEmpty
        ? const <Product>[]
        : st.db.products
              .where(
                (p) =>
                    p.name.toLowerCase().contains(_q) || p.barcode.contains(_q),
              )
              .take(3)
              .toList();
    final sales = _q.isEmpty
        ? const <Sale>[]
        : st.db.sales
              .where(
                (s) =>
                    s.type != 'quotation' &&
                    (s.number.toLowerCase().contains(_q) ||
                        s.customerName.toLowerCase().contains(_q)),
              )
              .take(3)
              .toList();
    final customers = _q.isEmpty
        ? const <Customer>[]
        : st.db.customers
              .where((c) => c.name.toLowerCase().contains(_q))
              .take(3)
              .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SearchField(
          controller: _ctrl,
          hint: tr(st.lang, 'sale_search_hint'),
          onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
        ),
        if (_q.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(6),
            decoration: AppColors.card(radius: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (products.isEmpty && sales.isEmpty && customers.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                    child: Text(
                      tr(st.lang, 'sale_search_none'),
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                for (final p in products)
                  _row(Icons.inventory_2, p.name, p.packagingLabel, () {
                    _clear();
                    st.setTab(AppState.tabProducts);
                  }),
                for (final s in sales)
                  _row(
                    Icons.receipt_long,
                    s.customerName.isNotEmpty ? s.customerName : s.number,
                    '${s.number} · ${fmtDate(s.date)} · ${rs(s.total)}',
                    () {
                      _clear();
                      showSaleDetailModal(context, st, s);
                    },
                  ),
                for (final c in customers)
                  _row(
                    Icons.person_outline,
                    c.name,
                    c.balance > 0
                        ? '${tr(st.lang, 'home_khata_lena')}: ${rs(c.balance)}'
                        : tr(st.lang, 'nav_khata'),
                    () {
                      _clear();
                      st.setTab(AppState.tabKhata);
                    },
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Reference wale 3 stat card: Today Kharcha, Khata Lena Hai,
/// Stock Items — asal data, icon chip + bara number + pill/sub.
class _RefStatCards extends StatelessWidget {
  final AppState st;
  const _RefStatCards({required this.st});

  @override
  Widget build(BuildContext context) {
    final parties = st.db.customers.where((c) => c.balance > 0).length;
    final todayExpCount = st.db.expenses
        .where((e) => e.date == todayStr())
        .length;
    final lowCount = st.db.products.where(_isLowStock).length;
    final kharcha = _RefStatCard(
      icon: Icons.account_balance_wallet,
      chipBg: AppColors.refTintBlue,
      chipFg: AppColors.refBlue,
      label: tr(st.lang, 'home_today_kharcha'),
      value: rs(st.todayExpense),
      sub: trf(st.lang, 'home_kharchay_count', {'n': '$todayExpCount'}),
      accentLeft: true,
      onTap: () => st.setTab(AppState.tabExpenses),
    );
    final khata = _RefStatCard(
      icon: Icons.bookmark,
      chipBg: AppColors.refTintPeach,
      chipFg: AppColors.accent,
      label: tr(st.lang, 'home_khata_lena'),
      value: rs(st.khataReceivable),
      pill: st.khataReceivable > 0 ? tr(st.lang, 'report_baqaya_lena') : null,
      pillBg: AppColors.refTintPeach,
      pillFg: AppColors.warn,
      sub: trf(st.lang, 'home_from_parties', {'n': '$parties'}),
      onTap: () => st.setTab(AppState.tabKhata),
    );
    final stock = _RefStatCard(
      icon: Icons.view_in_ar,
      chipBg: AppColors.refTintBlue,
      chipFg: AppColors.refBlue,
      label: tr(st.lang, 'home_stock_items'),
      value: '${st.stockItemsCount}',
      pill: lowCount > 0
          ? '$lowCount ${tr(st.lang, 'prod_low_stock')}'
          : (st.db.products.isNotEmpty ? 'In Stock' : null),
      pillBg: lowCount > 0 ? AppColors.refTintBlue : AppColors.greenBg,
      pillFg: lowCount > 0 ? AppColors.refBlue : AppColors.ok,
      sub: rs(st.stockValue()),
      onTap: () => st.setTab(AppState.tabProducts),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 700) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: kharcha),
              const SizedBox(width: 14),
              Expanded(child: khata),
              const SizedBox(width: 14),
              Expanded(child: stock),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: kharcha),
                const SizedBox(width: 12),
                Expanded(child: stock),
              ],
            ),
            const SizedBox(height: 12),
            khata,
          ],
        );
      },
    );
  }
}

/// Ek stat card (reference): safed, radius 20, icon chip upar,
/// label, bara number, neeche pill + sub.
class _RefStatCard extends StatelessWidget {
  final IconData icon;
  final Color chipBg;
  final Color chipFg;
  final String label;
  final String value;
  final String? pill;
  final Color? pillBg;
  final Color? pillFg;
  final String? sub;
  final bool accentLeft;
  final VoidCallback onTap;
  const _RefStatCard({
    required this.icon,
    required this.chipBg,
    required this.chipFg,
    required this.label,
    required this.value,
    required this.onTap,
    this.pill,
    this.pillBg,
    this.pillFg,
    this.sub,
    this.accentLeft = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.line),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0F0A2A5E),
              blurRadius: 14,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Stack(
          children: [
            if (accentLeft)
              Positioned(
                left: -16,
                top: 6,
                bottom: 6,
                child: Container(
                  width: 4,
                  decoration: BoxDecoration(
                    color: AppColors.refBlue,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: chipBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 22, color: chipFg),
                ),
                const SizedBox(height: 12),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.heading,
                  ),
                ),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: AppColors.heading,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 7,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (pill != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: pillBg ?? AppColors.wash,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          pill!,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: pillFg ?? AppColors.navy2,
                          ),
                        ),
                      ),
                    if (sub != null)
                      Text(
                        sub!,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.muted,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Quick Actions (reference + Rate List): 7 glass tiles.
/// Desktop/tablet 4+3, mobile 3-col (aakhri tile beech mein).
class _QuickActions extends StatelessWidget {
  final AppState st;
  const _QuickActions({required this.st});

  @override
  Widget build(BuildContext context) {
    final tiles = <(IconData, String, bool, VoidCallback)>[
      (
        Icons.note_add_outlined,
        tr(st.lang, 'home_new_bill'),
        false,
        () {
          st.docType = 'bill';
          st.setTab(AppState.tabBill);
        },
      ),
      (
        Icons.view_in_ar,
        tr(st.lang, 'nav_products'),
        false,
        () => st.setTab(AppState.tabProducts),
      ),
      (
        Icons.menu_book,
        tr(st.lang, 'nav_khata'),
        false,
        () => st.setTab(AppState.tabKhata),
      ),
      (
        Icons.request_quote,
        tr(st.lang, 'nav_quotation'),
        true,
        () => st.setTab(AppState.tabQuotation),
      ),
      (
        Icons.build_outlined,
        tr(st.lang, 'nav_gilgit'),
        false,
        () => st.setTab(AppState.tabGilgit),
      ),
      (
        Icons.wallet_outlined,
        tr(st.lang, 'nav_expenses'),
        true,
        () => st.setTab(AppState.tabExpenses),
      ),
      (
        Icons.price_change_outlined,
        tr(st.lang, 'nav_ratelist'),
        false,
        () => st.setTab(AppState.tabRateList),
      ),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F0A2A5E),
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bolt, size: 22, color: AppColors.accent),
              const SizedBox(width: 8),
              Text(
                tr(st.lang, 'home_quick_actions'),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.heading,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final cols = w >= 560 ? 4 : 3;
              const gap = 12.0;
              final tileW = (w - gap * (cols - 1)) / cols;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                alignment: WrapAlignment.center,
                children: [
                  for (final t in tiles)
                    SizedBox(
                      width: tileW,
                      child: _QuickTile(
                        icon: t.$1,
                        label: t.$2,
                        peach: t.$3,
                        onTap: t.$4,
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Quick Action tile: glass tint (neela ya peach), icon + label beech mein.
class _QuickTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool peach;
  final VoidCallback onTap;
  const _QuickTile({
    required this.icon,
    required this.label,
    required this.peach,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: GlassSurface(
        radius: 16,
        fill: peach
            ? const [Color(0xE6FFF6EC), Color(0xCCFFF3E8)]
            : const [Color(0xE6F2F7FF), Color(0xCCEEF4FF)],
        borderColor: Colors.white.withValues(alpha: 0.7),
        blur: 10,
        shadowColor: const Color(0x0F0A2A5E),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 6),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 30,
                  color: peach ? AppColors.accent : AppColors.refBlue,
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.heading,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Recent Bills (reference): sab se naye 3 bills/invoices.
/// Tap par bill ki detail khulti hai; See All Sales par le jata hai.
class _RecentBillsCard extends StatelessWidget {
  final AppState st;
  const _RecentBillsCard({required this.st});

  @override
  Widget build(BuildContext context) {
    final recent = st.recentBills(3);
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F0A2A5E),
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr(st.lang, 'home_recent_bills'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.heading,
                  ),
                ),
              ),
              GestureDetector(
                onTap: () => st.setTab(AppState.tabSales),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      tr(st.lang, 'home_see_all'),
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 3),
                    const Icon(
                      Icons.arrow_forward,
                      size: 16,
                      color: AppColors.accent,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (recent.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr(st.lang, 'home_no_bills'),
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.heading,
                    ),
                  ),
                  const SizedBox(height: 10),
                  FrostButton(
                    tr(st.lang, 'home_new_bill'),
                    small: true,
                    kind: BtnKind.primary,
                    icon: Icons.add,
                    onPressed: () {
                      st.docType = 'bill';
                      st.setTab(AppState.tabBill);
                    },
                  ),
                ],
              ),
            )
          else
            for (var i = 0; i < recent.length; i++) ...[
              GestureDetector(
                onTap: () => showSaleDetailModal(context, st, recent[i]),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  child: Row(
                    children: [
                      _NavyAvatar(
                        recent[i].customerName.isNotEmpty
                            ? recent[i].customerName
                            : 'Cash',
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              recent[i].customerName.isNotEmpty
                                  ? recent[i].customerName
                                  : 'Cash customer',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.heading,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '#${recent[i].number} • ${fmtDate(recent[i].date)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            rs(recent[i].total),
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.heading,
                            ),
                          ),
                          const SizedBox(height: 4),
                          _billPill(st, recent[i]),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (i < recent.length - 1)
                const Divider(height: 1, color: Color(0xFFEDF2F9)),
            ],
        ],
      ),
    );
  }

  Widget _billPill(AppState st, Sale s) {
    final (String text, Color bg, Color fg) = s.customerId.isNotEmpty
        ? (tr(st.lang, 'nav_khata'), AppColors.refTintBlue, AppColors.refBlue)
        : s.paid >= s.total
        ? (tr(st.lang, 'home_paid'), AppColors.greenBg, AppColors.ok)
        : (tr(st.lang, 'khata_baqaya'), AppColors.refTintPeach, AppColors.warn);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

/// Navy gol avatar, safed initials (reference).
class _NavyAvatar extends StatelessWidget {
  final String name;
  const _NavyAvatar(this.name);

  @override
  Widget build(BuildContext context) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    final initials = parts.isEmpty
        ? '?'
        : (parts.length == 1 ? parts[0][0] : '${parts[0][0]}${parts[1][0]}')
              .toUpperCase();
    return Container(
      width: 46,
      height: 46,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1B3A6B), Color(0xFF0A2A5E)],
        ),
        shape: BoxShape.circle,
      ),
      child: Text(
        initials,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}

/// Weekly Sales (reference): pichle 7 din ke neelay bars, sab se
/// bara navy, kul raqam + tareekh ki range upar.
class _WeeklySalesCard extends StatelessWidget {
  final AppState st;
  const _WeeklySalesCard({required this.st});

  @override
  Widget build(BuildContext context) {
    final values = st.weeklySales();
    final total = values.fold(0.0, (a, b) => a + b);
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final labels = [
      for (var i = 0; i < 7; i++)
        days[today.subtract(Duration(days: 6 - i)).weekday - 1],
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F0A2A5E),
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.bar_chart, size: 22, color: AppColors.heading),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tr(st.lang, 'home_weekly_sales'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.heading,
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    rs(total),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.heading,
                    ),
                  ),
                  Text(
                    '${fmtDate(_dateKey(today.subtract(const Duration(days: 6))))} – ${fmtDate(_dateKey(today))}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          _WeeklyBars(values: values, labels: labels),
        ],
      ),
    );
  }
}

/// 7 din ke bars: neela gradient, sab se bara navy.
class _WeeklyBars extends StatelessWidget {
  final List<double> values;
  final List<String> labels;
  const _WeeklyBars({required this.values, required this.labels});

  @override
  Widget build(BuildContext context) {
    var maxV = 0.0;
    var maxI = 0;
    for (var i = 0; i < values.length; i++) {
      if (values[i] > maxV) {
        maxV = values[i];
        maxI = i;
      }
    }
    const chartH = 120.0;
    return Column(
      children: [
        SizedBox(
          height: chartH,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < values.length; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: Container(
                      height: maxV <= 0
                          ? 6
                          : (8 + (chartH - 8) * (values[i] / maxV)),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: i == maxI && maxV > 0
                              ? const [Color(0xFF1B3A6B), Color(0xFF0A2A5E)]
                              : const [
                                  AppColors.refBlueLight,
                                  AppColors.refBlue,
                                ],
                        ),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(6),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var i = 0; i < values.length; i++)
              Expanded(
                child: Text(
                  labels[i],
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink2,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Home stock list — har product (har packaging variant alag row)
/// kitna stock pada hai, aur uski stock cost. Cost halki si, side
/// mein, chhote muted text mein — Home par zyada text nahi hona
/// chahiye. Cost = variant ka stock × us variant ki apni cost price
/// (900 gm bottle ki cost 5 kg bucket se alag hoti hai); cost 0/unset
/// ya stock 0 ho to dash dikhao, Rs 0 nahi.
class _StockListCard extends StatelessWidget {
  final AppState st;
  const _StockListCard({required this.st});

  @override
  Widget build(BuildContext context) {
    final products = st.db.products;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CardTitle(tr(st.lang, 'home_stock_title'), icon: Icons.inventory_2),
          if (products.isEmpty)
            EmptyState(
              icon: Icons.inventory_2_outlined,
              title: tr(st.lang, 'prod_none'),
              actionLabel: tr(st.lang, 'prod_add'),
              onAction: () => st.setTab(AppState.tabProducts),
            )
          else
            for (var i = 0; i < products.length; i++) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        products[i].name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.heading,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Pill.blue(products[i].stockLabel),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 100,
                      child: Text(
                        products[i].stockCost > 0
                            ? 'cost ${rs(products[i].stockCost)}'
                            : '–',
                        textAlign: TextAlign.right,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (i < products.length - 1)
                const Divider(height: 1, color: Color(0xFFEDF2F9)),
            ],
        ],
      ),
    );
  }
}

/// Munafa card — mila hua (green) vs baqaya (amber), plain words.
class _ProfitCard extends StatelessWidget {
  final String title;
  final double realised;
  final double pending;
  final bool showCostWarning;
  final VoidCallback? onTap;
  const _ProfitCard({
    required this.title,
    required this.realised,
    required this.pending,
    this.showCostWarning = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final card = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.trending_up, size: 24, color: AppColors.navy2),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.heading,
                  ),
                ),
              ),
              Text(
                trfc('home_profit_total', {'t': rs(realised + pending)}),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.heading,
                ),
              ),
              if (onTap != null) ...[
                const SizedBox(width: 2),
                const Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: AppColors.muted,
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.wash,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.line),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    trc('home_profit_received'),
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  rs(realised),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ok,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.wash,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.line),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    trc('home_profit_pending'),
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  rs(pending),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.warn,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Muted(trc('home_profit_note'), size: 12),
          if (showCostWarning) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.wash,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.line),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    size: 16,
                    color: AppColors.warn,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      trc('home_cost_warning'),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.warn,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
    if (onTap == null) return card;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: card,
    );
  }
}

/// Aaj ka munafa — product-wise detail (aaj ke card par tap karo).
Future<void> showTodayProfitModal(BuildContext context, AppState st) async {
  final rows = st.perProductForDay(todayStr());
  final h = st.homeStats();
  await showAppModal<void>(
    context,
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          tr(st.lang, 'home_today_profit_detail'),
          style: oswaldStyle(size: 18),
        ),
        const SizedBox(height: 6),
        Muted(
          trf(st.lang, 'home_profit_split_short', {
            'a': rs(h.todayProfitRealised),
            'b': rs(h.todayProfitPending),
          }),
          size: 12,
        ),
        const SizedBox(height: 12),
        if (rows.isEmpty)
          Muted(tr(st.lang, 'home_no_today_sales'), size: 13)
        else
          for (final r in rows) ...[
            _DayProductRow(row: r),
            const SizedBox(height: 8),
          ],
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: FrostButton(
                tr(st.lang, 'common_close'),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _DayProductRow extends StatelessWidget {
  final Map<String, dynamic> row;
  const _DayProductRow({required this.row});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: AppColors.card(radius: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  row['name'] as String,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.heading,
                  ),
                ),
              ),
              Text(
                trfc('home_day_row_qty', {'q': '${row['qty']}'}),
                style: const TextStyle(fontSize: 13, color: AppColors.muted),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            trfc('home_day_row_total', {
              'a': rs(row['rev'] as double),
              'b': rs(row['cost'] as double),
              'c': rs(row['gross'] as double),
            }),
            style: const TextStyle(fontSize: 13),
          ),
          Text(
            trfc('home_day_row_split', {
              'a': rs(row['realised'] as double),
              'b': rs(row['pending'] as double),
            }),
            style: const TextStyle(fontSize: 13, color: AppColors.ink2),
          ),
        ],
      ),
    );
  }
}

/// Chhota tile: pastel circle icon + bada number + 1-2 lafzon ka label.
class _MiniTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  const _MiniTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.wash,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          Icon(icon, size: 22, color: color),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.heading,
              ),
            ),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.muted,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

/// Sync indicator: cloud sync ho raha hai to 'Data save hai ✓' +
/// aakhri sync ka waqt; warna offline note.
class _SyncPill extends StatelessWidget {
  final AppState st;
  const _SyncPill({required this.st});

  @override
  Widget build(BuildContext context) {
    final user = CloudSync.currentUser;
    final synced = user != null && st.lastSyncAt > 0;
    final time = st.lastSyncAt > 0 ? _syncTimeLabel(st.lastSyncAt) : null;
    // Mobile par chhoti chip ('Offline') taake text kate nahi.
    final narrow = MediaQuery.sizeOf(context).width < 700;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: synced ? AppColors.greenBg : AppColors.wash,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: synced ? const Color(0xFFBFE6CC) : AppColors.line,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            synced ? Icons.cloud_done : Icons.cloud_off,
            size: 15,
            color: synced ? AppColors.ok : AppColors.muted,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              synced
                  ? trf(st.lang, 'home_synced', {
                      't': time != null ? ' · $time' : '',
                    })
                  : tr(st.lang, narrow ? 'home_offline_short' : 'home_offline'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: synced ? AppColors.ok : AppColors.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _syncTimeLabel(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  final now = DateTime.now();
  final hh = d.hour.toString().padLeft(2, '0');
  final mm = d.minute.toString().padLeft(2, '0');
  if (d.year == now.year && d.month == now.month && d.day == now.day) {
    return trfc('sync_time_today', {'t': '$hh:$mm'});
  }
  return '${fmtDate('${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}')} $hh:$mm';
}

/// Captures the letterhead rate-list preview at 3x, writes it to the
/// temp directory as NA-Traders-Rate-List.png and opens the system
/// share sheet so he can pick WhatsApp himself.
Future<void> _shareRateListImage(GlobalKey boundaryKey) async {
  final boundary =
      boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
  if (boundary == null) {
    showToast(trc('home_rate_fail'));
    return;
  }
  final image = await boundary.toImage(pixelRatio: 3.0);
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  if (byteData == null) return;
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/Pak-Feroza-Rate-List.png');
  await file.writeAsBytes(byteData.buffer.asUint8List());
  await Share.shareXFiles([
    XFile(file.path, mimeType: 'image/png'),
  ], text: 'Pak Feroza — Rate List');
  showToast(trc('home_rate_shared'));
}

/// Template design wali rate-list image — wahi layout, table aur
/// totals jo rate-list PDF mein hain: logo + teal/orange title,
/// ribbon, teal RATE LIST heading, Sr / Product / Packaging / Rate
/// table, Contact us block, orange/teal footer bar.
class _RateListImageCard extends StatelessWidget {
  final List<Product> products;
  final CompanyProfile profile;
  final Map<String, double> priceOverrides;
  const _RateListImageCard({
    required this.products,
    required this.profile,
    this.priceOverrides = const {},
  });

  @override
  Widget build(BuildContext context) {
    // One single table for all products — no category headings — with
    // one continuous serial number and zebra-striped body rows.
    final hasWs = products.any((p) => p.wsPrice > 0);
    var sr = 0;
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
                PfDocTitle(
                  'RATE LIST',
                  '${profile.shortName} · ${fmtDate(DateTime.now().toIso8601String().substring(0, 10))}',
                ),
                Table(
                  border: TableBorder.all(color: AppColors.line),
                  columnWidths: {
                    0: const FlexColumnWidth(0.5),
                    1: const FlexColumnWidth(3),
                    2: const FlexColumnWidth(1.4),
                    3: const FlexColumnWidth(1),
                    if (hasWs) 4: const FlexColumnWidth(1),
                  },
                  children: [
                    TableRow(
                      decoration: const BoxDecoration(color: pfTableTeal),
                      children: [
                        _rlCell('SR', bold: true, right: true, header: true),
                        _rlCell('Product', bold: true, header: true),
                        _rlCell('Packaging', bold: true, header: true),
                        _rlCell('Rate', bold: true, right: true, header: true),
                        if (hasWs)
                          _rlCell(
                            'Wholesale',
                            bold: true,
                            right: true,
                            header: true,
                          ),
                      ],
                    ),
                    for (var i = 0; i < products.length; i++)
                      TableRow(
                        decoration: BoxDecoration(
                          color: i.isOdd ? pfZebra : Colors.white,
                        ),
                        children: [
                          _rlCell('${++sr}', right: true),
                          _rlCell(products[i].name),
                          _rlCell(products[i].packagingLabel),
                          _rlCell(
                            rs(
                              priceOverrides[products[i].id] ??
                                  products[i].price,
                            ),
                            right: true,
                            bold: true,
                          ),
                          if (hasWs)
                            _rlCell(
                              products[i].wsPrice > 0
                                  ? rs(products[i].wsPrice)
                                  : '—',
                              right: true,
                            ),
                        ],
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
      textAlign: right ? TextAlign.right : TextAlign.left,
      style: TextStyle(
        fontSize: 11.5,
        color: header ? Colors.white : AppColors.ink,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      ),
    ),
  );
}

// ---------------- RATE LIST ----------------
/// Rate List screen: customer chuno (ya Sab Customers = standard
/// rate), product search karo, Rate (standard) aur Customer Rate
/// dono badle ja sakte hain. Save par standard rate product par aur
/// customer rate us customer par save hota hai. PDF / Print /
/// WhatsApp image — teeno letterhead design mein.
class RateListScreen extends StatefulWidget {
  const RateListScreen({super.key});
  @override
  State<RateListScreen> createState() => _RateListScreenState();
}

class _RateListScreenState extends State<RateListScreen> {
  final _searchCtrl = TextEditingController();
  final _boundaryKey = GlobalKey();
  Customer? _picked;
  final _stdCtrls = <String, TextEditingController>{};
  final _custCtrls = <String, TextEditingController>{};
  bool _loaded = false;

  String _fmt(double v) => v == v.roundToDouble() ? '${v.toInt()}' : '$v';

  void _load(AppState st) {
    // Controllers dobara istemal karo (dispose sirf dispose() mein) —
    // build ke beech dispose karna TextField ko kharab kar sakta hai.
    for (final p in st.db.products) {
      final std = _stdCtrls.putIfAbsent(p.id, () => TextEditingController());
      std.text = _fmt(p.price);
      final cust = _custCtrls.putIfAbsent(p.id, () => TextEditingController());
      cust.text = _fmt(_picked?.rates[p.id] ?? p.price);
    }
    _loaded = true;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    for (final c in _stdCtrls.values) {
      c.dispose();
    }
    for (final c in _custCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// PDF/image ke liye effective rates: customer chuna ho to us ke
  /// rates, warna standard rates (jo field mein likhe hon).
  Map<String, double> _overrides(AppState st) {
    final out = <String, double>{};
    for (final p in st.db.products) {
      final std = double.tryParse(_stdCtrls[p.id]?.text ?? '') ?? p.price;
      final eff = _picked == null
          ? std
          : (double.tryParse(_custCtrls[p.id]?.text ?? '') ?? std);
      if (eff > 0 && eff != p.price) out[p.id] = eff;
    }
    return out;
  }

  /// Rate List Excel (F3): screen par jo rates dikh rahe hain
  /// (search filter + chuna hua customer) wahi export hote hain.
  Future<void> _exportRateExcel(AppState st, List<Product> products) async {
    double stdOf(Product p) =>
        double.tryParse(_stdCtrls[p.id]?.text ?? '') ?? p.price;
    double custOf(Product p) =>
        double.tryParse(_custCtrls[p.id]?.text ?? '') ?? stdOf(p);
    final bytes = buildTableXlsx(
      sheetName: 'Rate List',
      titleLines: [
        '${st.db.profile.shortName} — Rate List',
        _picked == null
            ? 'Sab Customers (Standard Rate)'
            : 'Customer: ${_picked!.name}',
        'Date: ${fmtDate(todayStr())}',
      ],
      headers: [
        'SR',
        'Product',
        'Packaging',
        'Rate (Rs)',
        if (_picked != null) 'Customer Rate (Rs)',
      ],
      rows: [
        for (var i = 0; i < products.length; i++)
          [
            i + 1,
            products[i].name,
            products[i].packagingLabel,
            stdOf(products[i]),
            if (_picked != null) custOf(products[i]),
          ],
      ],
      summaryRows: [
        ['Products', products.length],
      ],
      colWidths: const [7, 30, 24, 14, 18],
    );
    await shareFile(
      bytes,
      'Pak-Feroza-Rate-List.xlsx',
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );
  }

  Future<void> _save(AppState st) async {
    var changed = false;
    for (final p in st.db.products) {
      final std = double.tryParse(_stdCtrls[p.id]?.text ?? '');
      if (std != null && std > 0 && std != p.price) {
        p.price = std;
        changed = true;
      }
      if (_picked != null) {
        final cr = double.tryParse(_custCtrls[p.id]?.text ?? '');
        if (cr != null && cr > 0 && _picked!.rates[p.id] != cr) {
          _picked!.rates[p.id] = cr;
          changed = true;
        }
      }
    }
    if (changed) {
      await st.persist();
      if (mounted) {
        _load(st);
        setState(() {});
      }
    }
    showToast('Rate save ho gaya');
  }

  Future<void> _pdfAndShare(AppState st) async {
    final logo = await _loadLogoStatic(context);
    await _save(st);
    if (!mounted) return;
    final bytes = await buildRateListPdf(
      st.db.products,
      logo,
      profile: st.db.profile,
      priceOverrides: _overrides(st),
      customerName: _picked?.name,
    );
    await sharePdf(bytes, 'Pak-Feroza-Rate-List.pdf');
  }

  /// Saada rate input: safed, halki border, bold number.
  Widget _rateField(TextEditingController? ctrl, {bool enabled = true}) {
    return Container(
      decoration: BoxDecoration(
        color: enabled ? Colors.white : AppColors.wash,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.line),
      ),
      child: TextField(
        controller: ctrl,
        enabled: enabled,
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: enabled ? AppColors.heading : AppColors.muted,
        ),
        decoration: const InputDecoration(
          border: InputBorder.none,
          isDense: true,
          contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 11),
          suffixIcon: Icon(Icons.edit, size: 15, color: AppColors.muted),
          suffixIconConstraints: BoxConstraints(minWidth: 28, minHeight: 28),
        ),
        onChanged: (_) => setState(() {}),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    if (!_loaded || _stdCtrls.length != st.db.products.length) _load(st);
    final q = _searchCtrl.text.trim().toLowerCase();
    final products = q.isEmpty
        ? st.db.products
        : st.db.products
              .where((p) => p.name.toLowerCase().contains(q))
              .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 110),
      children: [
        ScreenHeader(
          title: tr(st.lang, 'nav_ratelist'),
          subtitle: tr(st.lang, 'home_rate_sub'),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final search = SearchField(
              controller: _searchCtrl,
              hint: tr(st.lang, 'prod_search'),
              onChanged: (_) => setState(() {}),
            );
            final picker = DropdownButtonFormField<String>(
              initialValue: _picked?.id ?? '',
              isExpanded: true,
              decoration: fieldDecoration(icon: Icons.person_outline),
              dropdownColor: Colors.white.withValues(alpha: 0.97),
              borderRadius: BorderRadius.circular(14),
              items: [
                const DropdownMenuItem(
                  value: '',
                  child: Text(
                    'Sab Customers (Standard Rate)',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                for (final c in st.db.customers)
                  DropdownMenuItem(
                    value: c.id,
                    child: Text(c.name, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() {
                _picked = (v == null || v.isEmpty)
                    ? null
                    : st.db.customers.where((c) => c.id == v).firstOrNull;
                _load(st);
              }),
            );
            if (constraints.maxWidth >= 700) {
              return Row(
                children: [
                  Expanded(child: search),
                  const SizedBox(width: 10),
                  Expanded(child: picker),
                ],
              );
            }
            return Column(
              children: [search, const SizedBox(height: 8), picker],
            );
          },
        ),
        const SizedBox(height: 12),
        if (products.isEmpty)
          AppCard(
            child: EmptyState(
              icon: Icons.price_change_outlined,
              title: tr(st.lang, 'prod_none'),
              actionLabel: tr(st.lang, 'prod_add'),
              onAction: () => st.setTab(AppState.tabProducts),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 700) {
                return _RateTable(
                  products: products,
                  stdCtrls: _stdCtrls,
                  custCtrls: _custCtrls,
                  customerPicked: _picked != null,
                  rateField: _rateField,
                );
              }
              // Mobile par bhi proper table (headers ke saath);
              // chaudi table horizontal scroll hoti hai.
              return _RateTable(
                products: products,
                stdCtrls: _stdCtrls,
                custCtrls: _custCtrls,
                customerPicked: _picked != null,
                rateField: _rateField,
              );
            },
          ),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, constraints) {
            final info = Pill.blue(
              '${products.length} ${tr(st.lang, 'nav_products')}${_picked == null ? '' : ' · ${_picked!.name}'}',
            );
            final buttons = Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FrostButton(
                  'Rate Save Karein',
                  icon: Icons.check_circle,
                  kind: BtnKind.primary,
                  onPressed: () => _save(st),
                ),
                FrostButton(
                  'Rate List PDF',
                  icon: Icons.picture_as_pdf,
                  onPressed: () => _pdfAndShare(st),
                ),
                FrostButton(
                  tr(st.lang, 'report_print'),
                  icon: Icons.print,
                  onPressed: () => _pdfAndShare(st),
                ),
                FrostButton(
                  tr(st.lang, 'common_send_whatsapp'),
                  icon: Icons.share,
                  onPressed: () async {
                    await _save(st);
                    await _shareRateListImage(_boundaryKey);
                  },
                ),
                FrostButton(
                  tr(st.lang, 'prod_export_excel'),
                  icon: Icons.table_view_outlined,
                  onPressed: () => _exportRateExcel(st, products),
                ),
              ],
            );
            if (constraints.maxWidth >= 700) {
              return Row(
                children: [
                  info,
                  const SizedBox(width: 12),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: buttons,
                    ),
                  ),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [info, const SizedBox(height: 10), buttons],
            );
          },
        ),
        const SizedBox(height: 14),
        // WhatsApp par jaane wali letterhead image ki preview —
        // bilkul wahi jo share hogi.
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.line),
            ),
            clipBehavior: Clip.antiAlias,
            child: RepaintBoundary(
              key: _boundaryKey,
              child: _RateListImageCard(
                products: st.db.products,
                profile: st.db.profile,
                priceOverrides: _overrides(st),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Desktop rate table: SR | Product | Packaging | Rate (Rs) | Customer Rate.
/// Mockup style: halki neeli header patti, SR soft chip, frosted rate inputs.
class _RateTable extends StatelessWidget {
  final List<Product> products;
  final Map<String, TextEditingController> stdCtrls;
  final Map<String, TextEditingController> custCtrls;
  final bool customerPicked;
  final Widget Function(TextEditingController?, {bool enabled}) rateField;
  const _RateTable({
    required this.products,
    required this.stdCtrls,
    required this.custCtrls,
    required this.customerPicked,
    required this.rateField,
  });

  Widget _head(String text, int flex, {bool left = false, bool last = false}) =>
      Expanded(
        flex: flex,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
          decoration: BoxDecoration(
            border: Border(
              right: last
                  ? BorderSide.none
                  : const BorderSide(color: AppColors.line),
            ),
          ),
          child: Text(
            text,
            textAlign: left ? TextAlign.left : TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.heading,
            ),
          ),
        ),
      );

  Widget _cellBox(int flex, Widget child, {bool last = false}) => Expanded(
    flex: flex,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        border: Border(
          right: last
              ? BorderSide.none
              : const BorderSide(color: AppColors.line),
        ),
      ),
      child: child,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final table = Container(
      decoration: AppColors.card(radius: 8),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            decoration: const BoxDecoration(
              color: AppColors.tableHead,
              border: Border(bottom: BorderSide(color: AppColors.line)),
            ),
            child: Row(
              children: [
                _head('SR', 1),
                _head('Product', 4, left: true),
                _head('Packaging', 3, left: true),
                _head('Rate (Rs)', 3),
                _head('Customer Rate', 3, last: true),
              ],
            ),
          ),
          for (var i = 0; i < products.length; i++)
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
                  _cellBox(
                    1,
                    Text(
                      '${i + 1}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.heading,
                      ),
                    ),
                  ),
                  _cellBox(
                    4,
                    Text(
                      products[i].name,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.heading,
                      ),
                    ),
                  ),
                  _cellBox(
                    3,
                    Text(
                      products[i].packagingLabel,
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                  _cellBox(3, rateField(stdCtrls[products[i].id])),
                  _cellBox(
                    3,
                    rateField(
                      custCtrls[products[i].id],
                      enabled: customerPicked,
                    ),
                    last: true,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 640) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(width: 640, child: table),
          );
        }
        return table;
      },
    );
  }
}

// ---------------- SETTINGS ----------------
/// Settings — pushed screen, saaf single list: Account, Total
/// Earning, Month Report, Delete Security, Scan Settings, Backup,
/// Company Profile, App settings, Guide, Clear All Data.
/// Security safeguards waisay hi hain jaisay pehle thay.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String? _open; // khuli hui row ka naam

  void _toggle(String key) => setState(() => _open = _open == key ? null : key);

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final p = st.db.profile;
    final user = CloudSync.currentUser;
    final t = st.overallTotals();
    return Scaffold(
      body: SafeArea(
        child: DesktopCenter(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 40),
            children: [
              ScreenHeader(
                title: tr(st.lang, 'settings_title'),
                subtitle: '${p.shortName} · ${tr(st.lang, 'settings_app')}',
                showBack: true,
              ),
              AppCard(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Column(
                  children: [
                    _SettingsRow(
                      icon: Icons.person_outline,
                      title: 'Account',
                      subtitle: user != null
                          ? '${user.displayName ?? p.shortName} · ${user.email ?? ''}'
                          : tr(st.lang, 'account_offline'),
                      expanded: _open == 'account',
                      onTap: () => _toggle('account'),
                      child: _AccountContent(st: st),
                    ),
                    const Padding(
                      padding: EdgeInsets.only(left: 64),
                      child: Divider(height: 1, color: AppColors.line),
                    ),
                    _SettingsRow(
                      icon: Icons.account_balance_wallet_outlined,
                      peach: true,
                      title: tr(st.lang, 'set_total_earning'),
                      subtitle: rs(t.moneyIn),
                      expanded: _open == 'earning',
                      onTap: () => _toggle('earning'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.payments,
                                color: AppColors.ok,
                                size: 28,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tr(st.lang, 'set_money_in'),
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: AppColors.ink2,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      rs(t.moneyIn),
                                      style: const TextStyle(
                                        fontSize: 26,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.ok,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          _EarnRow(
                            tr(st.lang, 'report_total_sale'),
                            rs(t.revenue),
                          ),
                          _EarnRow(
                            tr(st.lang, 'home_total_profit'),
                            rs(t.profitRealised + t.profitPending),
                          ),
                          _EarnRow(
                            tr(st.lang, 'set_profit_received'),
                            rs(t.profitRealised),
                            color: AppColors.ok,
                          ),
                          _EarnRow(
                            tr(st.lang, 'set_profit_pending'),
                            rs(t.profitPending),
                            color: AppColors.warn,
                          ),
                          _EarnRow(
                            tr(st.lang, 'set_products_sold'),
                            '${t.productsSold}',
                          ),
                          _EarnRow('Bills', '${t.billsCount}'),
                          _EarnRow(
                            tr(st.lang, 'set_expenses'),
                            rs(t.totalExp),
                            color: AppColors.bad,
                          ),
                          _EarnRow(
                            tr(st.lang, 'set_real_profit'),
                            rs(t.profitRealised - t.totalExp),
                            bold: true,
                          ),
                        ],
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.only(left: 64),
                      child: Divider(height: 1, color: AppColors.line),
                    ),
                    _SettingsRow(
                      icon: Icons.bar_chart,
                      title: tr(st.lang, 'settings_month_report'),
                      subtitle: tr(st.lang, 'settings_month_report_sub'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const ReportScreen()),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.only(left: 64),
                      child: Divider(height: 1, color: AppColors.line),
                    ),
                    _SettingsRow(
                      icon: Icons.shield_outlined,
                      peach: true,
                      title: tr(st.lang, 'sec_title'),
                      subtitle: st.hasDeleteCode
                          ? tr(st.lang, 'sec_is_set')
                          : tr(st.lang, 'sec_not_set'),
                      trailing: FrostButton(
                        st.hasDeleteCode
                            ? tr(st.lang, 'sec_change')
                            : tr(st.lang, 'sec_set'),
                        small: true,
                        onPressed: () => showSetDeleteCodeDialog(context, st),
                      ),
                      onTap: () => showSetDeleteCodeDialog(context, st),
                    ),
                    const Padding(
                      padding: EdgeInsets.only(left: 64),
                      child: Divider(height: 1, color: AppColors.line),
                    ),
                    _SettingsRow(
                      icon: Icons.qr_code_scanner,
                      title: tr(st.lang, 'set_scan_settings'),
                      subtitle: tr(st.lang, 'scan_usb'),
                      onTap: () => showScanPopup(context, st),
                    ),
                    const Padding(
                      padding: EdgeInsets.only(left: 64),
                      child: Divider(height: 1, color: AppColors.line),
                    ),
                    _SettingsRow(
                      icon: Icons.cloud_upload_outlined,
                      peach: true,
                      title: tr(st.lang, 'set_backup'),
                      subtitle: tr(st.lang, 'settings_export_csv_sub'),
                      trailing: FrostButton(
                        tr(st.lang, 'set_backup'),
                        small: true,
                        onPressed: () async {
                          final csv = buildFullCsv(st.db);
                          await shareFile(
                            utf8.encode(csv),
                            'Pak-Feroza-Data-Backup.csv',
                            'text/csv',
                          );
                        },
                      ),
                      onTap: () async {
                        final csv = buildFullCsv(st.db);
                        await shareFile(
                          utf8.encode(csv),
                          'Pak-Feroza-Data-Backup.csv',
                          'text/csv',
                        );
                      },
                    ),
                    const Padding(
                      padding: EdgeInsets.only(left: 64),
                      child: Divider(height: 1, color: AppColors.line),
                    ),
                    _SettingsRow(
                      icon: Icons.business_outlined,
                      title: tr(st.lang, 'settings_company'),
                      subtitle: '${p.name} · ${p.phone1}',
                      trailing: FrostButton(
                        tr(st.lang, 'common_edit'),
                        small: true,
                        onPressed: () => showCompanyProfileModal(context, st),
                      ),
                      onTap: () => showCompanyProfileModal(context, st),
                    ),
                    const Padding(
                      padding: EdgeInsets.only(left: 64),
                      child: Divider(height: 1, color: AppColors.line),
                    ),
                    _SettingsRow(
                      icon: Icons.tune,
                      peach: true,
                      title: tr(st.lang, 'settings_app'),
                      subtitle: tr(st.lang, 'settings_big_text'),
                      expanded: _open == 'app',
                      onTap: () => _toggle('app'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SwitchListTile(
                            title: Text(
                              tr(st.lang, 'settings_big_text'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              tr(st.lang, 'settings_big_text_sub'),
                              style: const TextStyle(color: AppColors.ink2),
                            ),
                            value: st.bigText,
                            activeThumbColor: AppColors.accent,
                            contentPadding: EdgeInsets.zero,
                            onChanged: (v) => st.setBigText(v),
                          ),
                          const SizedBox(height: 6),
                          const FieldLabel('Language / Zaban'),
                          SegControl<String>(
                            options: const [
                              ('ur', 'Roman Urdu'),
                              ('en', 'English'),
                            ],
                            value: st.lang,
                            onChanged: (v) => st.setLang(v),
                          ),
                          Muted(tr(st.lang, 'settings_language_sub'), size: 12),
                        ],
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.only(left: 64),
                      child: Divider(height: 1, color: AppColors.line),
                    ),
                    _SettingsRow(
                      icon: Icons.menu_book_outlined,
                      title: tr(st.lang, 'settings_guide'),
                      subtitle: tr(st.lang, 'settings_guide_sub'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const GuideScreen()),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.only(left: 64),
                      child: Divider(height: 1, color: AppColors.line),
                    ),
                    _SettingsRow(
                      icon: Icons.science_outlined,
                      peach: true,
                      title: tr(st.lang, 'settings_demo'),
                      subtitle: tr(st.lang, 'settings_demo_sub'),
                      trailing: FrostButton(
                        tr(st.lang, 'settings_demo'),
                        small: true,
                        onPressed: () async {
                          await st.loadDemoData();
                          showToast(tr(st.lang, 'set_demo_added'));
                        },
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.only(left: 64),
                      child: Divider(height: 1, color: AppColors.line),
                    ),
                    _SettingsRow(
                      icon: Icons.delete_outline,
                      danger: true,
                      title: tr(st.lang, 'settings_clear_all'),
                      subtitle:
                          '${st.db.products.length} products · ${st.db.sales.length} sales · ${st.db.customers.length} customers · ${st.db.expenses.length} kharchay',
                      trailing: FrostButton(
                        tr(st.lang, 'settings_clear_all'),
                        small: true,
                        kind: BtnKind.danger,
                        onPressed: () => _showClearAllSheet(context, st),
                      ),
                      onTap: () => _showClearAllSheet(context, st),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Settings ki ek list row: saada icon + naam + chhoti tafseel +
/// chevron ya button. [child] ho to row khul kar tafseel dikhati
/// hai. Danger row navy hai — red kabhi nahi.
class _SettingsRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Widget? child;
  final bool expanded;
  final bool peach;
  final bool danger;
  const _SettingsRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.trailing,
    this.child,
    this.expanded = false,
    this.peach = false,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: danger ? AppColors.navy : AppColors.wash,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: danger ? AppColors.navy : AppColors.line,
                    ),
                  ),
                  child: Icon(
                    icon,
                    size: 22,
                    color: danger ? Colors.white : AppColors.navy2,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.heading,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (trailing != null)
                  trailing!
                else
                  Icon(
                    child != null
                        ? (expanded
                              ? Icons.keyboard_arrow_up
                              : Icons.keyboard_arrow_down)
                        : Icons.chevron_right,
                    size: 20,
                    color: AppColors.muted,
                  ),
              ],
            ),
          ),
        ),
        if (child != null && expanded)
          Padding(
            padding: const EdgeInsets.fromLTRB(64, 0, 10, 14),
            child: child!,
          ),
      ],
    );
  }
}

/// Account row ki tafseel: signed-in user + sign out, ya Gmail
/// sign-in (purana _AccountCard wala behaviour, waisa hi).
class _AccountContent extends StatelessWidget {
  final AppState st;
  const _AccountContent({required this.st});

  @override
  Widget build(BuildContext context) {
    final user = CloudSync.currentUser;
    if (user != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CustomerAvatar(
                user.displayName ?? st.db.profile.shortName,
                size: 44,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.displayName ?? st.db.profile.shortName,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      user.email ?? '',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.ink2,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Muted(tr(st.lang, 'account_syncing')),
          const SizedBox(height: 10),
          FrostButton(
            tr(st.lang, 'account_signout'),
            block: true,
            onPressed: () async {
              await CloudSync.signOut();
              if (context.mounted) showToast(tr(st.lang, 'account_signed_out'));
            },
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Muted(tr(st.lang, 'account_offline')),
        const SizedBox(height: 10),
        FrostButton(
          tr(st.lang, 'login_gmail'),
          kind: BtnKind.primary,
          block: true,
          onPressed: () async {
            final u = await CloudSync.signInWithGoogle();
            if (u != null) {
              final msg = await st.syncOnSignIn();
              if (context.mounted) {
                showToast(msg ?? tr(st.lang, 'account_signed_in'));
              }
            } else if (context.mounted) {
              showToast(tr(st.lang, 'auth_signin_failed'));
            }
          },
        ),
        if (kIsWeb) ...[
          const SizedBox(height: 8),
          Muted(tr(st.lang, 'account_gmail_web_note'), size: 12),
        ],
      ],
    );
  }
}

/// Clear All Data: pehle CSV backup ka mauqa, phir double confirm,
/// phir sab kuch saaf (products + cloud bhi).
Future<void> _showClearAllSheet(BuildContext context, AppState st) async {
  await showAppModal<void>(
    context,
    Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Clear All Data', style: oswaldStyle(size: 18)),
        const SizedBox(height: 6),
        Text(tr(st.lang, 'set_clear_sub'), style: TextStyle(fontSize: 14)),
        const SizedBox(height: 14),
        FrostButton(
          tr(st.lang, 'set_backup_first'),
          kind: BtnKind.primary,
          block: true,
          onPressed: () async {
            final csv = buildFullCsv(st.db);
            await shareFile(
              utf8.encode(csv),
              'Pak-Feroza-Data-Backup.csv',
              'text/csv',
            );
          },
        ),
        const SizedBox(height: 8),
        FrostButton(
          tr(st.lang, 'set_clear_no_backup'),
          kind: BtnKind.danger,
          block: true,
          onPressed: () async {
            final ok = await confirmDeleteWithCode(
              context,
              st,
              title: tr(st.lang, 'set_clear_confirm_title'),
              body: tr(st.lang, 'set_clear_confirm_body'),
            );
            if (ok) {
              await st.clearAllData();
              if (context.mounted) {
                Navigator.of(context).pop();
                showToast(tr(st.lang, 'set_cleared'));
              }
            }
          },
        ),
        const SizedBox(height: 8),
        FrostButton(
          tr(st.lang, 'common_cancel'),
          block: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    ),
  );
}

/// Company profile edit karo — naam, phone, email, website, cities,
/// tagline, barcode prefix. Documents par yehi chhapta hai.
Future<void> showCompanyProfileModal(BuildContext context, AppState st) async {
  final p = st.db.profile;
  final nameCtrl = TextEditingController(text: p.name);
  final phone1Ctrl = TextEditingController(text: p.phone1);
  final phone2Ctrl = TextEditingController(text: p.phone2);
  final emailCtrl = TextEditingController(text: p.email);
  final webCtrl = TextEditingController(text: p.website);
  final citiesCtrl = TextEditingController(text: p.cities);
  final taglineCtrl = TextEditingController(text: p.footerTagline);
  final prefixCtrl = TextEditingController(text: p.barcodePrefix);
  await showAppModal<void>(
    context,
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Company profile', style: oswaldStyle(size: 18)),
        const SizedBox(height: 12),
        FieldLabel(tr(st.lang, 'set_company_name')),
        TextField(controller: nameCtrl, decoration: fieldDecoration()),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FieldLabel('Phone 1'),
                  TextField(
                    controller: phone1Ctrl,
                    keyboardType: TextInputType.phone,
                    decoration: fieldDecoration(),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FieldLabel('Phone 2'),
                  TextField(
                    controller: phone2Ctrl,
                    keyboardType: TextInputType.phone,
                    decoration: fieldDecoration(),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        const FieldLabel('Email'),
        TextField(
          controller: emailCtrl,
          keyboardType: TextInputType.emailAddress,
          decoration: fieldDecoration(),
        ),
        const SizedBox(height: 10),
        const FieldLabel('Website'),
        TextField(controller: webCtrl, decoration: fieldDecoration()),
        const SizedBox(height: 10),
        const FieldLabel('Sheher (cities)'),
        TextField(controller: citiesCtrl, decoration: fieldDecoration()),
        const SizedBox(height: 10),
        const FieldLabel('Footer tagline'),
        TextField(controller: taglineCtrl, decoration: fieldDecoration()),
        const SizedBox(height: 10),
        const FieldLabel('Barcode prefix'),
        TextField(controller: prefixCtrl, decoration: fieldDecoration()),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: FrostButton(
                tr(st.lang, 'common_save'),
                kind: BtnKind.primary,
                onPressed: () async {
                  final name = nameCtrl.text.trim();
                  if (name.isEmpty) {
                    showToast(tr(st.lang, 'common_name_required'));
                    return;
                  }
                  final words = name.split(' ');
                  final np = CompanyProfile(
                    name: name,
                    shortName: words.length >= 2
                        ? '${words[0]} ${words[1]}'
                        : words[0],
                    tagline: p.tagline,
                    phone1: phone1Ctrl.text.trim(),
                    phone2: phone2Ctrl.text.trim(),
                    email: emailCtrl.text.trim(),
                    website: webCtrl.text.trim(),
                    cities: citiesCtrl.text.trim(),
                    footerTagline: taglineCtrl.text.trim(),
                    barcodePrefix: prefixCtrl.text.trim().isEmpty
                        ? 'PF'
                        : prefixCtrl.text.trim().toUpperCase(),
                  );
                  await st.updateProfile(np);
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

class _EarnRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  final bool bold;
  const _EarnRow(this.label, this.value, {this.color, this.bold = false});

  @override
  Widget build(BuildContext context) {
    final row = Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              color: AppColors.ink2,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: color ?? AppColors.heading,
          ),
        ),
      ],
    );
    if (bold) {
      return Container(
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: AppColors.wash,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.line),
        ),
        child: row,
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: row,
    );
  }
}

// ---------------- PRODUCTS ----------------

/// Scrollable proper table: header hamesha oopar chipka rehta hai,
/// mobile par table horizontal scroll hoti hai (columns squeeze
/// nahi hote). Products list aur Stock History dono yahi use karte
/// hain. Plain build #10 look: navy header, safed rows, saaf borders.
class _TableCol {
  final String header;
  final double width;
  final int flex;
  final TextAlign align;
  const _TableCol(
    this.header,
    this.width, {
    this.flex = 0,
    this.align = TextAlign.left,
  });
}

class _ScrollTable extends StatefulWidget {
  final List<_TableCol> cols;
  final int rowCount;
  final double rowHeight;
  final Widget Function(BuildContext context, int row, int col) cellBuilder;
  final ValueChanged<int>? onRowTap;
  const _ScrollTable({
    required this.cols,
    required this.rowCount,
    required this.cellBuilder,
    this.rowHeight = 48,
    this.onRowTap,
  });

  @override
  State<_ScrollTable> createState() => _ScrollTableState();
}

class _ScrollTableState extends State<_ScrollTable> {
  final _headCtrl = ScrollController();
  final _bodyCtrl = ScrollController();
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _headCtrl.addListener(() => _syncTo(_bodyCtrl, _headCtrl));
    _bodyCtrl.addListener(() => _syncTo(_headCtrl, _bodyCtrl));
  }

  void _syncTo(ScrollController dst, ScrollController src) {
    if (_syncing || !dst.hasClients || !src.hasClients) return;
    _syncing = true;
    dst.jumpTo(src.offset.clamp(0.0, dst.position.maxScrollExtent));
    _syncing = false;
  }

  @override
  void dispose() {
    _headCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  Alignment _alignOf(TextAlign a) => a == TextAlign.right
      ? Alignment.centerRight
      : a == TextAlign.center
      ? Alignment.center
      : Alignment.centerLeft;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Container ke 1px border ke liye 2px kam rakho, warna
        // Column 2px overflow karta hai.
        final availW = constraints.maxWidth - 2;
        final availH =
            (constraints.hasBoundedHeight ? constraints.maxHeight : 380.0) - 2;
        final base = widget.cols.fold(0.0, (a, c) => a + c.width);
        final flexTotal = widget.cols.fold(0, (a, c) => a + c.flex);
        final totalW = availW > base ? availW : base;
        final extra = totalW - base;
        final widths = [
          for (final c in widget.cols)
            c.width + (flexTotal > 0 ? extra * c.flex / flexTotal : 0),
        ];
        // Chhoti height par header bhi chhota ho jata hai taake
        // table kabhi overflow na kare (body list scroll hoti hai).
        var headerH = 42.0;
        if (availH < 120) headerH = (availH * 0.4).clamp(16.0, 42.0);
        var bodyH = availH - headerH;
        if (bodyH < 0) bodyH = 0;
        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.line),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                controller: _headCtrl,
                child: Container(
                  width: totalW,
                  height: headerH,
                  color: AppColors.navy,
                  child: Row(
                    children: [
                      for (var c = 0; c < widget.cols.length; c++)
                        Container(
                          width: widths[c],
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          alignment: _alignOf(widget.cols[c].align),
                          decoration: c < widget.cols.length - 1
                              ? const BoxDecoration(
                                  border: Border(
                                    right: BorderSide(color: Colors.white24),
                                  ),
                                )
                              : null,
                          child: Text(
                            widget.cols[c].header,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              SizedBox(
                height: bodyH,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  controller: _bodyCtrl,
                  child: SizedBox(
                    width: totalW,
                    height: bodyH,
                    child: ListView.builder(
                      itemCount: widget.rowCount,
                      itemExtent: widget.rowHeight,
                      itemBuilder: (ctx, r) => InkWell(
                        onTap: widget.onRowTap == null
                            ? null
                            : () => widget.onRowTap!(r),
                        child: Container(
                          decoration: BoxDecoration(
                            color: r.isEven
                                ? Colors.white
                                : const Color(0xFFF4F7FB),
                            border: const Border(
                              bottom: BorderSide(color: AppColors.line),
                            ),
                          ),
                          child: Row(
                            children: [
                              for (var c = 0; c < widget.cols.length; c++)
                                Container(
                                  width: widths[c],
                                  height: widget.rowHeight,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  alignment: _alignOf(widget.cols[c].align),
                                  decoration: c < widget.cols.length - 1
                                      ? const BoxDecoration(
                                          border: Border(
                                            right: BorderSide(
                                              color: AppColors.line,
                                            ),
                                          ),
                                        )
                                      : null,
                                  child: widget.cellBuilder(ctx, r, c),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Products: Chrome-tab style tabs — pehli tab "All Products" (proper
/// table), uske baad har product ki apni tab. Product tab khulne par
/// us product ki detail aati hai apni tabs ke saath (Stock History |
/// Add Stock | Edit Product). Table mobile par bhi table hi rehti hai
/// (horizontal scroll, header hamesha nazar).
class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});
  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  final _searchCtrl = TextEditingController();
  String? _openGroupKey;
  String? _openPrimaryId;
  int _detailTab = 0;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _showAddProductModal({Product? groupOf}) async {
    final st = context.read<AppState>();
    await showProductModal(context, st, null, groupOf: groupOf);
  }

  String _rowName(ProductRow r) =>
      r.hasMultipleVariants ? r.flavour : r.primary.name;

  void _openProduct(ProductRow row, int subTab) {
    setState(() {
      _openGroupKey = row.groupKey;
      _openPrimaryId = row.primary.id;
      _detailTab = subTab;
    });
  }

  ProductRow? _selectedRow(List<ProductRow> allRows) {
    if (_openGroupKey == null) return null;
    for (final r in allRows) {
      if (r.groupKey == _openGroupKey) return r;
    }
    for (final r in allRows) {
      if (r.variants.any((v) => v.id == _openPrimaryId)) return r;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final q = _searchCtrl.text.trim().toLowerCase();
    final allRows = groupProductRows(st.db.products);
    final list = q.isEmpty
        ? st.db.products
        : st.db.products
              .where(
                (p) =>
                    p.name.toLowerCase().contains(q) || p.barcode.contains(q),
              )
              .toList();
    final rows = groupProductRows(list);
    final selectedRow = _selectedRow(allRows);
    final tabIndex = selectedRow == null ? 0 : allRows.indexOf(selectedRow) + 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 100),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ScreenHeader(
            title: tr(st.lang, 'nav_products'),
            subtitle:
                '${tr(st.lang, 'home_stock_value')}: ${rs(st.stockValue())}',
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final search = SearchField(
                controller: _searchCtrl,
                hint: tr(st.lang, 'prod_search'),
                onChanged: (v) => setState(() {
                  if (v.trim().isNotEmpty) _openGroupKey = null;
                }),
              );
              // Chhota plain scan button (build #10 simple look).
              final scanBtn = Tooltip(
                message: tr(st.lang, 'nav_scan'),
                child: InkWell(
                  onTap: () => showScanPopup(context, st),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.line),
                    ),
                    child: const Icon(
                      Icons.qr_code_scanner,
                      size: 22,
                      color: AppColors.navy2,
                    ),
                  ),
                ),
              );
              final addBtn = FrostButton(
                tr(st.lang, 'prod_add'),
                icon: Icons.add,
                kind: BtnKind.primary,
                onPressed: () => _showAddProductModal(),
              );
              if (constraints.maxWidth >= 640) {
                return Row(
                  children: [
                    Expanded(child: search),
                    const SizedBox(width: 8),
                    scanBtn,
                    const SizedBox(width: 8),
                    addBtn,
                  ],
                );
              }
              return Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: search),
                      const SizedBox(width: 8),
                      scanBtn,
                    ],
                  ),
                  const SizedBox(height: 8),
                  FrostButton(
                    tr(st.lang, 'prod_add'),
                    icon: Icons.add,
                    kind: BtnKind.primary,
                    block: true,
                    onPressed: () => _showAddProductModal(),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          ChromeTabs(
            labels: ['All Products', for (final r in allRows) _rowName(r)],
            selected: tabIndex,
            onSelect: (i) {
              if (i == 0) {
                setState(() => _openGroupKey = null);
              } else {
                _openProduct(allRows[i - 1], 0);
              }
            },
            onAdd: () => _showAddProductModal(),
            addTooltip: tr(st.lang, 'prod_add'),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: selectedRow == null
                ? _allProducts(st, rows, list, q)
                : _ProductDetailView(
                    row: selectedRow,
                    subTab: _detailTab,
                    onSubTab: (i) => setState(() => _detailTab = i),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _allProducts(
    AppState st,
    List<ProductRow> rows,
    List<Product> list,
    String q,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: rows.isEmpty
              ? Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: Center(
                    child: EmptyState(
                      icon: Icons.inventory_2_outlined,
                      title: tr(st.lang, 'prod_none'),
                      actionLabel: q.isEmpty ? tr(st.lang, 'prod_add') : null,
                      onAction: q.isEmpty ? () => _showAddProductModal() : null,
                    ),
                  ),
                )
              : _ProductsTable(
                  rows: rows,
                  onOpen: _openProduct,
                  onAddPackaging: (p) => _showAddProductModal(groupOf: p),
                ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Flexible(
              child: Text(
                'Showing ${rows.length} products',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, color: AppColors.muted),
              ),
            ),
            const SizedBox(width: 10),
            FrostButton(
              tr(st.lang, 'prod_export_excel'),
              small: true,
              icon: Icons.table_view_outlined,
              onPressed: () => _exportProductsExcel(st, list),
            ),
            const Spacer(),
            Text(
              '${list.length} items',
              style: const TextStyle(fontSize: 13, color: AppColors.muted),
            ),
          ],
        ),
      ],
    );
  }

  /// All Products table Excel (F3): jo table dikh raha hai wahi
  /// export hota hai (search filter ke saath).
  Future<void> _exportProductsExcel(AppState st, List<Product> list) async {
    var value = 0.0;
    for (final p in list) {
      value += p.totalPieces * p.price;
    }
    final bytes = buildTableXlsx(
      sheetName: 'Products',
      titleLines: [
        '${st.db.profile.shortName} — Products',
        'Date: ${fmtDate(todayStr())}',
      ],
      headers: const ['SR', 'Product', 'Packaging', 'Stock', 'Rate (Rs)'],
      rows: [
        for (var i = 0; i < list.length; i++)
          [
            i + 1,
            list[i].name,
            list[i].packagingLabel,
            list[i].stockLabel,
            list[i].price,
          ],
      ],
      summaryRows: [
        ['Items', list.length],
        ['Stock Value (Rs)', value],
      ],
      colWidths: const [7, 30, 24, 18, 14],
    );
    await shareFile(
      bytes,
      'Pak-Feroza-Products.xlsx',
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );
  }
}

/// All Products table: SR | Product | Packaging | Stock | Rate |
/// options (three-dot). Packaging selector har row par kaam karta
/// hai. Koi photo, koi card icon nahi — sirf table.
class _ProductsTable extends StatelessWidget {
  final List<ProductRow> rows;
  final void Function(ProductRow row, int subTab) onOpen;
  final ValueChanged<Product> onAddPackaging;
  const _ProductsTable({
    required this.rows,
    required this.onOpen,
    required this.onAddPackaging,
  });

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    return _ScrollTable(
      cols: [
        const _TableCol('SR', 46, align: TextAlign.center),
        const _TableCol('Product', 190, flex: 2),
        const _TableCol('Packaging', 200, flex: 1),
        _TableCol(tr(st.lang, 'prod_stock'), 130, align: TextAlign.right),
        _TableCol(tr(st.lang, 'tbl_rate'), 120, align: TextAlign.right),
        const _TableCol('', 52, align: TextAlign.center),
      ],
      rowCount: rows.length,
      rowHeight: 58,
      onRowTap: (i) => onOpen(rows[i], 0),
      cellBuilder: (ctx, r, c) {
        final row = rows[r];
        final product = st.selectedVariant(row);
        switch (c) {
          case 0:
            return Text(
              '${r + 1}',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppColors.ink2,
              ),
            );
          case 1:
            return Text(
              row.hasMultipleVariants ? row.flavour : product.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: AppColors.heading,
              ),
            );
          case 2:
            return row.hasMultipleVariants
                ? _PackagingSeg(
                    row: row,
                    selected: product,
                    onSelect: (v) => st.setSelectedVariant(row, v.id),
                    compact: true,
                  )
                : Text(
                    product.packagingLabel,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, color: AppColors.ink),
                  );
          case 3:
            final low = _isLowStock(product);
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  product.totalPieces > 0
                      ? product.stockLabel
                      : tr(st.lang, 'prod_out_of_stock'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.heading,
                  ),
                ),
                if (low && product.totalPieces > 0)
                  Text(
                    tr(st.lang, 'prod_low_stock'),
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.chipOrangeText,
                    ),
                  ),
              ],
            );
          case 4:
            return Text(
              _priceLabel(product),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.heading,
              ),
            );
          default:
            return PopupMenuButton<String>(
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
              padding: EdgeInsets.zero,
              onSelected: (v) async {
                if (v == 'history') {
                  onOpen(row, 0);
                } else if (v == 'stock') {
                  onOpen(row, 1);
                } else if (v == 'edit') {
                  onOpen(row, 2);
                } else if (v == 'barcode') {
                  _showBarcodeModal(ctx, product);
                } else if (v == 'add_packaging') {
                  onAddPackaging(product);
                } else if (v == 'delete') {
                  final ok = await confirmDeleteWithCode(
                    ctx,
                    st,
                    title: tr(st.lang, 'prod_delete_title'),
                    body: trf(st.lang, 'prod_delete_body', {'n': product.name}),
                  );
                  if (ok) st.deleteProduct(product);
                }
              },
              itemBuilder: (menuCtx) => [
                PopupMenuItem(
                  value: 'history',
                  child: Text(tr(st.lang, 'prod_stock_history')),
                ),
                PopupMenuItem(
                  value: 'stock',
                  child: Text(tr(st.lang, 'prod_add_stock')),
                ),
                PopupMenuItem(
                  value: 'edit',
                  child: Text(tr(st.lang, 'prod_edit')),
                ),
                const PopupMenuItem(value: 'barcode', child: Text('Barcode')),
                PopupMenuItem(
                  value: 'add_packaging',
                  child: Text(tr(st.lang, 'prod_add_packaging')),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(tr(st.lang, 'common_delete')),
                ),
              ],
            );
        }
      },
    );
  }
}

/// Product tab ki detail: oopar plain info boxes (Stock, Rate,
/// Packaging, Barcode), packaging selector, phir apni tabs —
/// Stock History | Add Stock | Edit Product.
class _ProductDetailView extends StatelessWidget {
  final ProductRow row;
  final int subTab;
  final ValueChanged<int> onSubTab;
  const _ProductDetailView({
    required this.row,
    required this.subTab,
    required this.onSubTab,
  });

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final product = st.selectedVariant(row);
    final low = _isLowStock(product);
    final boxes = <Widget>[
      _InfoBox(
        label: tr(st.lang, 'prod_stock'),
        value: product.totalPieces > 0
            ? product.stockLabel
            : tr(st.lang, 'prod_out_of_stock'),
        sub: low && product.totalPieces > 0
            ? tr(st.lang, 'prod_low_stock')
            : null,
      ),
      _InfoBox(label: tr(st.lang, 'tbl_rate'), value: _priceLabel(product)),
      _InfoBox(label: 'Packaging', value: product.packagingLabel),
      _InfoBox(label: 'Barcode', value: product.barcode),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          row.hasMultipleVariants ? row.flavour : product.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.heading,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          '${product.packagingLabel} · ${tr(st.lang, 'prod_stock')}: ${product.stockLabel}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 13, color: AppColors.muted),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final boxW = w >= 640 ? (w - 24) / 4 : (w - 8) / 2;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final b in boxes) SizedBox(width: boxW, child: b),
              ],
            );
          },
        ),
        if (row.hasMultipleVariants) ...[
          const SizedBox(height: 10),
          _PackagingSeg(
            row: row,
            selected: product,
            onSelect: (v) => st.setSelectedVariant(row, v.id),
          ),
        ],
        const SizedBox(height: 12),
        ChromeTabs(
          labels: [
            tr(st.lang, 'prod_stock_history'),
            tr(st.lang, 'prod_add_stock'),
            tr(st.lang, 'prod_edit'),
          ],
          selected: subTab,
          onSelect: onSubTab,
        ),
        const SizedBox(height: 12),
        Expanded(
          child: subTab == 0
              ? _StockHistoryTab(product: product)
              : SingleChildScrollView(
                  child: subTab == 1
                      ? _AddStockTab(product: product)
                      : _EditProductTab(product: product, row: row),
                ),
        ),
      ],
    );
  }
}

/// Plain info box: safed, saaf border, oopar chhota label, neeche
/// bara number. Kam stock par orange note (red kabhi nahi).
class _InfoBox extends StatelessWidget {
  final String label;
  final String value;
  final String? sub;
  const _InfoBox({required this.label, required this.value, this.sub});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.heading,
            ),
          ),
          if (sub != null)
            Text(
              sub!,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: AppColors.chipOrangeText,
              ),
            ),
        ],
      ),
    );
  }
}

/// Stock history: Date | Detail | Aaya (In) | Gaya (Out) | Balance.
/// Proper table laptop + mobile dono par (mobile par horizontal
/// scroll, header hamesha nazar). Balance har entry ke baad ka chalta
/// hisaab hai; bahar jaane wali entry par raqam bhi dikhti hai,
/// stock-in par qeemat nahi. PDF/Excel export waisa hi hai.
class _StockHistoryTab extends StatelessWidget {
  final Product product;
  const _StockHistoryTab({required this.product});

  String _detailFor(AppState st, StockMove m) {
    var detail = m.note.trim();
    // Sale wali entry: bill number + customer ka naam.
    final num = detail
        .replaceFirst('Sale ', '')
        .replaceFirst('Return ', '')
        .replaceFirst('Edit ', '');
    final sale = st.db.sales.where((s) => s.number == num).firstOrNull;
    if (sale != null) {
      detail = sale.customerName.isNotEmpty
          ? '${sale.number} — ${sale.customerName}'
          : sale.number;
    } else if (detail.isEmpty) {
      detail = m.type == 'in'
          ? tr(st.lang, 'tbl_stock_in')
          : tr(st.lang, 'tbl_stock_out');
    }
    if (m.type == 'out' && m.amount > 0) {
      detail = '$detail · ${rs(m.amount)}';
    }
    return detail;
  }

  String _qtyText(StockMove m) {
    // Purana label ("Carton — 2 × 5 kg") bhi qabool — label ab
    // saada text mein hai, purani entries waisi hi samjhi jayen.
    if (m.formQty > 0 &&
        (m.formLabel == product.bigUnitLabel ||
            m.formLabel.startsWith('Carton —')) &&
        product.bigUnitName != null) {
      return '${m.formQty} ${product.bigUnitName!.toLowerCase()}';
    }
    if (m.formQty > 0 && m.formLabel == product.pieceWord) {
      return '${m.formQty} ${product.pieceWord}';
    }
    return product.stockTextFor(m.qtyPieces);
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final moves = st.stockHistoryFor(product.id); // nayi entry pehle
    // Balance: maujooda stock se peeche chalo — har entry ke baad ka
    // balance nikal aata hai.
    final balances = <int>[];
    var bal = product.totalPieces;
    for (final m in moves) {
      balances.add(bal);
      bal -= m.type == 'in' ? m.qtyPieces : -m.qtyPieces;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: CardTitle(
                tr(st.lang, 'prod_stock_history'),
                icon: Icons.history,
              ),
            ),
            Text(
              '${tr(st.lang, 'prod_stock_now')}: ${product.stockLabel}',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.navy2,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: moves.isEmpty
              ? Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: Center(
                    child: EmptyState(
                      icon: Icons.history,
                      title: tr(st.lang, 'prod_history_none'),
                      message: tr(st.lang, 'stock_tap_correct'),
                    ),
                  ),
                )
              : _ScrollTable(
                  cols: [
                    _TableCol(tr(st.lang, 'tbl_date'), 110),
                    _TableCol(tr(st.lang, 'tbl_desc'), 260, flex: 2),
                    _TableCol(
                      '${tr(st.lang, 'tbl_stock_in')} (In)',
                      110,
                      align: TextAlign.right,
                    ),
                    _TableCol(
                      '${tr(st.lang, 'tbl_stock_out')} (Out)',
                      110,
                      align: TextAlign.right,
                    ),
                    _TableCol(
                      tr(st.lang, 'tbl_balance'),
                      120,
                      align: TextAlign.right,
                    ),
                  ],
                  rowCount: moves.length,
                  rowHeight: 46,
                  onRowTap: (i) =>
                      _tapStockMove(context, st, product, moves[i]),
                  cellBuilder: (ctx, r, c) {
                    final m = moves[r];
                    switch (c) {
                      case 0:
                        return Text(
                          fmtDate(m.date),
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.ink,
                          ),
                        );
                      case 1:
                        return Text(
                          _detailFor(st, m),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.ink,
                          ),
                        );
                      case 2:
                        return Text(
                          m.type == 'in' ? _qtyText(m) : '—',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink,
                          ),
                        );
                      case 3:
                        return Text(
                          m.type == 'out' ? _qtyText(m) : '—',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink,
                          ),
                        );
                      default:
                        return Text(
                          product.stockTextFor(balances[r]),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.heading,
                          ),
                        );
                    }
                  },
                ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FrostButton(
                tr(st.lang, 'prod_export_pdf'),
                small: true,
                icon: Icons.picture_as_pdf,
                onPressed: () async {
                  final bytes = await buildStockHistoryPdf(
                    product,
                    moves,
                    profile: st.db.profile,
                  );
                  await sharePdf(bytes, 'Pak-Feroza-Stock-${product.name}.pdf');
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FrostButton(
                tr(st.lang, 'prod_export_excel'),
                small: true,
                icon: Icons.table_view_outlined,
                onPressed: () async {
                  final bytes = buildStockHistoryXlsx(
                    product,
                    moves,
                    st.db.profile,
                  );
                  await shareFile(
                    bytes,
                    'Pak-Feroza-Stock-${product.name}.xlsx',
                    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
                  );
                },
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Add Stock: pehle form chuno (Carton/Bucket ya Piece/Kg), phir
/// quantity — quantity usi form mein rehti hai, overall conversion
/// nahi hoti. Add = adjustStock, Set = setStockForm.
class _AddStockTab extends StatefulWidget {
  final Product product;
  const _AddStockTab({required this.product});
  @override
  State<_AddStockTab> createState() => _AddStockTabState();
}

class _AddStockTabState extends State<_AddStockTab> {
  String _form = 'base'; // 'big' | 'base'
  int _mode = 0; // 0 = Add, 1 = Set
  int _qty = 0;
  final _qtyCtrl = TextEditingController(text: '0');
  final _noteCtrl = TextEditingController();
  bool _formInit = false;

  @override
  void didUpdateWidget(_AddStockTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Packaging badli to form/quantity nayi variant ke hisaab se reset.
    if (oldWidget.product.id != widget.product.id) {
      _formInit = false;
      _mode = 0;
      _qty = 0;
      _qtyCtrl.text = '0';
      _noteCtrl.clear();
    }
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _setQty(int v) {
    _qty = v < 0 ? 0 : v;
    _qtyCtrl.text = '$_qty';
    setState(() {});
  }

  void _syncForMode() {
    final p = widget.product;
    if (_mode == 1) {
      _setQty(_form == 'big' ? p.cartons : p.pieces);
    } else {
      _setQty(0);
    }
  }

  /// Naya stock lafzon mein — dono form alag alag, koi conversion nahi.
  String _newStockText() {
    final p = widget.product;
    var big = p.cartons;
    var base = p.pieces;
    if (_mode == 0) {
      if (_form == 'big') {
        big += _qty;
      } else {
        base += _qty;
      }
    } else {
      if (_form == 'big') {
        big = _qty;
      } else {
        base = _qty;
      }
    }
    final parts = <String>[];
    if (p.hasBigUnit && big > 0)
      parts.add('$big ${p.bigUnitName!.toLowerCase()}');
    if (base > 0 || parts.isEmpty) parts.add(p.smallQtyText(base));
    return parts.join(' + ');
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final p = widget.product;
    if (!_formInit) {
      _form = p.hasBigUnit ? 'big' : 'base';
      _formInit = true;
    }
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.line),
                ),
                child: const Icon(
                  Icons.inventory_2,
                  size: 21,
                  color: AppColors.navy2,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  trf(st.lang, 'prod_current_stock', {'s': p.stockLabel}),
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.heading,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          FieldLabel(tr(st.lang, 'stock_form')),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (p.hasBigUnit)
                _PlainChip(
                  label: '${tr(st.lang, 'stock_form_big')} (${p.bigUnitLabel})',
                  selected: _form == 'big',
                  onTap: () {
                    _form = 'big';
                    _syncForMode();
                  },
                ),
              _PlainChip(
                label:
                    '${tr(st.lang, 'stock_form_base')} (${p.smallUnitLabel})',
                selected: _form == 'base',
                onTap: () {
                  _form = 'base';
                  _syncForMode();
                },
              ),
            ],
          ),
          const SizedBox(height: 14),
          SegControl<int>(
            options: [
              (0, tr(st.lang, 'common_add')),
              (1, tr(st.lang, 'stock_set')),
            ],
            value: _mode,
            onChanged: (v) {
              _mode = v;
              _syncForMode();
            },
          ),
          const SizedBox(height: 14),
          FieldLabel(tr(st.lang, 'stock_qty')),
          // Plain qty stepper: − [ number ] +
          Container(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white.withValues(alpha: 0.82)),
            ),
            child: Row(
              children: [
                GlassIconButton(
                  Icons.remove,
                  onTap: _qty > 0 ? () => _setQty(_qty - 1) : null,
                ),
                Expanded(
                  child: TextField(
                    controller: _qtyCtrl,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.heading,
                    ),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      isDense: true,
                    ),
                    onChanged: (v) {
                      _qty = int.tryParse(v) ?? 0;
                      if (_qty < 0) _qty = 0;
                      setState(() {});
                    },
                  ),
                ),
                GlassIconButton(Icons.add, onTap: () => _setQty(_qty + 1)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.line),
            ),
            child: Row(
              children: [
                const Icon(Icons.inventory_2, size: 18, color: AppColors.navy2),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    trf(st.lang, 'prod_new_stock', {'s': _newStockText()}),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.heading,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FieldLabel(tr(st.lang, 'tbl_note')),
          TextField(
            controller: _noteCtrl,
            decoration: fieldDecoration(hint: 'Supplier / detail (optional)'),
          ),
          const SizedBox(height: 16),
          FrostButton(
            _mode == 0
                ? tr(st.lang, 'prod_stock_save')
                : tr(st.lang, 'prod_stock_set'),
            kind: BtnKind.primary,
            block: true,
            onPressed: () async {
              final note = _noteCtrl.text.trim();
              if (_mode == 0) {
                if (_qty <= 0) {
                  showToast(tr(st.lang, 'prod_qty_positive'));
                  return;
                }
                if (_form == 'big') {
                  await st.adjustStock(p, _qty, 0, note);
                } else {
                  await st.adjustStock(p, 0, _qty, note);
                }
              } else {
                final current = _form == 'big' ? p.cartons : p.pieces;
                if (_qty == current) {
                  showToast(tr(st.lang, 'prod_no_change'));
                  return;
                }
                await st.setStockForm(
                  p,
                  _form,
                  _qty,
                  note.isEmpty ? tr(st.lang, 'prod_manual_fix') : note,
                );
              }
              if (mounted) _syncForMode();
            },
          ),
        ],
      ),
    );
  }
}

/// Edit Product tab: maujooda tafseel + Edit form, Barcode,
/// nayi packaging, Delete (security code ke saath).
class _EditProductTab extends StatelessWidget {
  final Product product;
  final ProductRow row;
  const _EditProductTab({required this.product, required this.row});

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    Widget line(String label, String value) => Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFEDF2F9))),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.muted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.heading,
            ),
          ),
        ],
      ),
    );
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  product.name,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.heading,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppColors.line),
                ),
                child: Text(
                  product.packagingLabel,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.navy2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          line(tr(st.lang, 'common_name'), product.name),
          line('Packaging', product.packagingLabel),
          line(tr(st.lang, 'prod_sale_price'), rs(product.price)),
          line(tr(st.lang, 'prod_cost_price'), rs(product.cost)),
          if (product.wsPrice > 0) line('Wholesale', rs(product.wsPrice)),
          line('Barcode', product.barcode),
          line(tr(st.lang, 'prod_stock'), product.stockLabel),
          const SizedBox(height: 14),
          FrostButton(
            tr(st.lang, 'prod_edit'),
            icon: Icons.edit,
            kind: BtnKind.primary,
            block: true,
            onPressed: () => showProductModal(context, st, product),
          ),
          const SizedBox(height: 8),
          FrostButton(
            'Barcode',
            icon: Icons.qr_code_2,
            block: true,
            onPressed: () => _showBarcodeModal(context, product),
          ),
          const SizedBox(height: 8),
          FrostButton(
            tr(st.lang, 'prod_add_packaging'),
            icon: Icons.add,
            block: true,
            onPressed: () =>
                showProductModal(context, st, null, groupOf: product),
          ),
          const SizedBox(height: 8),
          FrostButton(
            tr(st.lang, 'common_delete'),
            icon: Icons.delete_outline,
            kind: BtnKind.danger,
            block: true,
            onPressed: () async {
              final ok = await confirmDeleteWithCode(
                context,
                st,
                title: tr(st.lang, 'prod_delete_title'),
                body: trf(st.lang, 'prod_delete_body', {'n': product.name}),
              );
              if (ok) st.deleteProduct(product);
            },
          ),
        ],
      ),
    );
  }
}

/// Stock history row tap: manual entry ho to edit/delete; sale
/// wali entry ho to us bill ki detail khulti hai (wahan se edit).
Future<void> _tapStockMove(
  BuildContext context,
  AppState st,
  Product product,
  StockMove m,
) async {
  if (!st.stockMoveEditable(m)) {
    final num = m.note
        .replaceFirst('Sale ', '')
        .replaceFirst('Return ', '')
        .replaceFirst('Edit ', '');
    final sale = st.db.sales.where((s) => s.number == num).firstOrNull;
    if (sale != null) {
      showSaleDetailModal(context, st, sale);
    } else {
      showToast(tr(st.lang, 'store_entry_sale_locked'));
    }
    return;
  }
  final qtyCtrl = TextEditingController(text: '${m.qtyPieces}');
  final noteCtrl = TextEditingController(text: m.note);
  var date = m.date;
  await showAppModal<void>(
    context,
    StatefulBuilder(
      builder: (ctx, setM) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${tr(st.lang, 'stock_edit_entry')} — ${product.name}',
            style: oswaldStyle(size: 18),
          ),
          const SizedBox(height: 12),
          FieldLabel(tr(st.lang, 'common_date')),
          InkWell(
            onTap: () async {
              final picked = await showDatePicker(
                context: ctx,
                initialDate: DateTime.tryParse(date) ?? DateTime.now(),
                firstDate: DateTime(2020),
                lastDate: DateTime(2100),
              );
              if (picked != null)
                setM(() => date = picked.toIso8601String().substring(0, 10));
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border.all(color: AppColors.line),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(fmtDate(date)),
            ),
          ),
          const SizedBox(height: 10),
          FieldLabel(tr(st.lang, 'tbl_qty')),
          TextField(
            controller: qtyCtrl,
            keyboardType: TextInputType.number,
            decoration: fieldDecoration(),
          ),
          const SizedBox(height: 10),
          FieldLabel(tr(st.lang, 'tbl_note')),
          TextField(controller: noteCtrl, decoration: fieldDecoration()),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FrostButton(
                  tr(st.lang, 'common_save'),
                  kind: BtnKind.primary,
                  onPressed: () {
                    final err = st.updateStockMove(
                      m,
                      qtyPieces: int.tryParse(qtyCtrl.text) ?? 0,
                      date: date,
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
                          '${fmtDate(m.date)} · ${product.stockTextFor(m.qtyPieces)}',
                    );
                    if (!ok) return;
                    final err = st.deleteStockMove(m);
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

Future<void> _showBarcodeModal(BuildContext context, Product product) async {
  final boundaryKey = GlobalKey();
  final inStock = product.totalPieces > 0;
  await showAppModal<void>(
    context,
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Barcode', style: oswaldStyle(size: 18)),
        const SizedBox(height: 12),
        // White label — this is what the PNG download captures.
        RepaintBoundary(
          key: boundaryKey,
          child: Container(
            width: double.infinity,
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Column(
              children: [
                Text(
                  product.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                if (product.detail.isNotEmpty) Muted(product.detail, size: 12),
                const SizedBox(height: 2),
                Text(
                  rs(product.price),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 10),
                bw.BarcodeWidget(
                  barcode: bw.Barcode.code128(),
                  data: product.barcode,
                  width: 260,
                  height: 72,
                  drawText: false,
                ),
                const SizedBox(height: 4),
                Text(
                  product.barcode,
                  style: const TextStyle(fontSize: 13, letterSpacing: 3),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Icon(
              inStock ? Icons.check_circle : Icons.warning_amber_rounded,
              size: 20,
              color: inStock ? AppColors.ok : AppColors.bad,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                inStock
                    ? trfc('prod_stock_is', {'s': product.stockLabel})
                    : trc('prod_stock_first'),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: inStock ? AppColors.ok : AppColors.bad,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: FrostButton(
                trc('prod_barcode_png'),
                kind: BtnKind.primary,
                onPressed: () => _downloadBarcodePng(boundaryKey, product),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FrostButton(
                trc('common_pdf'),
                onPressed: () async {
                  final bytes = await buildBarcodeLabelPdf(
                    product,
                    await _loadLogoStatic(context),
                  );
                  await sharePdf(bytes, '${product.barcode}.pdf');
                },
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

Future<void> _downloadBarcodePng(GlobalKey boundaryKey, Product product) async {
  final boundary =
      boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
  if (boundary == null) {
    showToast(trc('prod_barcode_fail'));
    return;
  }
  final image = await boundary.toImage(pixelRatio: 3.0);
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  if (byteData == null) return;
  await shareFile(
    byteData.buffer.asUint8List(),
    '${product.barcode}.png',
    'image/png',
  );
  showToast(trc('prod_barcode_png_done'));
}

/// Product add/edit — poora form: naam, description, packaging
/// (changeable), sale price, cost price, wholesale price (optional),
/// category, unit, carton count, barcode, opening stock.
/// [groupOf] set ho to nayi packaging banti hai: naam flavour se
/// pehle se bhara hota hai aur save par '(packaging)' suffix lagta
/// hai, dono variants ek hi group mein rehte hain.
Future<void> showProductModal(
  BuildContext context,
  AppState st,
  Product? existing, {
  Product? groupOf,
}) async {
  final flavour = groupOf == null
      ? null
      : (groupOf.groupId.trim().isNotEmpty
            ? groupOf.baseName
            : groupOf.flavourName);
  final nameCtrl = TextEditingController(text: existing?.name ?? flavour ?? '');
  final packagingCtrl = TextEditingController(text: existing?.packaging ?? '');
  final priceCtrl = TextEditingController(
    text: existing == null ? '' : '${existing.price.toInt()}',
  );
  final costCtrl = TextEditingController(
    text: existing == null ? '' : '${existing.cost.toInt()}',
  );
  final wsCtrl = TextEditingController(
    text: existing == null
        ? ''
        : (existing.wsPrice > 0 ? '${existing.wsPrice.toInt()}' : ''),
  );
  final catCtrl = TextEditingController(
    text: existing?.category ?? groupOf?.category ?? '',
  );
  final unitCtrl = TextEditingController(
    text: existing?.unit ?? groupOf?.unit ?? 'pc',
  );
  final perCartonCtrl = TextEditingController(
    text: existing == null
        ? '${groupOf?.perCarton ?? 1}'
        : '${existing.perCarton}',
  );
  final detailCtrl = TextEditingController(
    text: existing?.detail ?? groupOf?.detail ?? '',
  );
  final barcodeCtrl = TextEditingController(text: existing?.barcode ?? '');
  final openCartonsCtrl = TextEditingController(text: '0');
  final openPiecesCtrl = TextEditingController(text: '0');
  const packagingHints = [
    '900 gm bottle',
    '5 kg bucket',
    '1300 ml bottle',
    '16 kg bucket',
    'Kg',
  ];

  await showAppModal<void>(
    context,
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          existing == null
              ? (groupOf == null
                    ? tr(st.lang, 'prod_new_title')
                    : 'Nayi packaging — $flavour')
              : tr(st.lang, 'prod_edit_title'),
          style: oswaldStyle(size: 18),
        ),
        const SizedBox(height: 12),
        FieldLabel(tr(st.lang, 'common_name_star')),
        TextField(controller: nameCtrl, decoration: fieldDecoration()),
        const SizedBox(height: 10),
        const FieldLabel('Packaging *'),
        TextField(
          controller: packagingCtrl,
          decoration: fieldDecoration(
            hint: 'jaise: 5 kg bucket, 900 gm bottle…',
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final h in packagingHints)
              InkWell(
                onTap: () => packagingCtrl.text = h,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.wash,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: Text(
                    h,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FieldLabel(tr(st.lang, 'prod_sale_price')),
                  TextField(
                    controller: priceCtrl,
                    keyboardType: TextInputType.number,
                    decoration: fieldDecoration(),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FieldLabel(tr(st.lang, 'prod_cost_price')),
                  TextField(
                    controller: costCtrl,
                    keyboardType: TextInputType.number,
                    decoration: fieldDecoration(),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FieldLabel('Wholesale price (Rs) — optional'),
                  TextField(
                    controller: wsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: fieldDecoration(),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FieldLabel('Category'),
                  TextField(
                    controller: catCtrl,
                    decoration: fieldDecoration(hint: 'Sauce / Filling…'),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FieldLabel('Unit'),
                  TextField(
                    controller: unitCtrl,
                    decoration: fieldDecoration(),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FieldLabel(tr(st.lang, 'prod_per_carton')),
                  TextField(
                    controller: perCartonCtrl,
                    keyboardType: TextInputType.number,
                    decoration: fieldDecoration(),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FieldLabel(tr(st.lang, 'prod_barcode_hint')),
                  TextField(
                    controller: barcodeCtrl,
                    decoration: fieldDecoration(),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FieldLabel('Detail / packing'),
                  TextField(
                    controller: detailCtrl,
                    decoration: fieldDecoration(hint: '1300ml bottle…'),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (existing == null) ...[
          const SizedBox(height: 10),
          FieldLabel(tr(st.lang, 'prod_opening_stock')),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: openCartonsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: fieldDecoration(hint: 'Carton'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: openPiecesCtrl,
                  keyboardType: TextInputType.number,
                  decoration: fieldDecoration(hint: 'Pieces'),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: FrostButton(
                tr(st.lang, 'common_save'),
                kind: BtnKind.primary,
                onPressed: () async {
                  if (nameCtrl.text.trim().isEmpty) {
                    showToast(tr(st.lang, 'common_name_required'));
                    return;
                  }
                  final packaging = packagingCtrl.text.trim();
                  if (groupOf != null && packaging.isEmpty) {
                    showToast(tr(st.lang, 'prod_packaging_needed'));
                    return;
                  }
                  final p =
                      existing ?? Product(id: newId(), name: '', barcode: '');
                  var name = nameCtrl.text.trim();
                  // Nayi packaging: naam flavour + ' (packaging)' — jaise
                  // 'Strawberry Filling (900 gm)' — taake bill mein dono
                  // variants alag dikhein.
                  if (groupOf != null) {
                    final short = packaging.split(' ').take(2).join(' ');
                    final suffix = ' ($short)';
                    if (!name.toLowerCase().endsWith(suffix.toLowerCase())) {
                      name = '$flavour$suffix';
                    }
                  }
                  p.name = name;
                  p.packaging = packaging;
                  p.price = double.tryParse(priceCtrl.text) ?? 0;
                  p.cost = double.tryParse(costCtrl.text) ?? 0;
                  p.wsPrice = double.tryParse(wsCtrl.text) ?? 0;
                  p.category = catCtrl.text.trim();
                  p.unit = unitCtrl.text.trim().isEmpty
                      ? 'pc'
                      : unitCtrl.text.trim();
                  p.perCarton = int.tryParse(perCartonCtrl.text) ?? 1;
                  if (p.perCarton < 1) p.perCarton = 1;
                  p.detail = detailCtrl.text.trim();
                  if (barcodeCtrl.text.trim().isNotEmpty)
                    p.barcode = barcodeCtrl.text.trim();
                  if (existing == null) {
                    final cartons = int.tryParse(openCartonsCtrl.text) ?? 0;
                    final pieces = int.tryParse(openPiecesCtrl.text) ?? 0;
                    final size = p.bigUnitSize > 0 ? p.bigUnitSize : 1;
                    p.totalPieces = cartons * size + pieces;
                    if (groupOf != null) {
                      await st.addPackagingVariant(groupOf, p);
                    } else {
                      await st.addProduct(p);
                    }
                  } else {
                    await st.updateProduct(p);
                  }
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
