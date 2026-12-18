import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_traders/models.dart';
import 'package:na_traders/screens_home_products.dart';
import 'package:na_traders/screens_rest.dart';
import 'package:na_traders/screens_scan.dart';
import 'package:na_traders/store.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Light-mode smoke test (dark mode removed): the Firebase-free tabs
/// render in the light theme, the grouped filling card shows one row per
/// flavour with a working packaging selector.
///
/// NOTE: HomeScreen and SettingsScreen are NOT pumped here — they read
/// CloudSync.currentUser (FirebaseAuth.instance), and Firebase is never
/// initialized in widget tests (pre-existing limitation, unrelated to
/// this change). Their dark-mode removal is covered by the zero-hit grep
/// for darkMode/ThemeMode.dark/AppTheme.dark plus flutter analyze.

Future<AppState> _seedState() async {
  final st = AppState();
  final data = await rootBundle.loadString('assets/na-traders-backup.json');
  final seedDb = AppDb.normalizeImport(jsonDecode(data) as Map<String, dynamic>);
  st.db.products.addAll(seedDb.products);
  return st;
}

Future<void> _pump(WidgetTester tester, AppState st, Widget screen) async {
  await tester.pumpWidget(
    ChangeNotifierProvider<AppState>.value(
      value: st,
      child: MaterialApp(
        home: Scaffold(body: screen),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Scan, Products, Sales, Khata, Report tabs render in light mode', (tester) async {
    final st = await _seedState();
    await _pump(tester, st, const ScanScreen(active: true));
    expect(find.text('Scan & Bill'), findsOneWidget);
    await _pump(tester, st, const ProductsScreen());
    expect(find.text('Products'), findsOneWidget);
    await _pump(tester, st, const SalesScreen());
    expect(find.text('Sales'), findsOneWidget);
    await _pump(tester, st, const KhataScreen());
    expect(find.text('Customer khata'), findsOneWidget);
    await _pump(tester, st, const ReportScreen());
    expect(find.text('Month Report'), findsOneWidget);
  });

  testWidgets('grouped filling table: one row per flavour, selector switches variant',
      (tester) async {
    final st = AppState();
    st.db.products.addAll([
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
        ..totalPieces = 10,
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
        ..totalPieces = 24,
    ]);
    await _pump(tester, st, const ProductsScreen());
    // Round 3: All Products table mein ek row per flavour, packaging
    // selector se variant badalta hai. Naam do dafa aata hai — ek
    // product tab par, ek table row mein.
    expect(find.text('All Products'), findsOneWidget);
    expect(find.text('SR'), findsOneWidget);
    expect(find.text('Strawberry Filling'), findsNWidgets(2));
    expect(find.text('5 kg'), findsOneWidget);
    expect(find.text('900 gm'), findsOneWidget);
    // Default: 5 kg variant (Rs 2000/5kg = Rs 400/kg, stock "5 carton").
    expect(find.textContaining('Rs 400'), findsOneWidget);
    expect(find.text('5 carton'), findsOneWidget);
    // Switch to 900 gm: price + stock follow the variant.
    await tester.tap(find.text('900 gm'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Rs 556'), findsOneWidget);
    expect(find.textContaining('Rs 400'), findsNothing);
    expect(find.text('2 carton'), findsOneWidget);
  });

  testWidgets('product tab opens detail with Stock History / Add Stock / Edit tabs',
      (tester) async {
    final st = AppState();
    st.db.products.addAll([
      Product(
          id: '1',
          name: 'Chocolate Sauce',
          category: 'Sauce',
          unit: 'piece',
          perCarton: 12,
          detail: '1300 ml bottle',
          price: 1250,
          cost: 1000,
          barcode: 'NA000001')
        ..totalPieces = 60,
    ]);
    st.db.movements.add(StockMove(
        id: 'm1',
        productId: '1',
        productName: 'Chocolate Sauce',
        date: '2026-12-10',
        type: 'in',
        qtyPieces: 60,
        note: 'Buckets aayi'));
    await _pump(tester, st, const ProductsScreen());
    // Table headers: SR | Product | Packaging | Stock | Rate.
    expect(find.text('SR'), findsOneWidget);
    expect(find.text('Packaging'), findsOneWidget);
    expect(find.text('1300 ml bottle'), findsOneWidget);
    // Product tab (pehla 'Chocolate Sauce') detail kholta hai.
    await tester.tap(find.text('Chocolate Sauce').first);
    await tester.pumpAndSettle();
    expect(find.text('Stock History'), findsWidgets);
    expect(find.text('Add Stock'), findsOneWidget);
    expect(find.text('Edit Product'), findsOneWidget);
    // Stock history table: Aaya (In) header + entry.
    expect(find.text('Aaya (In)'), findsOneWidget);
    expect(find.text('Buckets aayi'), findsOneWidget);
    // Add Stock tab: form choice + quantity stepper.
    await tester.tap(find.text('Add Stock'));
    await tester.pumpAndSettle();
    expect(find.text('Stock kis form mein aaya?'), findsOneWidget);
    expect(find.text('Quantity'), findsOneWidget);
    // Edit Product tab: barcode + edit actions.
    await tester.tap(find.text('Edit Product'));
    await tester.pumpAndSettle();
    expect(find.text('NA000001'), findsWidgets);
    // Wapas All Products tab par table aa jati hai.
    await tester.tap(find.text('All Products'));
    await tester.pumpAndSettle();
    expect(find.text('SR'), findsOneWidget);
  });
}
