// Voice round (2026-12-18) screenshot capture — real app screens
// with seeded demo data, real fonts. Not part of the shipped suite
// assertions; writes PNGs to hidden_files/voice_round_screenshots/.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_traders/main.dart';
import 'package:na_traders/models.dart';
import 'package:na_traders/pdf_docs.dart';
import 'package:na_traders/screens_home_products.dart';
import 'package:na_traders/screens_rest.dart';
import 'package:na_traders/store.dart';
import 'package:na_traders/theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Muse ki machine par goal ke hidden_files mein, doosri machine par
// project ke build/ folder mein — taake source zip se bhi test chale.
final _outDir =
    Directory('/home/hatch/workspace/goals/n-a-traders-website-go-live/hidden_files')
            .existsSync()
        ? '/home/hatch/workspace/goals/n-a-traders-website-go-live/hidden_files/voice_round_screenshots'
        : 'build/voice_round_screenshots';

Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(rootBundle.load('assets/fonts/$f'));
    }
    await loader.load();
  }

  await load('Poppins', [
    'Poppins-Regular.ttf',
    'Poppins-Medium.ttf',
    'Poppins-SemiBold.ttf',
    'Poppins-Bold.ttf',
    'Poppins-ExtraBold.ttf',
  ]);
  await load('Oswald', ['Oswald-Variable.ttf']);
  await load('Roboto', [
    'Roboto-Regular.ttf',
    'Roboto-Medium.ttf',
    'Roboto-Bold.ttf',
    'Roboto-Black.ttf',
  ]);
  // Material icons font (test env mein default nahi milta).
  final icons = FontLoader('MaterialIcons');
  icons.addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icons.load();
}

AppState _seeded() {
  final st = AppState();
  st.db.products.addAll([
    Product(id: '1', name: 'Chocolate Sauce', category: 'Sauce', unit: 'piece', perCarton: 12, detail: '1300 ml bottle', price: 1250, cost: 1000, barcode: 'NA000001')..totalPieces = 60,
    Product(id: '2', name: 'Strawberry Sauce', category: 'Sauce', unit: 'piece', perCarton: 12, detail: '1300 ml bottle', price: 1150, cost: 900, barcode: 'NA000002')..totalPieces = 48,
    Product(id: '3', name: 'Demo Filling', category: 'Filling', unit: 'piece', perCarton: 2, detail: '5 kg bucket (2 per carton)', price: 5500, cost: 4200, barcode: 'NA000010')..totalPieces = 20,
    Product(id: '4', name: 'Demo Filling (900 gm)', category: 'Filling', unit: 'piece', perCarton: 12, detail: '900 gm bottle (12 per carton)', price: 1100, cost: 800, barcode: 'NA000011')..totalPieces = 36,
    Product(id: '5', name: 'Strawberry Filling', category: 'Filling', unit: 'piece', perCarton: 2, detail: '5 kg bucket (2 per carton)', price: 5200, cost: 4000, barcode: 'NA000012')..totalPieces = 14,
    Product(id: '6', name: 'Strawberry Filling (900 gm)', category: 'Filling', unit: 'piece', perCarton: 12, detail: '900 gm bottle (12 per carton)', price: 1050, cost: 750, barcode: 'NA000013')..totalPieces = 30,
  ]);
  st.db.movements.add(StockMove(id: 'm1', productId: '3', productName: 'Demo Filling', date: '2026-12-03', type: 'in', qtyPieces: 20, note: 'Stock aaya'));

  final madina = Customer(id: 'c1', name: 'Madina Bakery', phone: '03001234567', entries: [
    LedgerEntry(id: 'e1', date: '2026-12-05', type: 'udhaar', amount: 22000, note: 'Demo Filling x 4 @ Rs 5,500', productName: 'Demo Filling', quantityLabel: '2 Carton 2 x 5 kg', pricePerKg: 1100),
    LedgerEntry(id: 'e2', date: '2026-12-08', type: 'payment', amount: 10000, note: '', method: 'Cash'),
    LedgerEntry(id: 'e3', date: '2026-12-12', type: 'udhaar', amount: 15600, note: 'Strawberry Filling x 3 @ Rs 5,200', productName: 'Strawberry Filling', quantityLabel: '3 Bucket', pricePerKg: 1040),
    LedgerEntry(id: 'e4', date: '2026-12-15', type: 'payment', amount: 5000, note: '', method: 'Online'),
  ]);
  final city = Customer(id: 'c2', name: 'City Bakery', phone: '03219876543', entries: [
    LedgerEntry(id: 'e5', date: '2026-12-09', type: 'udhaar', amount: 15000, note: 'Chocolate Sauce x 12', productName: 'Chocolate Sauce', quantityLabel: '1 Carton', pricePerKg: 0),
  ]);
  st.db.customers.addAll([madina, city]);

  st.db.sales.addAll([
    Sale(
      id: 's1', number: 'INV-0007', type: 'invoice', date: '2026-12-12',
      customerName: 'Madina Bakery', customerId: 'c1',
      items: [
        SaleItem(productId: '3', name: 'Demo Filling', packaging: 'Carton 2 x 5 kg', qtyLabel: '2 Carton 2 x 5 kg', qtyPieces: 4, price: 5500, cost: 4200),
        SaleItem(productId: '1', name: 'Chocolate Sauce', packaging: 'Carton', qtyLabel: '1 Carton', qtyPieces: 12, price: 1250, cost: 1000),
      ],
      paid: 20000, total: 37000, delivery: 'pending',
    ),
    Sale(
      id: 's2', number: 'BILL-0003', type: 'bill', date: '2026-12-14',
      customerName: 'City Bakery', customerId: 'c2',
      items: [SaleItem(productId: '1', name: 'Chocolate Sauce', packaging: 'Bottle', qtyLabel: '6 Bottle', qtyPieces: 6, price: 1250, cost: 1000)],
      paid: 7500, total: 7500, delivery: 'pending',
    ),
    Sale(
      id: 's3', number: 'Q-0002', type: 'quotation', date: '2026-12-10',
      customerName: 'Madina Bakery', customerId: 'c1',
      // F4 seed: quotation items base-unit mein save hote hain —
      // filling 10 kg @ 1100/kg, sauce 12 bottles @ 1250/bottle.
      items: [
        SaleItem(productId: '3', name: 'Demo Filling', qtyPieces: 10, price: 1100, cost: 840, weightLabel: '10kg', qtyLabel: '10kg'),
        SaleItem(productId: '1', name: 'Chocolate Sauce', qtyPieces: 12, price: 1250, cost: 1000, weightLabel: '12 Bottle', qtyLabel: '12 Bottle'),
      ],
      paid: 0, total: 26000, delivery: 'pending',
    ),
  ]);

  st.db.workers.addAll([
    Worker(id: 'w1', name: 'Sobia', entries: [
      WorkerEntry(id: 'we1', date: '2026-12-02', machineKg: 20, chantiKg: 5),
      WorkerEntry(id: 'we2', date: '2026-12-05', machineKg: 18, chantiKg: 4),
      WorkerEntry(id: 'we3', date: '2026-12-09', machineKg: 22, chantiKg: 6),
      WorkerEntry(id: 'we4', date: '2026-12-13', machineKg: 15, chantiKg: 3),
      WorkerEntry(id: 'we5', date: '2026-12-16', machineKg: 19, chantiKg: 5),
    ]),
    Worker(id: 'w2', name: 'Ahmed', entries: [
      WorkerEntry(id: 'we6', date: '2026-12-04', machineKg: 12, chantiKg: 2),
      WorkerEntry(id: 'we7', date: '2026-12-11', machineKg: 14, chantiKg: 3),
    ]),
  ]);

  st.db.expenses.addAll([
    Expense(id: 'x1', category: 'Petrol', amount: 4500, date: '2026-12-03', registerId: 'petrol', paidChannel: 'Cash', values: {'Date': '2026-12-03', 'Descriptions': 'Petrol', 'Qty/Ltr': '15', 'Unit Price': '300', 'Amount': '4500', 'Paid Channel': 'Cash'}),
    Expense(id: 'x2', category: 'Petrol', amount: 6000, date: '2026-12-10', registerId: 'petrol', paidChannel: 'Online', values: {'Date': '2026-12-10', 'Descriptions': 'Petrol', 'Qty/Ltr': '20', 'Unit Price': '300', 'Amount': '6000', 'Paid Channel': 'Online'}),
    Expense(id: 'x3', category: 'Cheeni', amount: 28000, date: '2026-12-06', registerId: 'purchase', paidChannel: 'Cash', values: {'Date': '2026-12-06', 'Descriptions': 'Cheeni', 'Qty': '200', 'Rate': '140', 'Amount': '28000', 'Paid Channel': 'Cash'}),
  ]);

  st.db.arifTransfers.addAll([
    ArifTransfer(id: 'a1', date: '2026-11-20', fromName: 'Feroza', toName: 'Arif', amount: 500000, channel: 'Online', remarks: 'Advance'),
    ArifTransfer(id: 'a2', date: '2026-12-05', fromName: 'Feroza', toName: 'Arif', amount: 300000, channel: 'Cash'),
    ArifTransfer(id: 'a3', date: '2026-12-14', fromName: 'Feroza', toName: 'Arif', amount: 200000, channel: 'Online'),
  ]);
  st.db.arifSummary.addAll([
    ArifSummaryRow(id: 'as1', description: '2024', transferAmount: 1200000, weightKg: 3200, amount: 960000),
    ArifSummaryRow(id: 'as2', description: '2025', transferAmount: 1800000, weightKg: 4100, amount: 1230000),
  ]);
  st.db.arifReports.addAll([
    ArifReportEntry(id: 'r1', date: '2026-12-03', weightKg: 120, status: 'Report received'),
    ArifReportEntry(id: 'r2', date: '2026-12-07', weightKg: 135, status: 'Report received'),
    ArifReportEntry(id: 'r3', date: '2026-12-12', weightKg: 128, status: 'Report received'),
    ArifReportEntry(id: 'r4', date: '2026-12-16', weightKg: 140, status: 'Report received'),
  ]);

  st.addToCart(st.db.products[2], 4, asBig: true);
  st.addToCart(st.db.products[0], 6);
  return st;
}

final _boundaryKey = GlobalKey();

Future<void> _shot(WidgetTester tester, String name) async {
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    final boundary = _boundaryKey.currentContext!.findRenderObject()!
        as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final f = File('$_outDir/$name.png');
    await f.parent.create(recursive: true);
    await f.writeAsBytes(bytes!.buffer.asUint8List());
  });
  // ignore: avoid_print
  print('shot $name');
}

Future<void> _pump(WidgetTester tester, AppState st, Widget home) async {
  await tester.pumpWidget(
    RepaintBoundary(
      key: _boundaryKey,
      child: ChangeNotifierProvider<AppState>.value(
        value: st,
        // Asal app wala theme, taake captures real app jaisay hon
        // (popup menu glass border waghera).
        child: MaterialApp(theme: AppTheme.light(), home: home),
      ),
    ),
  );
  await tester.pumpAndSettle();
  // Logo asset pehle load kar lo taake pehli capture mein khaali
  // safed square na aaye.
  final ctx = tester.element(find.byType(MaterialApp));
  await tester.runAsync(() async {
    await precacheImage(const AssetImage('assets/logo_mark.png'), ctx);
    await precacheImage(const AssetImage('assets/logo.png'), ctx);
    await precacheImage(const AssetImage('assets/pf_header.jpg'), ctx);
    await precacheImage(const AssetImage('assets/pf_footer.jpg'), ctx);
  });
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await _loadFonts();
  });

  testWidgets('laptop shots 1440x900', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final st = _seeded();

    st.setTab(AppState.tabHome);
    await _pump(tester, st, const HomeShell());
    await _shot(tester, 'home_desktop');

    st.setTab(AppState.tabProducts);
    await _shot(tester, 'products_laptop');
    // Glass proof: row popup menu open, then delete dialog.
    await tester.tap(find.byType(PopupMenuButton<String>).first);
    await _shot(tester, 'products_menu_laptop');
    await tester.tap(find.text('Delete').last);
    await _shot(tester, 'dialog_laptop');
    await tester.tapAt(const Offset(720, 120));
    await tester.pumpAndSettle();

    st.setTab(AppState.tabBill);
    await _shot(tester, 'bill_laptop');

    st.setTab(AppState.tabSales);
    await _shot(tester, 'sales_laptop');

    st.setTab(AppState.tabKhata);
    await _shot(tester, 'khata_laptop');

    st.setTab(AppState.tabGilgit);
    await _shot(tester, 'gilgit_laptop');

    st.setTab(AppState.tabExpenses);
    await _shot(tester, 'expenses_laptop');

    st.setTab(AppState.tabArif);
    await _shot(tester, 'arif_transfers_laptop');
    await tester.tap(find.text('Weight Summary'));
    await _shot(tester, 'arif_summary_laptop');
    await tester.tap(find.text('Arif Report'));
    await _shot(tester, 'arif_report_laptop');

    st.setTab(AppState.tabQuotation);
    await _shot(tester, 'quotation_laptop');

    st.setTab(AppState.tabRateList);
    await _shot(tester, 'rate_list_laptop');

    await _pump(tester, st, const ReportScreen());
    await _shot(tester, 'month_report_laptop');
    await _pump(tester, st, const HomeShell());

    // Sidebar band (cross) — table ko poori screen.
    st.setTab(AppState.tabSales);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close));
    await _shot(tester, 'sales_sidebar_closed_laptop');
    await tester.tap(find.byIcon(Icons.chevron_right));
    await tester.pumpAndSettle();

    // Admin button — account sheet.
    await tester.tap(find.text('Pak Feroza').last);
    await _shot(tester, 'admin_sheet_laptop');
    await tester.tapAt(const Offset(720, 120));
    await tester.pumpAndSettle();

    await _pump(tester, st, const SettingsScreen());
    await _shot(tester, 'settings_laptop');
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('tablet home 834x1112', (tester) async {
    tester.view.physicalSize = const Size(834, 1112);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final st = _seeded();
    st.setTab(AppState.tabHome);
    await _pump(tester, st, const HomeShell());
    await _shot(tester, 'home_tablet');
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('mobile shots 390x844', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    // Status bar / notch simulation for safe-area proof.
    tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
    addTearDown(tester.view.reset);
    final st = _seeded();

    st.setTab(AppState.tabHome);
    await _pump(tester, st, const HomeShell());
    await _shot(tester, 'home_mobile');
    await tester.drag(find.byType(ListView).first, const Offset(0, -700));
    await tester.pumpAndSettle();
    await _shot(tester, 'home_mobile_scroll');

    st.setTab(AppState.tabProducts);
    await _shot(tester, 'products_mobile');

    st.setTab(AppState.tabBill);
    await _shot(tester, 'bill_mobile');

    st.setTab(AppState.tabKhata);
    await _shot(tester, 'khata_mobile');

    st.setTab(AppState.tabSales);
    await _shot(tester, 'sales_mobile');

    st.setTab(AppState.tabGilgit);
    await _shot(tester, 'gilgit_mobile');

    st.setTab(AppState.tabExpenses);
    await _shot(tester, 'expenses_mobile');

    st.setTab(AppState.tabArif);
    await _shot(tester, 'arif_mobile');

    await _pump(tester, st, const SettingsScreen());
    await _shot(tester, 'settings_mobile');
    await tester.pump(const Duration(seconds: 3));
  });

  test('documents: invoice, quotation, ledger PDFs', () async {
    final st = _seeded();
    final inv = st.db.sales.firstWhere((s) => s.type == 'invoice');
    final quot = st.db.sales.firstWhere((s) => s.type == 'quotation');
    final madina = st.db.customers.first;
    final invBytes = await buildBillPdf(inv, null, profile: st.db.profile, products: st.db.products);
    final quotBytes = await buildQuotationPdf(quot, null, profile: st.db.profile, products: st.db.products);
    final ledBytes = await buildLedgerPdf(madina, st.db.sales, profile: st.db.profile);
    final tmp = Directory.systemTemp.path;
    await File('$tmp/pf_invoice.pdf').writeAsBytes(invBytes);
    await File('$tmp/pf_quotation.pdf').writeAsBytes(quotBytes);
    await File('$tmp/pf_ledger.pdf').writeAsBytes(ledBytes);
    expect(invBytes.length, greaterThan(1000));
    expect(quotBytes.length, greaterThan(1000));
    expect(ledBytes.length, greaterThan(1000));
  });
}
