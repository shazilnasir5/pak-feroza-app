// Voice round (2026-12-18) point 20: Home reference dashboard — real-data
// mapping tests. Trend = this 7 days vs previous 7 days; no fake numbers.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_traders/models.dart';
import 'package:na_traders/screens_home_products.dart';
import 'package:na_traders/store.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Sale _sale(String id, String date, double total, {String type = 'bill'}) =>
    Sale(
      id: id,
      number: 'BILL-$id',
      type: type,
      date: date,
      customerName: 'Bakery',
      items: const [],
      paid: total,
      total: total,
    );

String _d(DateTime dt) =>
    '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
  });

  test('salesTrendPct: no last-week data -> null (line hidden)', () {
    final st = AppState();
    st.db.sales.add(_sale('1', _d(DateTime.now()), 1000));
    expect(st.salesTrendPct(), isNull);
  });

  test('salesTrendPct: up 50% and quotations excluded', () {
    final st = AppState();
    final now = DateTime.now();
    st.db.sales.add(_sale('1', _d(now), 3000));
    st.db.sales.add(_sale('2', _d(now.subtract(const Duration(days: 8))), 2000));
    st.db.sales.add(_sale('3', _d(now), 9999, type: 'quotation'));
    expect(st.salesTrendPct(), 50);
  });

  test('salesTrendPct: down 25%', () {
    final st = AppState();
    final now = DateTime.now();
    st.db.sales.add(_sale('1', _d(now), 1500));
    st.db.sales.add(_sale('2', _d(now.subtract(const Duration(days: 10))), 2000));
    expect(st.salesTrendPct(), -25);
  });

  test('recentBills: latest first, quotations excluded, max n', () {
    final st = AppState();
    st.db.sales.add(_sale('1', '2026-12-10', 100));
    st.db.sales.add(_sale('2', '2026-12-15', 100));
    st.db.sales.add(_sale('3', '2026-12-16', 100, type: 'quotation'));
    st.db.sales.add(_sale('4', '2026-12-12', 100));
    final r = st.recentBills(3);
    expect(r.map((s) => s.id).toList(), ['2', '4', '1']);
  });

  testWidgets('Home empty state: Total Sales, 7 quick actions, no bills text',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final st = AppState();
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: st,
        child: const MaterialApp(home: Scaffold(body: HomeScreen())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Total Sales'), findsOneWidget);
    expect(find.text('Quick Actions'), findsOneWidget);
    for (final label in [
      'New Bill',
      'Products',
      'Khata',
      'Quotation',
      'Gilgit Work',
      'Kharchay',
      'Rate List',
    ]) {
      expect(find.text(label), findsWidgets, reason: label);
    }
    expect(find.text('Abhi koi bill nahi'), findsOneWidget);
    expect(find.text('Weekly Sales'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
