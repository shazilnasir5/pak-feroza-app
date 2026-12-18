import 'package:flutter_test/flutter_test.dart';
import 'package:na_traders/helpers.dart';
import 'package:na_traders/models.dart';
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

/// State with one product in stock; cart holds 10 bottles (Rs 12,500).
AppState _stateWithCart() {
  final st = AppState();
  st.db.products.add(_sauce());
  st.addToCart(st.db.products.first, 10);
  return st;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
  });

  test('(a) named fully-paid bill creates a khata record, balance 0', () {
    final st = _stateWithCart();
    st.custNameCtrl.text = 'Ahmed';
    st.paidNowCtrl.text = '12500';
    final sale = st.saveDoc();
    expect(sale, isNotNull);
    expect(st.db.customers.length, 1);
    final c = st.db.customers.first;
    expect(c.name, 'Ahmed');
    expect(c.entries.length, 1);
    expect(c.entries.first.saleId, sale!.id);
    expect(c.entries.first.amount, 0);
    expect(c.balance, 0);
    expect(st.unlinkedSales, isEmpty);
  });

  test('(b) named udhaar bill creates a khata record, balance = baqaya', () {
    final st = _stateWithCart();
    st.custNameCtrl.text = 'Ahmed';
    st.paidNowCtrl.text = '6250';
    final sale = st.saveDoc();
    expect(sale, isNotNull);
    final c = st.db.customers.first;
    expect(c.entries.length, 1);
    expect(c.entries.first.saleId, sale!.id);
    expect(c.entries.first.amount, 6250);
    expect(c.balance, 6250);
    expect(st.unlinkedSales, isEmpty);
  });

  test('(c) walk-in bill creates no khata record, shows as unlinked', () {
    final st = _stateWithCart();
    st.paidNowCtrl.text = '0';
    final sale = st.saveDoc();
    expect(sale, isNotNull);
    expect(st.db.customers, isEmpty);
    expect(st.unlinkedSales.length, 1);
    expect(st.unlinkedSales.first.id, sale!.id);
  });

  test('(d) attach walk-in bill to a customer, no duplicates on re-attach', () {
    final st = _stateWithCart();
    st.paidNowCtrl.text = '5000';
    final sale = st.saveDoc()!;
    // Attach to a new customer by name.
    expect(st.attachSaleToCustomer(sale, '', name: 'Ahmed'), isNull);
    expect(st.db.customers.length, 1);
    final c = st.db.customers.first;
    expect(c.entries.length, 1);
    expect(c.entries.first.saleId, sale.id);
    expect(c.balance, 7500); // total 12500 - paid 5000
    expect(sale.customerId, c.id);
    expect(sale.customerName, 'Ahmed');
    expect(st.unlinkedSales, isEmpty);
    // Attaching the same bill again must not duplicate.
    expect(st.attachSaleToCustomer(sale, c.id), isNotNull);
    expect(st.attachSaleToCustomer(sale, '', name: 'Ahmed'), isNotNull);
    expect(c.entries.length, 1);
    expect(c.balance, 7500);
    // A second walk-in bill attaches to the same existing customer by id.
    final st2 = _stateWithCart();
    st2.db.customers.add(c);
    st2.paidNowCtrl.text = '12500';
    final sale2 = st2.saveDoc()!;
    expect(st2.attachSaleToCustomer(sale2, c.id), isNull);
    expect(c.entries.length, 2);
    expect(c.balance, 7500); // second bill fully paid: adds 0
  });

  test('(e) delete bill removes the khata record and restores stock', () async {
    final st = _stateWithCart();
    st.custNameCtrl.text = 'Ahmed';
    st.paidNowCtrl.text = '6250';
    final sale = st.saveDoc()!;
    expect(st.db.products.first.totalPieces, 90);
    expect(st.db.customers.first.entries.length, 1);
    await st.deleteSale(sale);
    expect(st.db.sales, isEmpty);
    expect(st.db.customers.first.entries, isEmpty);
    expect(st.db.customers.first.balance, 0);
    expect(st.db.products.first.totalPieces, 100);
  });

  test('backfill: old named bill without an entry gets one, idempotent', () {
    final st = AppState();
    st.db.customers.add(Customer(id: 'c1', name: 'Ahmed'));
    st.db.sales.add(Sale(
      id: 'old1',
      number: 'BILL-0001',
      type: 'bill',
      date: todayStr(),
      customerName: 'Ahmed',
      customerId: 'c1',
      items: [SaleItem(productId: '1', name: 'Chocolate Sauce', qtyPieces: 10, price: 1250, cost: 1000)],
      total: 12500,
      paid: 12500,
    ));
    st.backfillKhataEntries();
    final c = st.db.customers.first;
    expect(c.entries.length, 1);
    expect(c.entries.first.saleId, 'old1');
    expect(c.entries.first.amount, 0);
    expect(c.balance, 0);
    // Second run changes nothing.
    st.backfillKhataEntries();
    expect(c.entries.length, 1);
  });

  test('(f) attach uses the bill name — no re-typing', () {
    final st = AppState();
    // Bill jiska customer delete ho gaya (ya imported): naam hai, id nahi.
    final sale = _namedUnlinkedSale();
    st.db.sales.add(sale);
    expect(st.unlinkedSales.length, 1);
    // Na id, na naam — bill ka naam khud istemal ho.
    expect(st.attachSaleToCustomer(sale, ''), isNull);
    expect(st.db.customers.length, 1);
    expect(st.db.customers.first.name, 'Madina Bakery');
    expect(sale.customerId, st.db.customers.first.id);
    expect(sale.customerName, 'Madina Bakery');
    expect(st.db.customers.first.entries.length, 1);
    expect(st.db.customers.first.balance, 6250); // total 12500 - paid 6250
    expect(st.unlinkedSales, isEmpty);
  });

  test('(g) attach to the existing customer with the same name — no duplicate', () {
    final st = AppState();
    final existing = Customer(id: 'c1', name: 'Madina Bakery');
    st.db.customers.add(existing);
    final sale = _namedUnlinkedSale();
    st.db.sales.add(sale);
    expect(st.attachSaleToCustomer(sale, ''), isNull);
    expect(st.db.customers.length, 1);
    expect(sale.customerId, 'c1');
    expect(existing.entries.length, 1);
    expect(existing.balance, 6250);
  });

  test('(h) true walk-in bill (no name at all) still needs a name', () {
    final st = AppState();
    final sale = _namedUnlinkedSale()..customerName = '';
    st.db.sales.add(sale);
    expect(st.attachSaleToCustomer(sale, ''), 'Customer ka naam likho');
    expect(st.db.customers, isEmpty);
    expect(st.unlinkedSales.length, 1);
  });

  // ---- Fix 7: overpayment guard (2026-12-08) ----
  test('(i) payment above balance is blocked, nothing added', () {
    final st = AppState();
    final c = _customerWithBalance(50000);
    st.db.customers.add(c);
    expect(st.addKhataEntry(c, 'payment', 60000, ''), isNotNull);
    expect(c.entries.length, 1); // sirf opening udhaar
    expect(c.balance, 50000);
  });

  test('(j) payment exactly equal to balance settles the khata', () {
    final st = AppState();
    final c = _customerWithBalance(50000);
    st.db.customers.add(c);
    expect(st.addKhataEntry(c, 'payment', 50000, ''), isNull);
    expect(c.balance, 0);
  });

  test('(k) installments up to the total settle it; one more payment is blocked', () {
    final st = AppState();
    final c = _customerWithBalance(50000);
    st.db.customers.add(c);
    expect(st.addKhataEntry(c, 'payment', 10000, ''), isNull);
    expect(st.addKhataEntry(c, 'payment', 10000, ''), isNull);
    expect(st.addKhataEntry(c, 'payment', 10000, ''), isNull);
    expect(c.balance, 20000);
    expect(st.addKhataEntry(c, 'payment', 20000, ''), isNull);
    expect(c.balance, 0);
    // Ab khata clear hai — aur payment nahi likh sakte.
    expect(st.addKhataEntry(c, 'payment', 1000, ''), isNotNull);
    expect(c.entries.length, 5); // 1 udhaar + 4 payments
    expect(c.balance, 0);
  });

  test('(l) bill paid-now above the bill total is blocked', () {
    final st = _stateWithCart(); // 10 bottles = Rs 12,500
    st.custNameCtrl.text = 'Ahmed';
    st.paidNowCtrl.text = '13000';
    expect(st.saveDoc(), isNull);
    expect(st.db.sales, isEmpty);
    expect(st.db.customers, isEmpty); // khata record bhi nahi bana
    // Poora total dena theek hai — bill banta hai.
    st.paidNowCtrl.text = '12500';
    expect(st.saveDoc(), isNotNull);
    expect(st.db.sales.length, 1);
  });

  test('(m) udhaar / extra still work; discount above balance is blocked', () {
    final st = AppState();
    final c = Customer(id: 'c1', name: 'Madina Bakery');
    st.db.customers.add(c);
    expect(c.balance, 0);
    expect(st.addKhataEntry(c, 'udhaar', 5000, ''), isNull);
    expect(c.balance, 5000);
    expect(st.addAdjustment(c, false, 500, 'Delivery charges'), isNull);
    expect(c.balance, 5500);
    expect(st.addAdjustment(c, true, 6000, 'Zyada discount'), isNotNull);
    expect(c.balance, 5500);
    expect(st.addAdjustment(c, true, 500, 'Discount'), isNull);
    expect(c.balance, 5000);
  });
}

/// Customer with a single opening udhaar entry = balance.
Customer _customerWithBalance(double amount) {
  final c = Customer(id: 'c1', name: 'Madina Bakery');
  c.entries.add(LedgerEntry(
      id: 'e1', date: todayStr(), type: 'udhaar', amount: amount, note: 'Opening baqaya'));
  return c;
}

/// Named bill with no customerId and no khata entry — e.g. its customer
/// was deleted, or it was imported with only a name.
Sale _namedUnlinkedSale() => Sale(
      id: 'u1',
      number: 'BILL-u1',
      type: 'bill',
      date: todayStr(),
      customerName: 'Madina Bakery',
      customerId: '',
      items: [SaleItem(productId: '1', name: 'Chocolate Sauce', qtyPieces: 10, price: 1250, cost: 1000)],
      total: 12500,
      paid: 6250,
      costTotal: 10000,
    );
