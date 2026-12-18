import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_traders/models.dart';
import 'package:na_traders/screens_rest.dart';
import 'package:na_traders/store.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Bill-card overflow (reported 2026-12-10 ~10:56 PKT): on the Sales
/// screen, a Pending bill's action row — delivery chip + Detail/Edit +
/// Dobara banao + WhatsApp + Print + Delete, all in one unwrapped Row —
/// spills outside the card at phone width. The Pending chip text is
/// longer than the Delivered one, so the spill shows up when the status
/// is Pending. Spec: only Print + WhatsApp inline; the rest move into a
/// frosted-glass ⋮ dropdown menu (with Delete), nothing overflows.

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

Future<void> _pump(WidgetTester tester, AppState st) async {
  await tester.pumpWidget(
    ChangeNotifierProvider<AppState>.value(
      value: st,
      child: const MaterialApp(home: Scaffold(body: SalesScreen())),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('pending bill card does not overflow at phone width 360', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await _pump(tester, _seedPendingBill());
    expect(find.textContaining('BILL-0001'), findsOneWidget);
    // Any RenderFlex overflow is reported as a FlutterError.
    final err = tester.takeException();
    expect(err, isNull, reason: 'Bill card action row overflowed at 360px: $err');
  });

  testWidgets('pending bill card does not overflow at desktop width 1280', (tester) async {
    tester.view.physicalSize = const Size(1280, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await _pump(tester, _seedPendingBill());
    expect(find.text('BILL-0001'), findsOneWidget);
    final err = tester.takeException();
    expect(err, isNull, reason: 'Bill card action row overflowed at 1280px: $err');
  });

  testWidgets('bill card: only Print + WhatsApp inline, rest in the ⋮ menu', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await _pump(tester, _seedPendingBill());
    // Build #10: Sales table hai — row par tap se bill card khulta hai.
    await tester.tap(find.textContaining('BILL-0001'));
    await tester.pumpAndSettle();
    // Inline actions only.
    expect(find.text('Print'), findsOneWidget);
    expect(find.text('WhatsApp'), findsOneWidget);
    expect(find.text('Detail / Edit'), findsNothing);
    expect(find.text('Dobara banao'), findsNothing);
    expect(find.text('Delete'), findsNothing);
    // Open the ⋮ menu: all three extra actions appear, incl. Delete.
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    expect(find.text('Detail / Edit'), findsOneWidget);
    expect(find.text('Dobara banao'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
    // Delete ab code ke saath confirm mangta hai (build #10 security).
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Ye bill delete karo?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    // Bill is still there — Cancel did not delete it.
    expect(find.textContaining('BILL-0001'), findsWidgets);
    final err = tester.takeException();
    expect(err, isNull, reason: 'Bill card overflowed during menu flow: $err');
  });
}
