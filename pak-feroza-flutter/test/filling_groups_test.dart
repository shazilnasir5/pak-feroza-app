import 'package:flutter_test/flutter_test.dart';
import 'package:na_traders/models.dart';
import 'package:na_traders/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Fillings grouping: ONE card per flavour (5 kg bucket + 900 gm bottle),
/// packaging selector switches the variant. Each variant keeps its OWN
/// stock, price, cost and barcode — grouping is display-only.

/// The old 17-product seed, built in code now that the seed asset is
/// empty (zero start — Pak Feroza). Same shapes as the old asset.
List<Product> _seed17() {
  const flavours = [
    'Black Currant',
    'Blueberry',
    'Pineapple',
    'Red Cherry',
    'Strawberry',
    'Black Cherry',
  ];
  return [
    for (final name in ['Chocolate Sauce', 'Strawberry Sauce', 'Caramel Sauce'])
      Product(
          id: 's-$name',
          name: name,
          category: 'Sauce',
          unit: 'piece',
          perCarton: 12,
          detail: '1300 ml bottle'),
    Product(id: 'gc', name: 'Glazed Cherry', category: '', unit: 'kg', perCarton: 0),
    Product(id: 'kh', name: 'Khasta', category: '', unit: 'kg', perCarton: 0),
    for (final f in flavours)
      Product(
          id: 'f5-$f',
          name: '$f Filling',
          category: 'Filling',
          unit: 'piece',
          perCarton: 2,
          detail: '5 kg bucket (2 per carton)'),
    for (final f in flavours)
      Product(
          id: 'f9-$f',
          name: '$f Filling (900 gm)',
          category: 'Filling',
          unit: 'piece',
          perCarton: 12,
          detail: '900 gm bottle (12 per carton)'),
  ];
}

Product _filling5kg() => Product(
      id: '8',
      name: 'Strawberry Filling',
      category: 'Filling',
      unit: 'piece',
      perCarton: 2,
      detail: '5 kg bucket (2 per carton)',
      price: 2000,
      cost: 1500,
      barcode: 'NA000008',
    )..totalPieces = 10; // 5 carton = 10 buckets

Product _filling900() => Product(
      id: '16',
      name: 'Strawberry Filling (900 gm)',
      category: 'Filling',
      unit: 'piece',
      perCarton: 12,
      detail: '900 gm bottle (12 per carton)',
      price: 500,
      cost: 350,
      barcode: 'NA000016',
    )..totalPieces = 24; // 2 carton = 24 bottles

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
  });

  test('(a) 6 filling flavours show as 6 grouped cards, not 12', () async {
    final seedDb = _seed17();
    expect(seedDb.length, 17);
    final rows = groupProductRows(seedDb);
    // 3 sauces + Glazed Cherry + Khasta + 6 filling groups = 11 rows.
    expect(rows.length, 11);
    final groups = rows.where((r) => r.hasBothVariants).toList();
    expect(groups.length, 6);
    expect(
        groups.map((r) => r.flavour).toSet(),
        {
          'Black Currant Filling',
          'Blueberry Filling',
          'Pineapple Filling',
          'Red Cherry Filling',
          'Strawberry Filling',
          'Black Cherry Filling',
        });
    // Sauces / Glazed Cherry / Khasta stay single rows.
    expect(rows.where((r) => !r.isFillingGroup).length, 5);
  });

  test('(a2) flavour detection + plain-words unit labels', () {
    final p5 = _filling5kg();
    final p900 = _filling900();
    expect(p5.isFilling, true);
    expect(p5.is900gmVariant, false);
    expect(p900.is900gmVariant, true);
    expect(p5.flavourName, 'Strawberry Filling');
    expect(p900.flavourName, 'Strawberry Filling');
    expect(p5.bigUnitLabel, 'Carton 2 x 5 kg');
    expect(p900.bigUnitLabel, 'Carton 12 x 900 gm');
    expect(p5.smallUnitLabel, '5 kg bucket');
    expect(p900.smallUnitLabel, '900 gm bottle');
    // Sauce labels unchanged.
    final sauce = Product(id: '1', name: 'Chocolate Sauce', category: 'Sauce', perCarton: 12);
    expect(sauce.bigUnitLabel, 'Carton');
    expect(sauce.smallUnitLabel, 'Bottle');
  });

  test('(a3) packaging selector switches the shown variant', () {
    final st = AppState();
    st.db.products.addAll([_filling5kg(), _filling900()]);
    final row = groupProductRows(st.db.products).single;
    expect(row.hasBothVariants, true);
    // Default: 5 kg.
    expect(st.is900Selected(row.flavour), false);
    expect(st.selectedVariant(row).id, '8');
    st.setFillingVariant(row.flavour, true);
    expect(st.selectedVariant(row).id, '16');
    st.setFillingVariant(row.flavour, false);
    expect(st.selectedVariant(row).id, '8');
  });

  test('(a4) lone variant (no pair) shows as a single row, no selector', () {
    final rows = groupProductRows([_filling5kg()]);
    expect(rows.length, 1);
    expect(rows.single.hasBothVariants, false);
    expect(rows.single.primary.id, '8');
    final rows900 = groupProductRows([_filling900()]);
    expect(rows900.length, 1);
    expect(rows900.single.hasBothVariants, false);
    expect(rows900.single.primary.id, '16');
  });

  test('(b) stock-in 1 carton on 5 kg adds 2 buckets, 900 gm untouched (and vice versa)', () async {
    final st = AppState();
    final p5 = _filling5kg();
    final p900 = _filling900();
    st.db.products.addAll([p5, p900]);
    await st.adjustStock(p5, 1, 0, 'test');
    expect(p5.totalPieces, 12);
    expect(p900.totalPieces, 24);
    await st.adjustStock(p900, 1, 0, 'test');
    expect(p900.totalPieces, 36);
    expect(p5.totalPieces, 12);
  });

  test('(c) one bill, 1 carton 5 kg + 1 carton 900 gm: two lines, correct totals + stock + profit', () {
    final st = AppState();
    final p5 = _filling5kg();
    final p900 = _filling900();
    st.db.products.addAll([p5, p900]);
    st.addToCart(p5, 2, asBig: true); // 1 carton = 2 buckets
    st.addToCart(p900, 12, asBig: true); // 1 carton = 12 bottles
    expect(st.cart.length, 2);
    expect(st.cart.map((c) => c.productId).toSet(), {'8', '16'});
    // Subtotal: 2 × 2000 + 12 × 500 = 10,000.
    expect(st.cartTotals().sub, 10000);
    st.custNameCtrl.text = 'Test Customer';
    st.paidNowCtrl.text = '10000';
    final sale = st.saveDoc();
    expect(sale, isNotNull);
    expect(sale!.items.length, 2);
    expect(sale.total, 10000);
    // Per-variant stock deduction.
    expect(p5.totalPieces, 8);
    expect(p900.totalPieces, 12);
    // Profit: 2 × (2000 − 1500) + 12 × (500 − 350) = 1000 + 1800 = 2800.
    expect(st.homeStats().todayProfitRealised, 2800);
  });

  test('(d) scanning a 900 gm barcode adds the 900 gm variant', () {
    final st = AppState();
    st.db.products.addAll([_filling5kg(), _filling900()]);
    st.handleCode('NA000016');
    expect(st.cart.length, 1);
    expect(st.cart.first.productId, '16');
    expect(st.cart.first.qtyPieces, 12); // 1 carton = 12 bottles
    expect(st.cart.first.useBig, true);
    st.handleCode('NA000008');
    expect(st.cart.length, 2);
    expect(st.cart.last.productId, '8');
    expect(st.cart.last.qtyPieces, 2); // 1 carton = 2 buckets
  });

  test('(e) migration + grouping: 11 products -> 17, 11 rows, idempotent', () async {
    final st = AppState();
    final seed = _seed17();
    st.db.products.addAll(seed.where((p) => !p.name.contains('900 gm')));
    expect(st.db.products.length, 11);
    await st.migrateSeedProducts(seed);
    expect(st.db.products.length, 17);
    expect(groupProductRows(st.db.products).length, 11);
    expect(groupProductRows(st.db.products).where((r) => r.hasBothVariants).length, 6);
    await st.migrateSeedProducts(seed);
    expect(st.db.products.length, 17);
    expect(groupProductRows(st.db.products).length, 11);
  });
}
