import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_traders/lang.dart';
import 'package:na_traders/main.dart';
import 'package:na_traders/models.dart';
import 'package:na_traders/phone_link.dart';
import 'package:na_traders/screens_home_products.dart';
import 'package:na_traders/screens_rest.dart';
import 'package:na_traders/screens_scan.dart';
import 'package:na_traders/store.dart';
import 'package:na_traders/theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Round 2 (2026-12-10): language toggle completeness, Home stock
/// section with per-variant cost, bill-card fixed buttons, desktop
/// left sidebar.

AppState _seedStockState() {
  final st = AppState();
  st.db.products.addAll([
    // Two variants of one flavour, different costs: each row's cost
    // must use its OWN variant's cost price, never a flat product cost.
    Product(
        id: '8',
        name: 'Strawberry Filling',
        category: 'Filling',
        unit: 'piece',
        perCarton: 2,
        detail: '5 kg bucket (2 per carton)',
        price: 2000,
        cost: 1500,
        barcode: 'NA000008')
      ..totalPieces = 10, // 5 carton
    Product(
        id: '16',
        name: 'Strawberry Filling (900 gm)',
        category: 'Filling',
        unit: 'piece',
        perCarton: 12,
        detail: '900 gm bottle (12 per carton)',
        price: 500,
        cost: 350,
        barcode: 'NA000016')
      ..totalPieces = 24, // 2 carton
    Product(
        id: '1',
        name: 'Chocolate Sauce',
        category: 'Sauce',
        unit: 'piece',
        perCarton: 12,
        detail: '1300 ml bottle',
        price: 1250,
        cost: 0, // cost unset -> dash, never Rs 0
        barcode: 'NA000001')
      ..totalPieces = 76, // 6 carton + 4 bottles
  ]);
  return st;
}

AppState _seedPendingBill() {
  final st = AppState();
  st.db.sales.add(Sale(
    id: 's1',
    number: 'BILL-0001',
    type: 'bill',
    date: '2026-12-09',
    customerName: 'Demo Bakery',
    items: [
      SaleItem(productId: 'p1', name: 'Demo Chocolate', qtyPieces: 2, price: 1250, cost: 900),
    ],
    paid: 0,
    total: 2500,
    delivery: 'pending',
  ));
  return st;
}

Future<void> _pump(WidgetTester tester, AppState st, Widget screen) async {
  await tester.pumpWidget(
    ChangeNotifierProvider<AppState>.value(
      value: st,
      child: MaterialApp(home: Scaffold(body: screen)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    // Load the app's real bundled fonts: without them widget tests
    // render text with the fixed-width test font, which is ~2x wider
    // than Roboto and invents overflows that do not exist on device.
    Future<void> load(String family, String asset) async {
      final loader = FontLoader(family);
      loader.addFont(rootBundle.load(asset));
      await loader.load();
    }

    await load('Roboto', 'assets/fonts/Roboto-Regular.ttf');
    await load('Roboto', 'assets/fonts/Roboto-Medium.ttf');
    await load('Roboto', 'assets/fonts/Roboto-Bold.ttf');
    await load('Roboto', 'assets/fonts/Roboto-Black.ttf');
    await load('Oswald', 'assets/fonts/Oswald-Variable.ttf');
  });

  test('language: every key has a non-empty ur AND en value', () {
    expect(langKeys, isNotEmpty);
    for (final k in langKeys) {
      final ur = langValue('ur', k);
      final en = langValue('en', k);
      expect(ur, isNotNull, reason: 'missing ur for $k');
      expect(en, isNotNull, reason: 'missing en for $k');
      expect(ur!.isNotEmpty, isTrue, reason: 'empty ur for $k');
      expect(en!.isNotEmpty, isTrue, reason: 'empty en for $k');
      // No {placeholder} may survive a plain tr() lookup unfilled for
      // keys that are NOT format strings — format keys are covered by
      // their own trf() tests below via spot checks.
      expect(tr('en', k), isNot(k), reason: 'en falls back to key for $k');
    }
  });

  test('language: spot checks — English mode is actually English', () {
    expect(tr('en', 'home_prev_month'), 'Previous month');
    expect(tr('en', 'common_save'), 'Save');
    expect(tr('en', 'sale_none'), 'No sales yet.');
    expect(tr('en', 'khata_title'), 'Customer ledger');
    expect(tr('en', 'scan_title'), 'Scan & Bill');
    expect(tr('en', 'report_title'), "Month's report");
    expect(tr('en', 'guide_1_title'), '1 · Add a product');
    expect(tr('en', 'common_greeting'), 'Hello');
    expect(tr('en', 'home_stock_title'), 'Stock — per product');
    expect(tr('ur', 'home_prev_month'), 'Pichla mahina');
    expect(tr('ur', 'sale_none'), 'Abhi koi sale nahi.');
    // Format strings fill their placeholders in both languages.
    expect(
        trf('en', 'home_profit_split', {'a': 'Rs 100', 'b': 'Rs 50'}),
        'Received Rs 100 · Due Rs 50');
    expect(
        trf('ur', 'home_profit_split', {'a': 'Rs 100', 'b': 'Rs 50'}),
        'Mila hua Rs 100 · Baqaya Rs 50');
  });

  test('stock cost is per-variant: variant stock x its own cost', () {
    final st = _seedStockState();
    final fiveKg = st.db.products[0];
    final nineHundred = st.db.products[1];
    // 5 kg variant: 10 pieces x Rs 1500 = Rs 15,000.
    expect(fiveKg.stockCost, 15000);
    // 900 gm variant: 24 bottles x Rs 350 = Rs 8,400 (NOT 24 x 1500).
    expect(nineHundred.stockCost, 8400);
    // Cost unset -> stock cost 0 (row shows a dash, never Rs 0).
    expect(st.db.products[2].stockCost, 0);
  });

  // Build #11 change #16: Home par 4 stat cards (Today Sales, Khata
  // Lena Hai, Today Kharcha, Stock Items) + Quick Actions + Recent
  // Bills + Weekly Sales. Per-product stock detail Products mein hai.
  testWidgets('Home stat cards + quick actions render (build #11)',
      (tester) async {
    tester.view.physicalSize = const Size(360, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await _pump(tester, _seedStockState(), const HomeScreen());
    expect(find.text('Total Sales'), findsOneWidget);
    expect(find.text('Khata Lena Hai'), findsOneWidget);
    expect(find.text('Today Kharcha'), findsOneWidget);
    expect(find.text('Stock Items'), findsOneWidget);
    expect(find.text('Quick Actions'), findsOneWidget);
    expect(find.text('Recent Bills'), findsOneWidget);
    expect(find.text('Weekly Sales'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home renders in English mode (build #11)', (tester) async {
    tester.view.physicalSize = const Size(360, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final st = _seedStockState();
    st.lang = 'en';
    await _pump(tester, st, const HomeScreen());
    expect(find.text('Today Expenses'), findsOneWidget);
    expect(find.text('Today Kharcha'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bill card: WhatsApp/Print buttons do not move on chip tap',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final st = _seedPendingBill();
    await _pump(tester, st, const SalesScreen());
    // Build #10: Sales table hai — row tap se bill card khulta hai.
    await tester.tap(find.textContaining('BILL-0001'));
    await tester.pumpAndSettle();
    expect(find.text('Delivery: Pending — tap karo'), findsOneWidget);
    final before = tester.getTopLeft(find.text('WhatsApp'));
    final beforePrint = tester.getTopLeft(find.text('Print'));
    // Pending -> Delivered: buttons must not move a pixel.
    await tester.tap(find.text('Delivery: Pending — tap karo'));
    await tester.pumpAndSettle();
    expect(find.text('✓ Delivered'), findsOneWidget);
    expect(tester.getTopLeft(find.text('WhatsApp')), before);
    expect(tester.getTopLeft(find.text('Print')), beforePrint);
    // Delivered -> Pending: still fixed.
    await tester.tap(find.text('✓ Delivered'));
    await tester.pumpAndSettle();
    expect(find.text('Delivery: Pending — tap karo'), findsOneWidget);
    expect(tester.getTopLeft(find.text('WhatsApp')), before);
    expect(tester.getTopLeft(find.text('Print')), beforePrint);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bill card buttons stay fixed at desktop width too',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final st = _seedPendingBill();
    await _pump(tester, st, const SalesScreen());
    await tester.tap(find.textContaining('BILL-0001'));
    await tester.pumpAndSettle();
    final before = tester.getTopLeft(find.text('WhatsApp'));
    await tester.tap(find.text('Delivery: Pending — tap karo'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('WhatsApp')), before);
    expect(tester.takeException(), isNull);
  });

  // Build #11: desktop par permanent navy sidebar (approved mockups);
  // Scan menu mein nahi; Month Report neeche alag; Settings corner par.
  testWidgets('desktop: permanent navy sidebar, no Scan item (build #11)',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final st = AppState();
    st.setTab(AppState.tabProducts);
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: st,
        child: const MaterialApp(home: HomeShell()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Pak Feroza'), findsWidgets); // sidebar title + Admin card
    expect(find.text('Scan'), findsNothing);
    expect(find.text('Gilgit Work'), findsOneWidget);
    expect(find.text('Arif Account'), findsOneWidget);
    expect(find.byType(BottomNavigationBar), findsNothing);
    // Sidebar navigation works.
    await tester.tap(find.text('Bill').first);
    await tester.pumpAndSettle();
    expect(st.tab, AppState.tabBill);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile: bottom bar stays, no sidebar', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final st = AppState();
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: st,
        child: const MaterialApp(home: HomeShell()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('MENU'), findsNothing);
    // Liquid Glass bottom nav: 5 destinations (labels se check).
    for (final label in ['Home', 'Products', 'Bill', 'Khata', 'More']) {
      expect(find.text(label), findsWidgets, reason: 'bottom nav: $label');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('block FrostButton caps at 480 on desktop, full width on mobile',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: FrostButton('Test', block: true, onPressed: () {})),
    ));
    await tester.pumpAndSettle();
    // The FrostButton widget itself is full-width (Align); the visible
    // glass surface is capped at 480 on desktop.
    expect(tester.getSize(find.byType(GlassSurface)).width, 480);
    tester.view.physicalSize = const Size(360, 800);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(GlassSurface)).width, 360);
    expect(tester.takeException(), isNull);
  });

  test('phone link settings persist across AppState init', () async {
    final st = AppState();
    await st.init();
    await st.setPhoneLink(ip: '192.168.1.5', code: '1234', connected: true);
    await st.setPhoneLinkSendMode(true);
    final st2 = AppState();
    await st2.init();
    expect(st2.phoneLinkIp, '192.168.1.5');
    expect(st2.phoneLinkCode, '1234');
    expect(st2.phoneLinkConnected, isTrue);
    expect(st2.phoneLinkSendMode, isTrue);
    await st2.setPhoneLink(ip: '', code: '', connected: false);
    expect(st2.phoneLinkSendMode, isFalse);
  });

  testWidgets('desktop Scan tab shows the phone-link receive card',
      (tester) async {
    // Widget tests default to Android — force a desktop platform so
    // _isDesktop is true (no server running here).
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    // Tall viewport so the whole Scan ListView builds at once (the card
    // sits below the fold at normal height).
    tester.view.physicalSize = const Size(1280, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final st = AppState();
    await _pump(tester, st, const ScanScreen(active: true));
    // Reset the override before the test ends (tearDown is too late —
    // the binding verifies debug vars right after the body returns).
    debugDefaultTargetPlatformOverride = null;
    // Build #11: scan popup content — desktop par phone-connect
    // (laptop IP + code) dikhta hai, camera nahi.
    expect(find.textContaining('Phone'), findsWidgets);
    expect(find.text('Laptop se jodo'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile Scan tab shows the connect-to-laptop card',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    tester.view.physicalSize = const Size(360, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final st = AppState();
    await _pump(tester, st, const ScanScreen(active: true));
    // Reset the override before the test ends (tearDown is too late —
    // the binding verifies debug vars right after the body returns).
    debugDefaultTargetPlatformOverride = null;
    // Build #11: mobile scan content — camera + laptop connect.
    expect(find.text('Laptop se connect'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
