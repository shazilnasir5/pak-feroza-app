import 'package:flutter_test/flutter_test.dart';
import 'package:na_traders/models.dart';
import 'package:na_traders/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Products built exactly like his REAL phone data
/// (na-traders-backup.json): sauces have category '' and detail
/// '1300 ml bottle'; fillings have category 'Filling'; Glazed Cherry
/// and Khasta have category ''. Fresh installs look fine because the
/// seed asset has category 'Sauce' — these tests pin the real shapes
/// so the dual-unit derivation can never silently break for them again.
Product _real(String id, String name,
        {String category = '', String unit = 'pc', int perCarton = 1, String detail = ''}) =>
    Product(id: id, name: name, category: category, unit: unit, perCarton: perCarton, detail: detail);

/// The old 17-product seed, built in code with the REAL phone-data
/// shapes (sauces category '', fillings category 'Filling') now that
/// the seed asset is empty (zero start — Pak Feroza).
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
      _real('s-$name', name, unit: 'piece', perCarton: 12, detail: '1300 ml bottle'),
    _real('gc', 'Glazed Cherry', unit: 'kg', perCarton: 0),
    _real('kh', 'Khasta', unit: 'kg', perCarton: 0),
    for (final f in flavours)
      _real('f5-$f', '$f Filling',
          category: 'Filling',
          unit: 'piece',
          perCarton: 2,
          detail: '5 kg bucket (2 per carton); 900 g chhoti packing (carton ~12 pieces, confirm pending)'),
    for (final f in flavours)
      _real('f9-$f', '$f Filling (900 gm)',
          category: 'Filling', unit: 'piece', perCarton: 12, detail: '900 gm bottle (12 per carton)'),
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
  });

  test('real sauce (category empty): Carton 12 bottles', () {
    final p = _real('1', 'Chocolate Sauce', unit: 'piece', perCarton: 12, detail: '1300 ml bottle');
    expect(p.bigUnitName, 'Carton');
    expect(p.bigUnitSize, 12);
    expect(p.hasBigUnit, true);
    expect(p.pieceWord, 'bottle');
    expect(p.smallLabel, 'Bottles');
    expect(p.oneBigUnitText, '12 bottles');
    expect(p.stockTextFor(60), '5 carton');
    expect(p.stockTextFor(63), '5 carton + 3 bottles');
    expect(p.qtyTextFor(13, true), '1 carton + 1 bottle');
    p.totalPieces = 63;
    expect(p.cartons, 5);
    expect(p.pieces, 3);
  });

  test('real caramel + strawberry sauces (category empty): Carton 12', () {
    for (final name in ['Caramel Sauce', 'Strawberry Sauce']) {
      final p = _real('x', name, unit: 'piece', perCarton: 12, detail: '1300 ml bottle');
      expect(p.bigUnitName, 'Carton');
      expect(p.bigUnitSize, 12);
      expect(p.hasBigUnit, true);
    }
  });

  test('real filling (category Filling): Carton 2 buckets', () {
    final p = _real('4', 'Black Currant Filling',
        category: 'Filling',
        unit: 'piece',
        perCarton: 2,
        detail: '5 kg bucket (2 per carton); 900 g chhoti packing (carton ~12 pieces, confirm pending)');
    expect(p.bigUnitName, 'Carton');
    expect(p.bigUnitSize, 2);
    expect(p.hasBigUnit, true);
    expect(p.stockTextFor(5), '2 carton + 1 bucket');
  });

  test('real glazed cherry (category empty): Bucket 16 kg', () {
    final p = _real('2', 'Glazed Cherry', unit: 'kg', perCarton: 0);
    expect(p.bigUnitName, 'Bucket');
    expect(p.bigUnitSize, 16);
    expect(p.hasBigUnit, true);
    expect(p.stockTextFor(48), '3 bucket');
  });

  test('real khasta (category empty): kg only, no big unit', () {
    final p = _real('3', 'Khasta', unit: 'kg', perCarton: 0);
    expect(p.bigUnitName, isNull);
    expect(p.bigUnitSize, 0);
    expect(p.hasBigUnit, false);
    expect(p.stockTextFor(45), '45 kg');
    expect(p.qtyTextFor(45, true), '45 kg');
  });

  test('stock-in math for a category-empty sauce: cartons + bottles', () async {
    final st = AppState();
    final p = _real('1', 'Chocolate Sauce', unit: 'piece', perCarton: 12, detail: '1300 ml bottle');
    st.db.products.add(p);
    await st.adjustStock(p, 1, 0, 'test');
    expect(p.totalPieces, 12);
    expect(p.cartons, 1);
    expect(p.pieces, 0);
    await st.adjustStock(p, 0, 5, 'test');
    expect(p.totalPieces, 17);
    await st.adjustStock(p, 0, 13, 'test');
    // Build #11 change #5: koi overall conversion nahi — 5 + 13 = 18
    // bottles pieces mein hi rehte hain, cartons 1 hi rehta hai.
    expect(p.totalPieces, 30);
    expect(p.cartons, 1);
    expect(p.pieces, 18);
  });

  test('Bill mein adds 1 big unit for a category-empty sauce', () {
    final st = AppState();
    final p = _real('1', 'Chocolate Sauce', unit: 'piece', perCarton: 12, detail: '1300 ml bottle');
    st.db.products.add(p);
    // Same expression the 'Bill mein' button uses (screens_scan.dart
    // ~107-108, store.dart ~363): one big unit, not 1 bottle.
    final addedQty = p.bigUnitSize > 0 ? p.bigUnitSize : 1;
    st.addToCart(p, addedQty, asBig: p.hasBigUnit);
    expect(st.cart.length, 1);
    expect(st.cart.first.qtyPieces, 12);
    expect(st.cart.first.useBig, true);
  });

  test('900 gm filling: Carton 12 bottles, not buckets', () {
    final p = _real('12', 'Pineapple Filling (900 gm)',
        category: 'Filling', unit: 'piece', perCarton: 12, detail: '900 gm bottle (12 per carton)');
    expect(p.bigUnitName, 'Carton');
    expect(p.bigUnitSize, 12);
    expect(p.hasBigUnit, true);
    expect(p.pieceWord, 'bottle');
    expect(p.smallLabel, 'Bottles');
    expect(p.oneBigUnitText, '12 bottles');
    expect(p.stockTextFor(25), '2 carton + 1 bottle');
    expect(p.qtyTextFor(13, true), '1 carton + 1 bottle');
  });

  test('5 kg filling stays bucket — its detail mentions 900 g too', () {
    final p = _real('6', 'Pineapple Filling',
        category: 'Filling',
        unit: 'piece',
        perCarton: 2,
        detail: '5 kg bucket (2 per carton); 900 g chhoti packing (carton ~12 pieces, confirm pending)');
    expect(p.bigUnitName, 'Carton');
    expect(p.bigUnitSize, 2);
    expect(p.hasBigUnit, true);
    expect(p.pieceWord, 'bucket');
    expect(p.smallLabel, 'Buckets');
    expect(p.oneBigUnitText, '2 buckets');
    expect(p.stockTextFor(5), '2 carton + 1 bucket');
  });

  test('migration: real seed asset adds the 6 new 900 gm products', () async {
    final st = AppState();
    final seed = _seed17();
    expect(seed.length, 17);
    // Purana phone jaisa data: pehle 11 products hi (bina 900 gm).
    st.db.products.addAll(seed.where((p) => !p.name.contains('900 gm')));
    expect(st.db.products.length, 11);
    // Ek purane product ki price + stock set karo — migration inhe chhede nahi.
    final choc = st.db.products.firstWhere((p) => p.name == 'Chocolate Sauce');
    choc.price = 1250;
    choc.totalPieces = 60;
    await st.migrateSeedProducts(seed);
    expect(st.db.products.length, 17);
    final p900 = st.db.products.where((p) => p.name.contains('900 gm')).toList();
    expect(p900.length, 6);
    for (final p in p900) {
      expect(p.bigUnitName, 'Carton');
      expect(p.bigUnitSize, 12);
      expect(p.pieceWord, 'bottle');
      expect(p.smallLabel, 'Bottles');
      expect(p.price, 0);
      expect(p.totalPieces, 0);
    }
    expect(choc.price, 1250);
    expect(choc.totalPieces, 60);
    // Dobara chalao — kuch nahi badalta.
    await st.migrateSeedProducts(seed);
    expect(st.db.products.length, 17);
  });
}
