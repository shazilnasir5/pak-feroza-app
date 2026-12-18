// Build #10 responsive verification: har nayi screen mobile (360px)
// aur laptop (1280px) dono par bina overflow ke render ho.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_traders/main.dart';
import 'package:na_traders/models.dart';
import 'package:na_traders/store.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

AppState _seeded() {
  final st = AppState();
  st.db.products.addAll([
    Product(id: '1', name: 'Chocolate Sauce', category: 'Sauce', unit: 'piece', perCarton: 12, detail: '1300 ml bottle', price: 1250, cost: 1000, barcode: 'NA000001')..totalPieces = 60,
    Product(id: '2', name: 'Strawberry Filling', category: 'Filling', unit: 'piece', perCarton: 2, detail: '5 kg bucket (2 per carton)', price: 2000, cost: 1500, barcode: 'NA000008')..totalPieces = 10,
    Product(id: '3', name: 'Strawberry Filling (900 gm)', category: 'Filling', unit: 'piece', perCarton: 12, detail: '900 gm bottle (12 per carton)', price: 500, cost: 350, barcode: 'NA000016')..totalPieces = 24,
  ]);
  st.db.movements.add(StockMove(id: 'm1', productId: '1', productName: 'Chocolate Sauce', date: '2026-12-10', type: 'in', qtyPieces: 60, note: 'Buckets aayi'));
  st.db.customers.add(Customer(id: 'c1', name: 'Madina Bakery', phone: '03001234567', entries: [
    LedgerEntry(id: 'e1', date: '2026-12-10', type: 'udhaar', amount: 5000, note: 'Saaman'),
    LedgerEntry(id: 'e2', date: '2026-12-11', type: 'payment', amount: 2000, note: '', method: 'Cash'),
  ]));
  st.db.sales.add(Sale(
    id: 's1', number: 'INV-0001', type: 'invoice', date: '2026-12-10',
    customerName: 'Madina Bakery', customerId: 'c1',
    items: [SaleItem(productId: '1', name: 'Chocolate Sauce', qtyPieces: 4, price: 1250, cost: 1000)],
    paid: 2000, total: 5000, delivery: 'pending',
  ));
  st.db.expenses.addAll([
    Expense(id: 'x1', category: 'Transport', amount: 1500, date: '2026-12-05', note: 'Petrol'),
    Expense(id: 'x2', category: 'Generator diesel', amount: 3200, date: '2026-12-08', note: ''),
  ]);
  st.db.workers.add(Worker(id: 'w1', name: 'Sobia', entries: [
    WorkerEntry(id: 'we1', date: '2026-12-10', machineKg: 20, chantiKg: 5),
    WorkerEntry(id: 'we2', date: '2026-12-11', machineKg: 10, chantiKg: 0),
  ]));
  st.db.arifTransfers.add(ArifTransfer(id: 'a1', date: '2026-12-10', fromName: 'Feroza', toName: 'Arif', amount: 500000, channel: 'Online'));
  st.db.arifReports.add(ArifReportEntry(id: 'r1', date: '2026-12-10', weightKg: 120));
  st.addToCart(st.db.products.first, 13, asBig: true);
  return st;
}

Future<void> _pumpShell(WidgetTester tester, AppState st) async {
  await tester.pumpWidget(
    ChangeNotifierProvider<AppState>.value(
      value: st,
      child: const MaterialApp(home: HomeShell()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
  });

  for (final width in [360.0, 1280.0]) {
    testWidgets('all build #11 tabs render without overflow at ${width.toInt()}px', (tester) async {
      tester.view.physicalSize = Size(width, width < 900 ? 800 : 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final st = _seeded();
      // Build #11 tabs: Products, Bill, Sales, Khata, Quotation,
      // Expenses, Gilgit, Arif, RateList (Home Firebase read ki wajah
      // se skip — light_smoke bhi yahi karta hai).
      final failures = <String>[];
      for (final tab in [1, 2, 3, 4, 5, 6, 7, 8, 9]) {
        st.setTab(tab);
        await _pumpShell(tester, st);
        final ex = tester.takeException();
        if (ex != null) failures.add('tab $tab: $ex');
      }
      await tester.pump(const Duration(seconds: 3)); // cart highlight timer
      expect(failures, isEmpty, reason: 'overflow at ${width.toInt()}px: $failures');
    });
  }

  testWidgets('mobile bottom bar has 5 items and fits 360px', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final st = _seeded();
    st.setTab(AppState.tabBill);
    await _pumpShell(tester, st);
    // Liquid Glass bottom nav: 5 destinations (labels se check).
    for (final label in ['Home', 'Products', 'Bill', 'Khata', 'More']) {
      expect(find.text(label), findsWidgets, reason: 'bottom nav: $label');
    }
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 3));
  });
}
