// Build #10 (2026-12-13 changes round): per-customer rates,
// expenses table totals, khata tab auto-add, worker kg math,
// stock history, har entry editable, delete security code.
import 'package:flutter_test/flutter_test.dart';
import 'package:na_traders/models.dart';
import 'package:na_traders/security.dart';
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

AppState _state() {
  final st = AppState();
  st.db.products.add(_sauce());
  return st;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
  });

  group('per-customer rates (item 1)', () {
    test('bill-time price change saves as customer rate; cost unchanged', () {
      final st = _state();
      final p = st.db.products.first;
      st.addToCart(p, 2);
      st.cart.first.priceOverride = 1100; // is customer ke liye sasta rate
      st.custNameCtrl.text = 'Madina Bakery';
      st.paidNowCtrl.text = '2200';
      final sale = st.saveDoc();
      expect(sale, isNotNull);
      expect(sale!.total, 2200);
      expect(sale.items.first.price, 1100);
      expect(sale.items.first.cost, 1000); // cost waisi hi
      expect(p.price, 1250); // product ki aam price nahi badli
      final c = st.db.customers.first;
      expect(c.rates[p.id], 1100); // customer ka rate save ho gaya
    });

    test('next bill for same customer auto-applies saved rate', () {
      final st = _state();
      final p = st.db.products.first;
      st.db.customers.add(Customer(id: 'c1', name: 'Madina Bakery', rates: {p.id: 1100}));
      st.custNameCtrl.text = 'Madina Bakery';
      st.addToCart(p, 3);
      expect(st.cart.first.priceOverride, 1100);
      expect(st.cartTotals().total, 3300);
    });

    test('quotation does not create khata but saves existing customer rate', () {
      final st = _state();
      final p = st.db.products.first;
      st.db.customers.add(Customer(id: 'c1', name: 'Madina Bakery'));
      st.docType = 'quotation';
      st.addToCart(p, 1);
      st.cart.first.priceOverride = 1150;
      st.custNameCtrl.text = 'Madina Bakery';
      final sale = st.saveDoc();
      expect(sale, isNotNull);
      final c = st.db.customers.first;
      expect(c.entries, isEmpty);
      expect(c.rates[p.id], 1150);
    });
  });

  group('expenses table (item 2)', () {
    test('month totals and running order', () {
      final st = _state();
      st.addExpense('Transport', 500, '2026-12-02', '');
      st.addExpense('Khana', 300, '2026-12-01', '');
      st.addExpense('Kiraya', 5000, '2026-11-15', '');
      expect(st.expenseTotalFor('2026-12'), 800);
      expect(st.expenseTotalFor(null), 5800);
      final dec = st.expensesForMonth('2026-12');
      expect(dec.map((e) => e.category).toList(), ['Khana', 'Transport']);
    });

    test('custom category expense saves', () {
      final st = _state();
      final err = st.addExpense('Generator diesel', 2000, '2026-12-03', 'factory');
      expect(err, isNull);
      expect(st.db.expenses.first.category, 'Generator diesel');
    });
  });

  group('khata tabs auto-add (item 3)', () {
    test('invoice under customer name auto-adds to that customer khata', () {
      final st = _state();
      st.docType = 'invoice';
      st.addToCart(st.db.products.first, 4);
      st.custNameCtrl.text = 'Madina Bakery';
      st.paidNowCtrl.text = '2000';
      final sale = st.saveDoc();
      expect(sale, isNotNull);
      final c = st.db.customers.first;
      expect(c.entries.length, 1);
      expect(c.entries.first.saleId, sale!.id);
      expect(c.balance, 3000); // 5000 - 2000
    });
  });

  group('Gilgit Work kg (build #11 — payment removed)', () {
    test('machine + chanti kg totals; no payment anywhere', () {
      final st = _state();
      st.addWorker('Sobia');
      final w = st.db.workers.first;
      expect(st.addGilgitEntry(w, '2026-12-10', 20, 5, ''), isNull);
      expect(w.totalKg, 25);
      expect(w.totalMachine, 20);
      expect(w.totalChanti, 5);
      expect(st.addGilgitEntry(w, '2026-12-11', 0, 0, ''), isNotNull);
      expect(w.kgInMonth('2026-12'), 25);
    });
  });

  group('stock history (item 7)', () {
    test('stock add and bill sale both record history', () {
      final st = _state();
      final p = st.db.products.first;
      st.adjustStock(p, 0, 24, 'Buckets aayi');
      st.addToCart(p, 2);
      st.paidNowCtrl.text = '2500';
      st.saveDoc();
      final hist = st.stockHistoryFor(p.id);
      expect(hist.length, 2);
      expect(hist.any((m) => m.type == 'in' && m.qtyPieces == 24), isTrue);
      expect(hist.any((m) => m.type == 'out' && m.qtyPieces == 2), isTrue);
    });
  });

  group('har entry editable (item 12)', () {
    test('expense edit changes amount and category', () {
      final st = _state();
      st.addExpense('Transport', 500, '2026-12-02', '');
      final x = st.db.expenses.first;
      final err = st.updateExpense(x,
          category: 'Generator diesel', amount: 750, date: '2026-12-03', note: 'theek kiya');
      expect(err, isNull);
      expect(x.amount, 750);
      expect(x.category, 'Generator diesel');
      expect(st.expenseTotalFor('2026-12'), 750);
    });

    test('khata payment edit respects overpayment guard', () {
      final st = _state();
      st.addToCart(st.db.products.first, 4);
      st.custNameCtrl.text = 'Ahmed';
      st.paidNowCtrl.text = '0';
      st.saveDoc();
      final c = st.db.customers.first;
      st.addKhataEntry(c, 'payment', 2000, '');
      final pay = c.entries.last;
      expect(c.balance, 3000);
      // 2000 -> 6000 nahi ho sakta (kul 5000 tha)
      final err = st.updateKhataEntry(c, pay, amount: 6000, note: '', date: pay.date);
      expect(err, isNotNull);
      expect(c.balance, 3000);
      // 2000 -> 2500 ho sakta hai
      expect(st.updateKhataEntry(c, pay, amount: 2500, note: '', date: pay.date), isNull);
      expect(c.balance, 2500);
    });

    test('khata sale entry cannot be edited directly', () {
      final st = _state();
      st.addToCart(st.db.products.first, 1);
      st.custNameCtrl.text = 'Ahmed';
      st.paidNowCtrl.text = '0';
      st.saveDoc();
      final c = st.db.customers.first;
      final saleEntry = c.entries.first;
      expect(st.updateKhataEntry(c, saleEntry, amount: 10, note: '', date: saleEntry.date), isNotNull);
      expect(st.deleteKhataEntry(c, saleEntry), isNotNull);
    });

    test('gilgit entry edit updates machine/chanti totals', () {
      final st = _state();
      st.addWorker('Sobia');
      final w = st.db.workers.first;
      st.addGilgitEntry(w, '2026-12-10', 20, 0, '');
      final e = w.entries.first;
      expect(st.updateGilgitEntry(w, e, date: e.date, machineKg: 0, chantiKg: 0, note: ''), isNotNull);
      expect(st.updateGilgitEntry(w, e, date: e.date, machineKg: 12, chantiKg: 8, note: ''), isNull);
      expect(w.totalKg, 20);
      expect(w.totalMachine, 12);
      expect(w.totalChanti, 8);
    });

    test('customer edit renames bills too', () {
      final st = _state();
      st.addToCart(st.db.products.first, 1);
      st.custNameCtrl.text = 'Ahmed';
      st.paidNowCtrl.text = '1250';
      st.saveDoc();
      final c = st.db.customers.first;
      expect(st.updateCustomer(c, name: 'Ahmed Bakery', phone: '0300', creditLimit: 10000), isNull);
      expect(st.db.sales.first.customerName, 'Ahmed Bakery');
      expect(c.creditLimit, 10000);
    });
  });

  group('delete security code (item 13)', () {
    test('code set, verify right and wrong', () async {
      final st = _state();
      expect(st.hasDeleteCode, isFalse);
      await st.setDeleteCode('1234');
      expect(st.hasDeleteCode, isTrue);
      expect(st.verifyDeleteCode('1234'), isTrue);
      expect(st.verifyDeleteCode('9999'), isFalse);
      expect(st.verifyDeleteCode(''), isFalse);
    });

    test('code persists across init', () async {
      final st = _state();
      await st.setDeleteCode('4321');
      final st2 = AppState();
      await st2.init();
      expect(st2.hasDeleteCode, isTrue);
      expect(st2.verifyDeleteCode('4321'), isTrue);
    });

    test('gate mode: signed-in reauth, offline code', () {
      expect(deleteGateMode(signedIn: true, passwordAccount: true, hasCode: false),
          DeleteGateMode.reauthPassword);
      expect(deleteGateMode(signedIn: true, passwordAccount: false, hasCode: true),
          DeleteGateMode.reauthGoogle);
      expect(deleteGateMode(signedIn: false, passwordAccount: false, hasCode: true),
          DeleteGateMode.code);
      expect(deleteGateMode(signedIn: false, passwordAccount: false, hasCode: false),
          DeleteGateMode.setCode);
    });
  });

  group('bill item edit (item 12)', () {
    test('qty + price edit recomputes stock, total, khata, rate', () {
      final st = _state();
      final p = st.db.products.first;
      st.addToCart(p, 4);
      st.custNameCtrl.text = 'Madina Bakery';
      st.paidNowCtrl.text = '2000';
      final sale = st.saveDoc()!;
      expect(p.totalPieces, 96);
      final c = st.db.customers.first;
      expect(c.balance, 3000);
      // 4 x 1250 -> 6 x 1100: stock 2 aur gaya, total 6600, baqaya 4600
      final err = st.editSale(sale, items: {p.id: (6, 1100.0)});
      expect(err, isNull);
      expect(p.totalPieces, 94);
      expect(sale.total, 6600);
      expect(sale.costTotal, 6000);
      expect(c.balance, 4600);
      expect(c.rates[p.id], 1100);
      // Qty kam karo: stock wapas
      expect(st.editSale(sale, items: {p.id: (2, 1100.0)}), isNull);
      expect(p.totalPieces, 98);
      expect(sale.total, 2200);
      expect(c.balance, 200);
    });

    test('edit blocked when new total below paid; empty bill blocked', () {
      final st = _state();
      final p = st.db.products.first;
      st.addToCart(p, 4);
      st.custNameCtrl.text = 'Ahmed';
      st.paidNowCtrl.text = '4000';
      final sale = st.saveDoc()!;
      expect(st.editSale(sale, items: {p.id: (2, 1250.0)}), isNotNull); // 2500 < 4000
      expect(sale.total, 5000);
      expect(st.editSale(sale, items: {p.id: (0, 1250.0)}), isNotNull);
      // Paid bhi saath kam karo to ho jata hai (atomic)
      expect(st.editSale(sale, paid: 2000, items: {p.id: (2, 1250.0)}), isNull);
      expect(sale.total, 2500);
      expect(sale.paid, 2000);
    });

    test('quotation items editable, no stock/khata effect', () {
      final st = _state();
      final p = st.db.products.first;
      st.docType = 'quotation';
      st.addToCart(p, 2);
      st.custNameCtrl.text = 'Ahmed';
      final sale = st.saveDoc()!;
      expect(st.editSale(sale, items: {p.id: (3, 1200.0)}), isNull);
      expect(sale.total, 3600);
      expect(p.totalPieces, 100);
      expect(st.db.customers, isEmpty);
    });
  });

  group('cloud sync data (backend)', () {
    test('workers and customer rates survive JSON round-trip (cloud doc)', () {
      final st = _state();
      st.addWorker('Ali', 50);
      st.addGilgitEntry(st.db.workers.first, '2026-12-10', 20, 0, '');
      st.db.customers.add(Customer(id: 'c1', name: 'Madina', rates: {'1': 1100}));
      final json = st.db.toJson();
      final back = AppDb.fromJson(json);
      expect(back.workers.length, 1);
      expect(back.workers.first.totalKg, 20);
      expect(back.customers.first.rates['1'], 1100);
      // Purana cloud doc (workers/rates keys nahi) bhi load ho jata hai
      final old = Map<String, dynamic>.from(json)..remove('workers');
      (old['customers'] as List).first.remove('rates');
      final backOld = AppDb.fromJson(old);
      expect(backOld.workers, isEmpty);
      expect(backOld.customers.first.rates, isEmpty);
    });
  });

  group('stock entry edit (item 12)', () {
    test('manual stock-in edit adjusts stock by delta', () {
      final st = _state();
      final p = st.db.products.first;
      st.adjustStock(p, 0, 24, 'Buckets aayi');
      expect(p.totalPieces, 124);
      final m = st.db.movements.first;
      expect(st.updateStockMove(m, qtyPieces: 20, date: m.date, note: 'theek'), isNull);
      expect(p.totalPieces, 120);
      // Itna kam nahi kar sakte ke stock negative ho
      st.addToCart(p, 115);
      st.paidNowCtrl.text = '143750';
      st.saveDoc();
      expect(p.totalPieces, 5);
      expect(st.updateStockMove(m, qtyPieces: 10, date: m.date, note: ''), isNotNull);
      expect(p.totalPieces, 5);
    });

    test('sale stock-out entry is strict (bill edit se badalta hai)', () {
      final st = _state();
      final p = st.db.products.first;
      st.addToCart(p, 2);
      st.paidNowCtrl.text = '2500';
      st.saveDoc();
      final out = st.db.movements.firstWhere((m) => m.type == 'out');
      expect(st.stockMoveEditable(out), isFalse);
      expect(st.updateStockMove(out, qtyPieces: 5, date: out.date, note: ''), isNotNull);
      expect(st.deleteStockMove(out), isNotNull);
    });

    test('manual stock entry delete returns stock', () {
      final st = _state();
      final p = st.db.products.first;
      st.adjustStock(p, 0, 10, 'Buckets');
      final m = st.db.movements.first;
      expect(st.deleteStockMove(m), isNull);
      expect(p.totalPieces, 100);
      expect(st.db.movements, isEmpty);
    });
  });
}
