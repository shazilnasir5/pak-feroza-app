import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_traders/csv_export.dart';
import 'package:na_traders/helpers.dart';
import 'package:na_traders/models.dart';
import 'package:na_traders/store.dart';
import 'package:na_traders/xlsx.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pak Feroza rebrand: zero start, multi-packaging variants, PF barcodes,
/// price tiers, phone auto-link, credit limit, delivery status, returns,
/// Clear All Data, CSV + XLSX ledger export.

Product _product(String id, String name,
        {double price = 1000, double cost = 600, double wsPrice = 0, int stock = 10}) =>
    Product(id: id, name: name, category: 'Filling', unit: 'piece', perCarton: 2, price: price, cost: cost, wsPrice: wsPrice)
      ..totalPieces = stock;

/// Cart mein `qty` pieces daalo aur bill save karo (naam + paid set karke).
Sale? _saveBill(AppState st, String name, String phone, String paid) {
  st.custNameCtrl.text = name;
  st.custPhoneCtrl.text = phone;
  st.paidNowCtrl.text = paid;
  return st.saveDoc();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
  });

  test('zero start: seed asset loads 0 products', () async {
    final data = await rootBundle.loadString('assets/na-traders-backup.json');
    final db = AppDb.normalizeImport(jsonDecode(data) as Map<String, dynamic>);
    expect(db.products.length, 0);
    expect(db.sales.length, 0);
    expect(db.customers.length, 0);
  });

  test('Product.fromJson accepts salePrice/purchasePrice aliases (seed-price quirk)', () {
    final p = Product.fromJson({
      'id': 'x',
      'name': 'Test Sauce',
      'salePrice': 1250,
      'purchasePrice': 900,
    });
    expect(p.price, 1250);
    expect(p.cost, 900);
    final p2 = Product.fromJson({'id': 'y', 'name': 'Test 2', 'price': 500, 'cost': 300});
    expect(p2.price, 500);
    expect(p2.cost, 300);
  });

  test('multi-packaging: one flavour, 3 variants, groupId + baseName + packagingShort', () {
    final base = Product(id: 'b1', name: 'Strawberry Filling', packaging: '5 kg bucket', groupId: 'g1');
    final v2 = Product(id: 'b2', name: 'Strawberry Filling (900 gm)', packaging: '900 gm bottle', groupId: 'g1');
    final v3 = Product(
        id: 'b3',
        name: 'Strawberry Filling (Carton)',
        packaging: 'Carton of 2x 5 kg buckets',
        groupId: 'g1');
    final rows = groupProductRows([base, v2, v3]);
    expect(rows.length, 1);
    expect(rows.single.variants.length, 3);
    expect(rows.single.hasMultipleVariants, true);
    expect(rows.single.flavour, 'Strawberry Filling');
    expect(base.baseName, 'Strawberry Filling');
    expect(v2.baseName, 'Strawberry Filling');
    expect(base.packagingShort, '5 kg');
    expect(v2.packagingShort, '900 gm');
    expect(rows.single.groupKey, 'g1');
  });

  test('addPackagingVariant links a second packaging to an existing flavour', () async {
    final st = AppState();
    final base = _product('a', 'Strawberry Filling');
    base.packaging = '5 kg bucket';
    st.db.products.add(base);
    final variant = _product('b', 'Strawberry Filling (900 gm)');
    variant.packaging = '900 gm bottle';
    await st.addPackagingVariant(base, variant);
    expect(st.db.products.length, 2);
    expect(base.groupId.isNotEmpty, true);
    expect(variant.groupId, base.groupId);
    final rows = groupProductRows(st.db.products);
    expect(rows.length, 1);
    expect(rows.single.variants.length, 2);
  });

  test('normalizePhone: 0327, +92, 92 sab ek hi number', () {
    expect(normalizePhone('0327-5753676'), '3275753676');
    expect(normalizePhone('+92 327 5753676'), '3275753676');
    expect(normalizePhone('923275753676'), '3275753676');
    expect(normalizePhone('03275753676'), '3275753676');
  });

  test('nextBarcode uses the PF prefix (no NA trace)', () {
    final st = AppState();
    expect(st.nextBarcode(), startsWith('PF'));
    expect(st.nextBarcode(), isNot(contains('NA')));
  });

  test('priceFor: override > wholesale > retail', () {
    final st = AppState();
    final p = _product('p1', 'Test', price: 1000, wsPrice: 800);
    expect(st.priceFor(p), 1000); // retail default
    st.rateTier = 'wholesale';
    expect(st.priceFor(p), 800);
    expect(st.priceFor(p, override: 900), 900);
    st.rateTier = 'retail';
    expect(st.priceFor(p, override: 900), 900);
    final noWs = _product('p2', 'No WS', price: 500, wsPrice: 0);
    st.rateTier = 'wholesale';
    expect(st.priceFor(noWs), 500); // no wholesale rate -> retail price
  });

  test('credit limit: baqaya limit se zyada ho to bill save nahi hota', () {
    final st = AppState();
    final p = _product('p1', 'Test Product', price: 2000, stock: 10);
    st.db.products.add(p);
    expect(st.addCustomer('Ali', '0327-1111111', 0, creditLimit: 1000), isNull);
    st.addToCart(p, 1);
    // Baqaya 2000 > limit 1000 -> blocked.
    expect(_saveBill(st, 'Ali', '0327-1111111', '0'), isNull);
    expect(st.db.sales.length, 0);
    // 1500 de do: baqaya 500 <= 1000 -> save ho jata hai.
    expect(_saveBill(st, 'Ali', '0327-1111111', '1500'), isNotNull);
    expect(st.db.sales.length, 1);
  });

  test('khata auto-link: same phone, different name -> ek hi customer, purana naam', () {
    final st = AppState();
    final p = _product('p1', 'Test Product', price: 1000, stock: 10);
    st.db.products.add(p);
    expect(st.addCustomer('Ali', '0327-1111111', 0), isNull);
    st.addToCart(p, 1);
    final sale = _saveBill(st, 'Ali Khan', '+92 327 1111111', '0');
    expect(sale, isNotNull);
    expect(sale!.customerName, 'Ali'); // bill name = khata name
    expect(st.db.customers.length, 1);
    expect(st.db.customers.single.name, 'Ali');
    expect(st.db.customers.single.balance, 1000);
  });

  test('delivery: default pending, toggle se delivered/pending', () async {
    final st = AppState();
    final p = _product('p1', 'Test Product', price: 1000, stock: 10);
    st.db.products.add(p);
    st.addToCart(p, 1);
    final sale = _saveBill(st, 'Test Customer', '0327-1111111', '1000');
    expect(sale, isNotNull);
    expect(sale!.delivery, 'pending');
    await st.toggleDelivery(sale);
    expect(sale.delivery, 'delivered');
    await st.toggleDelivery(sale);
    expect(sale.delivery, 'pending');
  });

  test('returnSaleItems: stock wapas, total + khata theek; zyada return blocked', () {
    final st = AppState();
    final p = _product('p1', 'Test Product', price: 1000, cost: 600, stock: 10);
    st.db.products.add(p);
    st.addToCart(p, 4);
    final sale = _saveBill(st, 'Test Customer', '0327-1111111', '0');
    expect(sale, isNotNull);
    expect(sale!.total, 4000);
    expect(p.totalPieces, 6);
    // 1 piece wapas.
    expect(st.returnSaleItems(sale, {p.id: 1}), isNull);
    expect(p.totalPieces, 7);
    expect(sale.total, 3000);
    expect(sale.items.single.qtyPieces, 3);
    expect(st.db.customers.single.balance, 3000);
    // 5 wapas maango jab sirf 3 bache hon -> blocked.
    expect(st.returnSaleItems(sale, {p.id: 5}), isNotNull);
    expect(p.totalPieces, 7);
    expect(sale.total, 3000);
  });

  test('clearAllData: products, sales, customers sab saaf; wizard dobara', () async {
    final st = AppState();
    final p = _product('p1', 'Test Product', price: 1000, stock: 10);
    st.db.products.add(p);
    st.addToCart(p, 1);
    expect(_saveBill(st, 'Test Customer', '0327-1111111', '1000'), isNotNull);
    expect(st.db.products.length, 1);
    expect(st.db.sales.length, 1);
    expect(st.db.customers.length, 1);
    await st.clearAllData();
    expect(st.db.products.isEmpty, true);
    expect(st.db.sales.isEmpty, true);
    expect(st.db.customers.isEmpty, true);
    expect(st.needsSetup, true);
  });

  test('CSV export/import round-trip', () async {
    const csv = 'name,detail,category,unit,percarton,price,cost,wsprice,barcode,packaging\n'
        'Test Sauce,1300 ml bottle,Sauce,piece,12,1250,900,1100,PF000001,1300 ml bottle\n'
        'Test Filling,5 kg bucket,Filling,piece,2,2000,1500,0,,5 kg bucket\n'
        ',missing name,,,,,,,,\n';
    final parsed = parseProductsCsv(csv);
    expect(parsed.products.length, 2);
    expect(parsed.errors.length, 1);
    expect(parsed.products.first.price, 1250);
    expect(parsed.products.first.wsPrice, 1100);
    expect(parsed.products.last.packaging, '5 kg bucket');

    final st = AppState();
    final res = await st.importProductsCsv(csv);
    expect(res.added, 2);
    expect(res.errors.length, 1);
    expect(st.db.products.length, 2);
    // Export mein products section + naam dono hon.
    final out = buildFullCsv(st.db);
    expect(out, contains('PRODUCTS'));
    expect(out, contains('Test Sauce'));
    expect(out, contains('Test Filling'));
  });

  test('XLSX ledger: PK bytes, Ledger + customer + bill no + running balance + summary', () {
    final st = AppState();
    final p = _product('p1', 'Test Product', price: 1000, stock: 10);
    st.db.products.add(p);
    st.addToCart(p, 2);
    final sale = _saveBill(st, 'Xlsx Customer', '0327-2222222', '500');
    expect(sale, isNotNull);
    final c = st.db.customers.single;
    final bytes = buildLedgerXlsx(c, st.db.sales, st.db.profile);
    expect(bytes.length, greaterThan(100));
    expect(bytes[0], 0x50); // 'P'
    expect(bytes[1], 0x4B); // 'K'
    final text = String.fromCharCodes(bytes);
    expect(text, contains('Ledger'));
    expect(text, contains('Xlsx Customer'));
    // Build #11 change #11: columns Date|Description|Quantity|
    // Price per KG|Amount|Balance — bill number / Opening Balance
    // nahi; Description mein product ka naam aata hai.
    expect(text, contains('Price per KG'));
    expect(text, contains('Test Product'));
    expect(text, contains('Summary'));
    expect(text, contains('Balance Due'));
    expect(text.contains('Opening Balance'), isFalse);
  });
}
