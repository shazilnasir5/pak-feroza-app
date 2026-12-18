import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_traders/models.dart';
import 'package:na_traders/screens_bill.dart';
import 'package:na_traders/store.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Real phone-data shape: category EMPTY, detail '1300 ml bottle'.
/// The cart toggle/stepper/type-in all read hasBigUnit/bigUnitSize/
/// pieceWord, so this file proves the derivation fix reaches the bill
/// cart — not just the model getters.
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

Future<void> _typeQty(WidgetTester tester, String value) async {
  final field = find.descendant(
    of: find.byType(AlertDialog),
    matching: find.byType(TextField),
  );
  await tester.tap(field);
  await tester.pump();
  await tester.enterText(field, value);
  await tester.tap(find.descendant(
    of: find.byType(AlertDialog),
    matching: find.text('Save'),
  ));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('cart line shows Carton/Bottle toggle for a real-data sauce',
      (tester) async {
    final st = _stateWithSauce();
    st.addToCart(st.db.products.first, 13, asBig: true);
    await _pumpScan(tester, st);
    expect(find.text('Carton'), findsWidgets);
    expect(find.text('Bottle'), findsWidgets);
    expect(find.text('1 carton + 1 bottle'), findsOneWidget);
    expect(find.text('1 carton = 12 bottles'), findsOneWidget);
    // Bill cart highlight ka 2-second timer guzar jaye — warna test
    // framework pending Timer par fail karta hai.
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('scan-add adds 1 carton (12 bottles)', (tester) async {
    final st = _stateWithSauce();
    st.handleCode('NA000001');
    expect(st.cart.length, 1);
    expect(st.cart.first.qtyPieces, 12);
    expect(st.cart.first.useBig, true);
    // Bill cart highlight ka 2-second timer guzar jaye — warna test
    // framework pending Timer par fail karta hai.
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('_askQty big mode: type 2 cartons, remainder kept',
      (tester) async {
    final st = _stateWithSauce();
    st.addToCart(st.db.products.first, 13, asBig: true);
    await _pumpScan(tester, st);
    await tester.ensureVisible(find.text('1 carton + 1 bottle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 carton + 1 bottle'));
    await tester.pumpAndSettle();
    expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Save'),
        ),
        findsOneWidget);
    await _typeQty(tester, '2');
    expect(st.cart.first.qtyPieces, 25);
    expect(find.text('2 carton + 1 bottle'), findsOneWidget);
    // Bill cart highlight ka 2-second timer guzar jaye — warna test
    // framework pending Timer par fail karta hai.
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('_askQty small mode: type 5 bottles', (tester) async {
    final st = _stateWithSauce();
    st.addToCart(st.db.products.first, 13, asBig: true);
    await _pumpScan(tester, st);
    // Switch to Bottle mode.
    await tester.ensureVisible(find.text('Bottle').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bottle').first);
    await tester.pumpAndSettle();
    expect(find.text('13 bottles'), findsOneWidget);
    await tester.ensureVisible(find.text('13 bottles'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('13 bottles'));
    await tester.pumpAndSettle();
    await _typeQty(tester, '5');
    expect(st.cart.first.qtyPieces, 5);
    expect(find.text('5 bottles'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3)); // cart highlight timer flush
  });

  testWidgets('_askQty big mode 0 keeps the remainder (0 carton + 1 bottle)',
      (tester) async {
    final st = _stateWithSauce();
    st.addToCart(st.db.products.first, 13, asBig: true);
    await _pumpScan(tester, st);
    await tester.ensureVisible(find.text('1 carton + 1 bottle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 carton + 1 bottle'));
    await tester.pumpAndSettle();
    await _typeQty(tester, '0');
    // 0 carton + remainder 1 bottle = 1 bottle left (dialog keeps remainder).
    expect(st.cart.first.qtyPieces, 1);
    expect(find.text('1 bottle'), findsOneWidget);
    // Bill cart highlight ka 2-second timer guzar jaye — warna test
    // framework pending Timer par fail karta hai.
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('_askQty small mode 0 removes the line', (tester) async {
    final st = _stateWithSauce();
    st.addToCart(st.db.products.first, 13, asBig: true);
    await _pumpScan(tester, st);
    await tester.ensureVisible(find.text('Bottle').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bottle').first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('13 bottles'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('13 bottles'));
    await tester.pumpAndSettle();
    await _typeQty(tester, '0');
    expect(st.cart, isEmpty);
    await tester.pump(const Duration(seconds: 3)); // cart highlight timer flush
  });
}
