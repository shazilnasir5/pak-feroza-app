import 'package:flutter_test/flutter_test.dart';
import 'package:na_traders/models.dart';
import 'package:na_traders/store.dart';
import 'package:na_traders/helpers.dart';

Product mk({required String name, String category = '', String unit = 'pc', int perCarton = 1, String detail = ''}) =>
    Product(id: 't', name: name, category: category, unit: unit, perCarton: perCarton, detail: detail);

void main() {
  test('sauce: carton 12 bottles', () {
    final p = mk(name: 'Chocolate Sauce', category: 'Sauce', unit: 'piece', perCarton: 12, detail: '1300 ml bottle');
    expect(p.bigUnitName, 'Carton');
    expect(p.bigUnitSize, 12);
    expect(p.hasBigUnit, true);
    expect(p.stockTextFor(60), '5 carton');
    expect(p.stockTextFor(63), '5 carton + 3 bottles');
    expect(p.stockTextFor(7), '7 bottles');
    expect(p.smallQtyText(13), '13 bottles');
    expect(p.qtyTextFor(13, true), '1 carton + 1 bottle');
    expect(p.qtyTextFor(12, true), '1 carton');
    expect(p.oneBigUnitText, '12 bottles');
    expect(p.smallLabel, 'Bottles');
    p.totalPieces = 63;
    expect(p.cartons, 5);
    expect(p.pieces, 3);
    expect(p.totalPieces, 63);
  });

  test('filling: carton 2 buckets', () {
    final p = mk(name: 'Pineapple Filling', category: 'Filling', unit: 'piece', perCarton: 2, detail: '5 kg bucket (2 per carton)');
    expect(p.bigUnitName, 'Carton');
    expect(p.bigUnitSize, 2);
    expect(p.stockTextFor(5), '2 carton + 1 bucket');
    expect(p.qtyTextFor(5, true), '2 carton + 1 bucket');
    expect(p.oneBigUnitText, '2 buckets');
    expect(p.smallLabel, 'Buckets');
  });

  test('glazed cherry: bucket 16 kg even with perCarton 0', () {
    final p = mk(name: 'Glazed Cherry', category: '', unit: 'kg', perCarton: 0);
    expect(p.bigUnitName, 'Bucket');
    expect(p.bigUnitSize, 16);
    expect(p.hasBigUnit, true);
    expect(p.stockTextFor(48), '3 bucket');
    expect(p.stockTextFor(50), '3 bucket + 2 kg');
    expect(p.smallQtyText(45), '45 kg');
    expect(p.qtyTextFor(50, true), '3 bucket + 2 kg');
    expect(p.qtyTextFor(5, true), '5 kg');
    expect(p.oneBigUnitText, '16 kg');
    expect(p.smallLabel, 'Kg');
    p.totalPieces = 48;
    expect(p.cartons, 3);
    expect(p.pieces, 0);
    expect(p.totalPieces, 48);
  });

  test('khasta: kg only, no big unit', () {
    final p = mk(name: 'Khasta', category: '', unit: 'kg', perCarton: 0);
    expect(p.bigUnitName, isNull);
    expect(p.bigUnitSize, 0);
    expect(p.hasBigUnit, false);
    expect(p.stockTextFor(45), '45 kg');
    expect(p.qtyTextFor(45, true), '45 kg');
    p.totalPieces = 45;
    expect(p.cartons, 0);
    expect(p.pieces, 45);
  });

  test('profit split: paid vs pending', () {
    // Gross per sale is 2500 (10 x (1250 - 1000)).
    final st = AppState();
    st.db.sales.add(_sale(id: 'a', total: 12500, paid: 12500)); // fully paid
    st.db.sales.add(_sale(id: 'b', total: 12500, paid: 6250)); // half paid
    st.db.sales.add(_sale(id: 'c', total: 12500, paid: 0)); // unpaid
    st.db.sales.add(_sale(id: 'd', total: 12500, paid: 0, type: 'quotation')); // excluded
    final r = st.reportFor(monthStr(DateTime.now()));
    expect(r.gross, 7500);
    expect(r.grossRealised, 2500 + 1250);
    expect(r.grossPending, 1250 + 2500);
    expect(r.netRealised, 3750); // no expenses
    expect(r.due, 6250 + 12500);
    final h = st.homeStats();
    expect(h.todaySale, 37500);
    expect(h.todayCash, 12500 + 6250);
    expect(h.todayCredit, 6250 + 12500);
    expect(h.monthProfitRealised, 3750);
    expect(h.monthProfitPending, 3750);
  });

  test('(a) todayMoneyIn: bills paid today + khata payments today', () {
    final st = AppState();
    // Aaj ka bill: 10,000 ka saaman (8 bottles), 5,000 paid.
    st.db.sales.add(_billSale(id: 'a', total: 10000, paid: 5000));
    final c = Customer(id: 'c1', name: 'Madina Bakery', entries: [
      LedgerEntry(id: 'e1', date: todayStr(), type: 'payment', amount: 3000, note: 'purana bill'),
      LedgerEntry(id: 'e2', date: _daysAgo(1), type: 'payment', amount: 9999, note: 'kal ki payment'),
    ]);
    st.db.customers.add(c);
    final h = st.homeStats();
    expect(h.todayMoneyInBills, 5000);
    expect(h.todayMoneyInKhata, 3000);
    expect(h.todayMoneyIn, 8000);
  });

  test('(b) khata payment does not move realised profit', () {
    final st = AppState();
    st.db.sales.add(_billSale(id: 'a', total: 10000, paid: 5000));
    final before = st.homeStats();
    // Gross = 8 x (1250 - 1000) = 2000; half paid -> realised 1000.
    expect(before.todayProfitRealised, 1000);
    expect(before.monthProfitRealised, 1000);
    expect(before.todayProfitPending, 1000);
    final c = Customer(id: 'c1', name: 'Madina Bakery', entries: [
      LedgerEntry(id: 'e1', date: todayStr(), type: 'payment', amount: 3000),
    ]);
    st.db.customers.add(c);
    final after = st.homeStats();
    expect(after.todayProfitRealised, 1000);
    expect(after.monthProfitRealised, 1000);
    expect(after.todayProfitPending, 1000);
    // Cash went up by the payment, profit did not.
    expect(after.todayMoneyIn, 8000);
  });

  test('(c) noCost warning: cost 0 item flags today + month', () {
    final st = AppState();
    st.db.sales.add(_billSale(id: 'a', total: 10000, paid: 10000, cost: 0));
    final h = st.homeStats();
    expect(h.todayNoCost, true);
    expect(h.monthNoCost, true);
    final st2 = AppState();
    st2.db.sales.add(_billSale(id: 'a', total: 10000, paid: 10000, cost: 1000));
    final h2 = st2.homeStats();
    expect(h2.todayNoCost, false);
    expect(h2.monthNoCost, false);
  });

  test('fix5 (a): bill discount reduces profit', () {
    final st = AppState();
    // 4 bottles: margin 4 x 250 = 1000, discount 200 -> gross 800.
    // Total 4800 (5000 - 200), paid 2400 (half) -> realised 400, pending 400.
    st.db.sales.add(Sale(
      id: 'a',
      number: 'BILL-a',
      type: 'bill',
      date: todayStr(),
      items: [SaleItem(productId: '1', name: 'Chocolate Sauce', qtyPieces: 4, price: 1250, cost: 1000)],
      total: 4800,
      paid: 2400,
      costTotal: 4000,
      discount: 200,
    ));
    final h = st.homeStats();
    expect(h.todayProfitRealised, 400);
    expect(h.todayProfitPending, 400);
    final r = st.reportFor(monthStr(DateTime.now()));
    expect(r.gross, 800);
    expect(r.grossRealised, 400);
    expect(r.grossPending, 400);
  });

  test('fix5 (b): discount 0 leaves profit unchanged', () {
    final st = AppState();
    st.db.sales.add(Sale(
      id: 'a',
      number: 'BILL-a',
      type: 'bill',
      date: todayStr(),
      items: [SaleItem(productId: '1', name: 'Chocolate Sauce', qtyPieces: 4, price: 1250, cost: 1000)],
      total: 5000,
      paid: 2500,
      costTotal: 4000,
      discount: 0,
    ));
    final h = st.homeStats();
    expect(h.todayProfitRealised, 500);
    expect(h.todayProfitPending, 500);
  });

  test('fix5 (c): per-product day breakdown sums to day totals', () {
    final st = AppState();
    // Sale A: Chocolate 4 x 1250 (margin 1000), discount 200, fully paid.
    st.db.sales.add(Sale(
      id: 'a',
      number: 'BILL-a',
      type: 'bill',
      date: todayStr(),
      items: [SaleItem(productId: '1', name: 'Chocolate Sauce', qtyPieces: 4, price: 1250, cost: 1000)],
      total: 4800,
      paid: 4800,
      costTotal: 4000,
      discount: 200,
    ));
    // Sale B: Pineapple 2 x 2000 (margin 1000), no discount, half paid.
    st.db.sales.add(Sale(
      id: 'b',
      number: 'BILL-b',
      type: 'bill',
      date: todayStr(),
      items: [SaleItem(productId: '2', name: 'Pineapple Filling', qtyPieces: 2, price: 2000, cost: 1500)],
      total: 4000,
      paid: 2000,
      costTotal: 3000,
      discount: 0,
    ));
    final rows = st.perProductForDay(todayStr());
    expect(rows.length, 2);
    final choc = rows.firstWhere((r) => r['name'] == 'Chocolate Sauce');
    expect(choc['qty'], 4);
    expect(choc['rev'], 5000);
    expect(choc['cost'], 4000);
    expect(choc['gross'], 800);
    expect(choc['realised'], 800);
    expect(choc['pending'], 0);
    final pine = rows.firstWhere((r) => r['name'] == 'Pineapple Filling');
    expect(pine['qty'], 2);
    expect(pine['rev'], 4000);
    expect(pine['cost'], 3000);
    expect(pine['gross'], 1000);
    expect(pine['realised'], 500);
    expect(pine['pending'], 500);
    // Rows sum exactly to the day card totals.
    final gross = rows.fold<double>(0, (t, r) => t + (r['gross'] as double));
    final realised = rows.fold<double>(0, (t, r) => t + (r['realised'] as double));
    final pending = rows.fold<double>(0, (t, r) => t + (r['pending'] as double));
    final h = st.homeStats();
    expect(gross, h.todayProfitRealised + h.todayProfitPending);
    expect(realised, h.todayProfitRealised);
    expect(pending, h.todayProfitPending);
  });

  test('fix5 (c2): discount allocated pro-rata across items in one sale', () {
    final st = AppState();
    // Sub 6500 (Choc 2500 + Pine 4000), discount 650 (10%), fully paid.
    st.db.sales.add(Sale(
      id: 'a',
      number: 'BILL-a',
      type: 'bill',
      date: todayStr(),
      items: [
        SaleItem(productId: '1', name: 'Chocolate Sauce', qtyPieces: 2, price: 1250, cost: 1000),
        SaleItem(productId: '2', name: 'Pineapple Filling', qtyPieces: 2, price: 2000, cost: 1500),
      ],
      total: 5850,
      paid: 5850,
      costTotal: 5000,
      discount: 650,
    ));
    final rows = st.perProductForDay(todayStr());
    final choc = rows.firstWhere((r) => r['name'] == 'Chocolate Sauce');
    final pine = rows.firstWhere((r) => r['name'] == 'Pineapple Filling');
    expect(choc['gross'], 250); // 500 - 250 allocated
    expect(pine['gross'], 600); // 1000 - 400 allocated
    expect(choc['realised'], 250);
    expect(pine['realised'], 600);
    expect(st.homeStats().todayProfitRealised, 850);
  });

  test('fix5 (d): quotation excluded from the day breakdown', () {
    final st = AppState();
    st.db.sales.add(Sale(
      id: 'q',
      number: 'QTN-q',
      type: 'quotation',
      date: todayStr(),
      items: [SaleItem(productId: '1', name: 'Chocolate Sauce', qtyPieces: 10, price: 1250, cost: 1000)],
      total: 12500,
      paid: 0,
      costTotal: 10000,
      discount: 0,
    ));
    expect(st.perProductForDay(todayStr()), isEmpty);
    expect(st.homeStats().todayProfitRealised, 0);
    expect(st.homeStats().todayProfitPending, 0);
  });

  test('fix6: running total profit (Kul munafa) accumulates day by day', () {
    final st = AppState();
    // Day 1: gross 10,000 (40 bottles x 250), fully paid.
    st.db.sales.add(Sale(
      id: 'd1',
      number: 'BILL-d1',
      type: 'bill',
      date: _daysAgo(1),
      items: [SaleItem(productId: '1', name: 'Chocolate Sauce', qtyPieces: 40, price: 1250, cost: 1000)],
      total: 50000,
      paid: 50000,
      costTotal: 40000,
      discount: 0,
    ));
    // Day 2: gross 10,000, fully unpaid.
    st.db.sales.add(Sale(
      id: 'd2',
      number: 'BILL-d2',
      type: 'bill',
      date: todayStr(),
      items: [SaleItem(productId: '1', name: 'Chocolate Sauce', qtyPieces: 40, price: 1250, cost: 1000)],
      total: 50000,
      paid: 0,
      costTotal: 40000,
      discount: 0,
    ));
    final o = st.overallTotals();
    expect(o.profitRealised, 10000);
    expect(o.profitPending, 10000);
    expect(o.profitRealised + o.profitPending, 20000);
  });

  test('fix6: discounted sale contributes discounted profit to the running total', () {
    final st = AppState();
    st.db.sales.add(Sale(
      id: 'a',
      number: 'BILL-a',
      type: 'bill',
      date: todayStr(),
      items: [SaleItem(productId: '1', name: 'Chocolate Sauce', qtyPieces: 4, price: 1250, cost: 1000)],
      total: 4800,
      paid: 4800,
      costTotal: 4000,
      discount: 200,
    ));
    final o = st.overallTotals();
    expect(o.profitRealised, 800); // 1000 margin - 200 discount, not 1000
    expect(o.profitPending, 0);
  });
}

/// Aaj ka bill: `total` ki sale, 1250/bottle, cost `cost` per bottle.
Sale _billSale({required String id, required double total, required double paid, double cost = 1000, String? date}) {
  final qty = (total / 1250).round();
  return Sale(
    id: id,
    number: 'BILL-$id',
    type: 'bill',
    date: date ?? todayStr(),
    items: [SaleItem(productId: '1', name: 'Chocolate Sauce', qtyPieces: qty, price: 1250, cost: cost)],
    total: total,
    paid: paid,
    costTotal: qty * cost,
  );
}

String _daysAgo(int n) {
  final d = DateTime.now().subtract(Duration(days: n));
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

Sale _sale({required String id, required double total, required double paid, String type = 'bill', String? date}) {
  // 10 bottles @ 1250, cost 1000 -> gross 2500, total 12500.
  return Sale(
    id: id,
    number: 'BILL-$id',
    type: type,
    date: date ?? todayStr(),
    items: [SaleItem(productId: '1', name: 'Chocolate Sauce', qtyPieces: 10, price: 1250, cost: 1000)],
    total: total,
    paid: paid,
    costTotal: 10000,
  );
}


