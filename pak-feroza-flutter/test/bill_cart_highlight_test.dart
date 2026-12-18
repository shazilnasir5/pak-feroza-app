import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_traders/models.dart';
import 'package:na_traders/screens_bill.dart';
import 'package:na_traders/store.dart';
import 'package:na_traders/theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Bill cart highlight (correction 2026-12-11 ~00:56 — build #8 ne
/// highlight GALAT jagah lagaya tha, Products list mein; user ka
/// matlab BILL cart tha): bill mein product add ho — camera scan,
/// manual barcode, naam search ya 'Bill mein' — to uski cart line
/// ~2 second highlight ho (halki neeli tint + brand border + naam
/// gehra neela), phir apne aap khatam. Dobara add karne par line
/// phir se highlight hoti hai aur timer dobara shuru hota hai.
///
/// NOTE: fake time sirf explicit pump() se aage badhta hai — helper
/// mein pumpAndSettle nahi, warna uska andaza-na-hone-wala waqt
/// 2-second timer wale expects kharab kar deta hai.

Product _realSauce() => Product(
      id: '1',
      name: 'Chocolate Sauce',
      category: '',
      unit: 'piece',
      perCarton: 12,
      detail: '1300 ml bottle',
      price: 1250,
      cost: 1000,
      barcode: 'NA000001',
    );

AppState _stateWithSauce() {
  final st = AppState();
  st.db.products.add(_realSauce());
  return st;
}

Future<void> _pumpScan(WidgetTester tester, AppState st) async {
  await tester.pumpWidget(
    ChangeNotifierProvider<AppState>.value(
      value: st,
      child: const MaterialApp(
        home: Scaffold(body: BillScreen()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Build #10: manual barcode Bill ke ⋮ menu ke andar hai; add ka
/// asal rasta handleCode hi hai (scan/manual dono yahin aate hain).
/// Aakhri pump(600ms) highlight animation (500ms) poora karta hai.
Future<void> _addByManualBarcode(
    WidgetTester tester, AppState st, String code) async {
  st.handleCode(code);
  await tester.pump(const Duration(milliseconds: 600));
}

/// Cart line ka naam — sirf Text widget (EditableText nahi).
Finder _nameText(String name) =>
    find.byWidgetPredicate((w) => w is Text && w.data == name);

Color? _nameColor(WidgetTester tester, String name) =>
    tester.widget<Text>(_nameText(name)).style?.color;

/// Cart line ki tint — line ko wrap karne wala AnimatedContainer.
Color? _lineColor(WidgetTester tester, String name) {
  final wrap = find.ancestor(
      of: _nameText(name), matching: find.byType(AnimatedContainer));
  expect(wrap, findsOneWidget);
  final deco = tester.widget<AnimatedContainer>(wrap).decoration;
  return (deco as BoxDecoration?)?.color;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('manual barcode add highlights the cart line, then clears',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final st = _stateWithSauce();
    await _pumpScan(tester, st);
    expect(st.cart, isEmpty);
    expect(st.lastAddedCartProductId, isNull);

    await _addByManualBarcode(tester, st, 'NA000001');

    // 1 carton add hua aur line highlight on hai: tint + naam gehra neela.
    expect(st.cart.length, 1);
    expect(st.cart.first.qtyPieces, 12);
    expect(st.lastAddedCartProductId, '1');
    expect(_nameText('Chocolate Sauce'), findsOneWidget);
    expect(_nameColor(tester, 'Chocolate Sauce'), AppColors.brand3);
    expect(_lineColor(tester, 'Chocolate Sauce'), AppColors.newHighlight);

    // 2 second ke baad highlight apne aap khatam (2000 + fade 600ms).
    await tester.pump(const Duration(milliseconds: 2000));
    await tester.pump(const Duration(milliseconds: 600));
    expect(st.lastAddedCartProductId, isNull);
    expect(_nameColor(tester, 'Chocolate Sauce'), isNot(AppColors.brand3));
    expect(_lineColor(tester, 'Chocolate Sauce'),
        isNot(AppColors.newHighlight));

    final err = tester.takeException();
    expect(err, isNull);
  });

  testWidgets('re-adding the same product re-highlights and restarts the timer',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final st = _stateWithSauce();
    await _pumpScan(tester, st);

    await _addByManualBarcode(tester, st, 'NA000001');
    expect(_lineColor(tester, 'Chocolate Sauce'), AppColors.newHighlight);

    // Pehle add ke ~1.4 second baad highlight abhi bhi on hai.
    await tester.pump(const Duration(milliseconds: 600));
    expect(_lineColor(tester, 'Chocolate Sauce'), AppColors.newHighlight);

    // Dobara add: qty barhi aur timer dobara shuru hua.
    await _addByManualBarcode(tester, st, 'NA000001');
    expect(st.cart.first.qtyPieces, 24);
    expect(_lineColor(tester, 'Chocolate Sauce'), AppColors.newHighlight);

    // Dobara add ke ~1.6 second baad bhi highlight on — pehle add ka
    // 2-second timer kab ka guzar chuka hota, is liye ye restart ka saboot hai.
    await tester.pump(const Duration(milliseconds: 1000));
    expect(_lineColor(tester, 'Chocolate Sauce'), AppColors.newHighlight);

    // Dobara add ke 2 second poore — ab khatam.
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pump(const Duration(milliseconds: 600));
    expect(st.lastAddedCartProductId, isNull);
    expect(_lineColor(tester, 'Chocolate Sauce'),
        isNot(AppColors.newHighlight));

    final err = tester.takeException();
    expect(err, isNull);
  });

  testWidgets('unknown barcode adds nothing and highlights nothing',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final st = _stateWithSauce();
    await _pumpScan(tester, st);

    await _addByManualBarcode(tester, st, 'NOPE123');

    expect(st.cart, isEmpty);
    expect(st.lastAddedCartProductId, isNull);
    expect(find.text('Chocolate Sauce'), findsNothing);

    final err = tester.takeException();
    expect(err, isNull);
  });
}
