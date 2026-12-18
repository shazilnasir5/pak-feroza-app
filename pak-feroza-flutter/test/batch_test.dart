import 'package:flutter_test/flutter_test.dart';
import 'package:na_traders/helpers.dart';
import 'package:na_traders/models.dart';
import 'package:na_traders/pdf_docs.dart';
import 'package:na_traders/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Product _sauce() => Product(
      id: '1',
      name: 'Chocolate Sauce',
      category: 'Sauce',
      unit: 'piece',
      perCarton: 12,
      detail: '1300 ml bottle',
      price: 1250,
      cost: 1000,
    )..totalPieces = 100;

/// Sale with 10 bottles (total 12500, cost 10000, gross 2500) on [date].
Sale _sale(String id, String number, String date, double paid) => Sale(
      id: id,
      number: number,
      type: 'bill',
      date: date,
      customerName: 'Madina Bakery',
      items: [SaleItem(productId: '1', name: 'Chocolate Sauce', qtyPieces: 10, price: 1250, cost: 1000)],
      total: 12500,
      paid: paid,
      costTotal: 10000,
    );

String _dateDaysAgo(int days) {
  final d = DateTime.now().subtract(Duration(days: days));
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
  });

  test('profit split: month + day (Mila hua vs Baqaya)', () {
    final st = AppState();
    st.db.products.add(_sauce());
    // November: one fully paid (gross 2500 realised), one half paid (1250/1250).
    st.db.sales.add(_sale('s1', 'BILL-0001', '2026-11-05', 12500));
    st.db.sales.add(_sale('s2', 'BILL-0002', '2026-11-20', 6250));
    final m = st.profitForMonth('2026-11');
    expect(m.$1, 3750); // realised
    expect(m.$2, 1250); // pending
    expect(m.$3, 25000); // sale
    final d = st.profitForDay('2026-11-05');
    expect(d.$1, 2500);
    expect(d.$2, 0);
    expect(d.$3, 12500);
    // HomeStats with a month param honours that month.
    final hs = st.homeStats(month: '2026-11');
    expect(hs.monthSale, 25000);
    expect(hs.monthProfitRealised, 3750);
    expect(hs.monthProfitPending, 1250);
  });

  test('overall totals: products sold, money in, profit', () {
    final st = AppState();
    st.db.products.add(_sauce());
    st.db.sales.add(_sale('s1', 'BILL-0001', '2026-11-05', 12500));
    st.db.sales.add(_sale('s2', 'BILL-0002', '2026-11-20', 6250));
    st.db.sales.add(_sale('s3', 'BILL-0003', todayStr(), 0));
    final t = st.overallTotals();
    expect(t.productsSold, 30);
    expect(t.revenue, 37500);
    expect(t.moneyIn, 18750);
    expect(t.profitRealised, 3750);
    expect(t.profitPending, 3750);
    expect(t.billsCount, 3);
  });

  test('availableMonths: current month first, past months included', () {
    final st = AppState();
    st.db.sales.add(_sale('s1', 'BILL-0001', '2026-11-05', 12500));
    final months = st.availableMonths();
    expect(months.first, monthStr(DateTime.now()));
    expect(months, contains('2026-11'));
  });

  test('missing bills in khata: attach one + attach all, no duplicates', () {
    final st = AppState();
    st.db.products.add(_sauce());
    final c = Customer(id: 'c1', name: 'Madina Bakery');
    st.db.customers.add(c);
    // One bill already in the khata (entry exists).
    final inSale = _sale('s1', 'BILL-0001', '2026-11-05', 12500)..customerId = 'c1';
    st.db.sales.add(inSale);
    c.entries.add(LedgerEntry(
        id: 'e1', date: '2026-11-05', type: 'udhaar', amount: 0, note: 'Sale BILL-0001', saleId: 's1'));
    // Two bills for the same name but no khata entry yet.
    final m1 = _sale('s2', 'BILL-0002', '2026-11-20', 6250)..customerId = '';
    final m2 = _sale('s3', 'BILL-0003', '2026-11-21', 0)..customerId = '';
    st.db.sales.addAll([m1, m2]);
    final missing = st.missingBillsFor(c);
    expect(missing.length, 2);
    // One-tap attach of a single bill.
    expect(st.attachSaleToCustomer(m1, 'c1'), isNull);
    expect(c.balance, 6250);
    expect(st.missingBillsFor(c).length, 1);
    // Attach-all adds the rest, second call adds nothing.
    expect(st.attachAllMissing(c), 1);
    expect(c.balance, 6250 + 12500);
    expect(st.attachAllMissing(c), 0);
    expect(st.attachSaleToCustomer(m2, 'c1'), isNotNull);
    expect(c.entries.length, 3);
  });

  test('repeat bill: same items + quantities back in the cart', () {
    final st = AppState();
    st.db.products.add(_sauce());
    final sale = _sale('s1', 'BILL-0001', todayStr(), 6250);
    st.repeatBill(sale);
    expect(st.cart.length, 1);
    expect(st.cart.first.qtyPieces, 10);
    expect(st.cart.first.productId, '1');
    expect(st.custNameCtrl.text, 'Madina Bakery');
    expect(st.docType, 'bill');
    // Quotations are not repeated.
    final q = Sale(id: 'q1', number: 'QTN-0001', type: 'quotation', date: todayStr(), items: [
      SaleItem(productId: '1', name: 'Chocolate Sauce', qtyPieces: 5, price: 1250, cost: 1000)
    ]);
    st.repeatBill(q);
    expect(st.cart.length, 1); // unchanged
  });

  test('discount / extra: balance effect', () {
    final st = AppState();
    final c = Customer(id: 'c1', name: 'Madina Bakery');
    st.db.customers.add(c);
    c.entries.add(LedgerEntry(id: 'e1', date: todayStr(), type: 'udhaar', amount: 5000, note: 'Opening baqaya'));
    expect(c.balance, 5000);
    expect(st.addAdjustment(c, true, 1000, 'Eid discount'), isNull);
    expect(c.balance, 4000);
    expect(st.addAdjustment(c, false, 500, 'Delivery charges'), isNull);
    expect(c.balance, 4500);
    expect(st.addAdjustment(c, true, 0, 'x'), isNotNull);
  });

  test('delete cascade with a discount entry: bill record gone, discount stays', () async {
    final st = AppState();
    st.db.products.add(_sauce());
    st.addToCart(st.db.products.first, 10);
    st.custNameCtrl.text = 'Madina Bakery';
    st.paidNowCtrl.text = '6250';
    final sale = st.saveDoc()!;
    final c = st.db.customers.first;
    expect(c.balance, 6250);
    expect(st.addAdjustment(c, true, 1000, 'Discount'), isNull);
    expect(c.balance, 5250);
    await st.deleteSale(sale);
    expect(st.db.sales, isEmpty);
    expect(c.entries.length, 1);
    expect(c.entries.first.type, 'discount');
    expect(c.balance, -1000);
    expect(st.db.products.first.totalPieces, 100); // stock restored
  });

  test('follow-up list: days overdue, oldest first', () {
    final st = AppState();
    final c1 = Customer(id: 'c1', name: 'Madina Bakery');
    final c2 = Customer(id: 'c2', name: 'Ali Store');
    st.db.customers.addAll([c1, c2]);
    c1.entries.add(LedgerEntry(id: 'e1', date: _dateDaysAgo(10), type: 'udhaar', amount: 6250, note: 'Sale BILL-0001'));
    c2.entries.add(LedgerEntry(id: 'e2', date: _dateDaysAgo(2), type: 'udhaar', amount: 3000, note: 'Sale BILL-0002'));
    st.db.sales.add(_sale('s1', 'BILL-0001', _dateDaysAgo(10), 6250)..customerId = 'c1');
    st.db.sales.add(_sale('s2', 'BILL-0002', _dateDaysAgo(2), 9500)..customerId = 'c2');
    final list = st.followUpList();
    expect(list.length, 2);
    expect((list.first['customer'] as Customer).name, 'Madina Bakery');
    expect(list.first['days'], 10);
    expect(list.first['balance'], 6250);
    expect(list.last['days'], 2);
  });

  test('payment method is stored on the entry', () {
    final st = AppState();
    final c = Customer(id: 'c1', name: 'Madina Bakery');
    st.db.customers.add(c);
    c.entries.add(LedgerEntry(id: 'e1', date: todayStr(), type: 'udhaar', amount: 5000, note: 'Opening'));
    expect(st.addKhataEntry(c, 'payment', 2000, '', method: 'JazzCash'), isNull);
    expect(c.entries.last.method, 'JazzCash');
    expect(c.balance, 3000);
  });

  test('sales search: number, name, date', () {
    final st = AppState();
    st.db.sales.add(_sale('s1', 'BILL-0001', '2026-11-05', 12500));
    st.db.sales.add(_sale('s2', 'BILL-0002', '2026-11-20', 6250));
    st.salesQuery = 'bill-0002';
    expect(st.filteredSales().length, 1);
    st.salesQuery = 'madina';
    expect(st.filteredSales().length, 2);
    st.salesQuery = '05-11-2026';
    expect(st.filteredSales().length, 1);
    st.salesQuery = '2026-11-20';
    expect(st.filteredSales().length, 1);
    st.salesQuery = 'kuch nahi';
    expect(st.filteredSales(), isEmpty);
  });

  test('ledger PDF builds (English, letterhead) — non-empty bytes', () async {
    final c = Customer(id: 'c1', name: 'Madina Bakery', phone: '03001234567');
    c.entries.add(LedgerEntry(
        id: 'e1', date: '2026-11-05', type: 'udhaar', amount: 6250, note: 'Sale BILL-0001', saleId: 's1'));
    c.entries.add(LedgerEntry(id: 'e2', date: '2026-11-06', type: 'payment', amount: 2000, note: '', method: 'Cash'));
    c.entries.add(LedgerEntry(id: 'e3', date: '2026-11-07', type: 'discount', amount: 500, note: 'Eid'));
    final sales = [_sale('s1', 'BILL-0001', '2026-11-05', 6250)..customerId = 'c1'];
    final bytes = await buildLedgerPdf(c, sales);
    expect(bytes.isNotEmpty, isTrue);
    expect(bytes.length, greaterThan(2000));
    expect(c.balance, 6250 - 2000 - 500);
  });
}
