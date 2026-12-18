// Build #11 tests: Gilgit Work (no payment), expense registers, Arif
// Account math, stock form (no conversion), invoice fields, quotation
// save, ledger columns data, opening balance removed, rate save (C).
import 'package:flutter_test/flutter_test.dart';
import 'package:na_traders/helpers.dart';
import 'package:na_traders/models.dart';
import 'package:na_traders/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

AppState _state() {
  final st = AppState();
  st.db = AppDb(products: [
    Product(
      id: 'p1',
      name: 'Black Cherry Filling',
      price: 5500, // 5kg bucket
      cost: 3000,
      category: 'Filling',
      unit: 'bucket',
      perCarton: 2,
      detail: '5 kg bucket',
      packaging: '5 kg bucket',
      cartons: 10,
      pieces: 3,
    ),
    Product(
      id: 'p2',
      name: 'Chocolate Sauce',
      price: 1250,
      cost: 700,
      category: 'Sauce',
      unit: 'bottle',
      perCarton: 12,
      detail: '1300 ml bottle',
      packaging: '1300 ml bottle',
      cartons: 5,
      pieces: 0,
    ),
  ]);
  return st;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
  });

  group('stock form — no overall conversion (change #5)', () {
    test('adding pieces does not convert into cartons', () async {
      final st = _state();
      final p = st.db.products.first;
      await st.adjustStock(p, 0, 5, 'Pieces aayi');
      expect(p.cartons, 10);
      expect(p.pieces, 8); // 3 + 5, carton mein convert nahi hua
    });

    test('editing cartons 5 -> 7 stays 7 cartons, pieces untouched', () async {
      final st = _state();
      final p = st.db.products.first;
      await st.setStockForm(p, 'big', 5, '');
      expect(p.cartons, 5);
      await st.setStockForm(p, 'big', 7, '');
      expect(p.cartons, 7);
      expect(p.pieces, 3);
    });

    test('outgoing stock move carries amount; stock-in has none', () {
      final st = _state();
      final p = st.db.products.first;
      st.addToCart(p, 2);
      st.custNameCtrl.text = 'Ahmed';
      st.paidNowCtrl.text = '11000';
      st.saveDoc();
      final out = st.db.movements.firstWhere((m) => m.type == 'out');
      expect(out.amount, 11000);
    });
  });

  group('Gilgit Work (change #8 + Answer A)', () {
    test('payment entries from old data are dropped on load', () {
      final w = Worker.fromJson({
        'id': 'w1',
        'name': 'Sobia',
        'entries': [
          {'id': 'e1', 'date': '2026-12-01', 'type': 'work', 'kg': 20},
          {'id': 'e2', 'date': '2026-12-02', 'type': 'payment', 'amount': 800},
        ],
      });
      expect(w.entries.length, 1);
      expect(w.totalKg, 20);
      expect(w.totalMachine, 20);
    });

    test('month totals split machine/chanti', () {
      final st = _state();
      st.addWorker('Sobia');
      final w = st.db.workers.first;
      st.addGilgitEntry(w, '2026-12-01', 10, 2, '');
      st.addGilgitEntry(w, '2026-12-02', 5, 3, '');
      st.addGilgitEntry(w, '2027-01-01', 7, 0, '');
      expect(w.kgInMonth('2026-12'), 20);
      expect(w.machineInMonth('2026-12'), 15);
      expect(w.chantiInMonth('2026-12'), 5);
    });
  });

  group('expense registers (change #14)', () {
    test('9 builtin registers with exact columns', () {
      expect(AppState.builtinRegisters.length, 9);
      final st = _state();
      expect(st.registerColumns('petrol'),
          ['Date', 'Descriptions', 'Qty/Ltr', 'Unit Price', 'Amount', 'Paid Channel', 'Remarks']);
      expect(st.registerColumns('transport'), ['Name', 'City', 'Number']);
    });

    test('register entry totals + custom tab', () {
      final st = _state();
      st.addRegisterEntry('petrol', '2026-12-02',
          {'Descriptions': 'Petrol', 'Qty/Ltr': '10', 'Unit Price': '280', 'Amount': '2800'}, 2800, 'Cash');
      st.addRegisterEntry('petrol', '2026-12-03',
          {'Descriptions': 'Petrol', 'Amount': '1400'}, 1400, 'Online');
      expect(st.registerTotal('petrol', month: '2026-12'), 4200);
      expect(st.expenseTotalFor('2026-12'), 4200);
      expect(st.addCustomTab('expense', 'Generator', ['Date', 'Description', 'Amount']), isNull);
      final tab = st.expenseCustomTabs.first;
      st.addRegisterEntry(tab.id, '2026-12-04', {'Description': 'Diesel', 'Amount': '5000'}, 5000, 'Cash');
      expect(st.registerTotal(tab.id, month: '2026-12'), 5000);
    });

    test('legacy expense lands in Other Expenses', () {
      final st = _state();
      st.addExpense('Transport', 500, '2026-12-02', '');
      expect(st.registerEntries('others').length, 1);
    });
  });

  group('Arif Account (change #15)', () {
    test('advance = all-over - weight amount (file math)', () {
      final st = _state();
      st.addArifSummaryRow('2024', 16921000, 54805, 19181750);
      st.addArifSummaryRow('2025', 11450000, 30051, 8113770);
      st.addArifSummaryRow('2026', 13826000, 0, 0);
      expect(st.arifAllOver, 42197000);
      expect(st.arifTotalWeight, 84856);
      expect(st.arifWeightAmount, 27295520);
      expect(st.arifAdvance, 14901480);
    });

    test('transfers + report month weight', () {
      final st = _state();
      expect(st.addArifTransfer('2026-12-01', 'Feroza', 'Arif', 500000, 'Online', ''), isNull);
      expect(st.arifTotalTransferred, 500000);
      st.addArifReport('2026-12-01', 120, 'Report received');
      st.addArifReport('2026-12-02', 80, 'Report received');
      st.addArifReport('2027-01-01', 50, 'Report received');
      expect(st.arifReportWeight('2026-12'), 200);
      expect(st.arifReportsFor('2026-12').length, 2);
    });
  });

  group('invoice fields + rate save (Answer C)', () {
    test('invoice saves PO/address; rate change saves customer rate', () {
      final st = _state();
      st.docType = 'invoice';
      st.addToCart(st.db.products.first, 2);
      st.cart.first.priceOverride = 6000;
      st.custNameCtrl.text = 'Hobnob';
      st.addressCtrl.text = 'Karachi';
      st.poCtrl.text = '44846';
      st.paidNowCtrl.text = '12000';
      final sale = st.saveDoc();
      expect(sale, isNotNull);
      expect(sale!.poNumber, '44846');
      expect(sale.customerAddress, 'Karachi');
      expect(sale.items.first.packaging, '5 kg bucket');
      expect(sale.items.first.weightLabel, '10kg');
      final c = st.db.customers.first;
      expect(c.rates['p1'], 6000);
      expect(c.address, 'Karachi');
    });
  });

  group('quotation (change #12)', () {
    test('saveQuotationSale: amount = rate x weight, no khata/stock', () {
      final st = _state();
      st.addCustomer('Food Service', '', 0);
      final rows = [
        SaleItem(productId: 'p1', name: 'Black Cherry Filling', qtyPieces: 10, price: 1100, weightLabel: '10kg', packaging: '5 kg bucket'),
        SaleItem(productId: 'p2', name: 'Chocolate Sauce', qtyPieces: 12, price: 1200, weightLabel: '12 Bottle', packaging: '1300 ml bottle'),
      ];
      final sale = st.saveQuotationSale(
          customerName: 'Food Service', customerPhone: '', validity: '', rows: rows);
      expect(sale, isNotNull);
      expect(sale!.total, 11000 + 14400);
      expect(st.db.customers.first.entries, isEmpty);
      expect(st.db.products.first.totalPieces, 23); // stock nahi chala
      // Customer rate per base unit: 1100/kg x 5kg = 5500
      expect(st.db.customers.first.rates['p1'], 5500);
    });
  });

  group('khata ledger data (changes #10, #11)', () {
    test('addCustomer creates no opening entry', () {
      final st = _state();
      st.addCustomer('Ahmed', '', 5000);
      expect(st.db.customers.first.entries, isEmpty);
      expect(st.db.customers.first.balance, 0);
    });

    test('khata goods carries quantity label + price per kg + stock out', () {
      final st = _state();
      st.addCustomer('Ahmed', '', 0);
      final c = st.db.customers.first;
      final p = st.db.products.first;
      final before = p.totalPieces;
      final err = st.addKhataGoods(c, p, 4, 5500, asBig: true);
      expect(err, isNull);
      final e = c.entries.first;
      expect(e.productName, 'Black Cherry Filling');
      expect(e.quantityLabel, '2 Carton 2 x 5 kg');
      expect(e.pricePerKg, 1100);
      expect(e.amount, 22000);
      expect(p.totalPieces, before - 4);
      expect(c.rates['p1'], 5500);
    });

    test('sale ledger entry carries product/quantity/price', () {
      final st = _state();
      st.addToCart(st.db.products.first, 2);
      st.custNameCtrl.text = 'Ahmed';
      st.paidNowCtrl.text = '0';
      st.saveDoc();
      final e = st.db.customers.first.entries.first;
      expect(e.productName, 'Black Cherry Filling');
      expect(e.quantityLabel, '2 bucket');
      expect(e.pricePerKg, 5500);
    });
  });

  group('cloud JSON round-trip (new keys)', () {
    test('arif + registers + invoice fields survive round-trip', () {
      final st = _state();
      st.addArifTransfer('2026-12-01', 'Feroza', 'Arif', 1000, 'Cash', '');
      st.addArifReport('2026-12-01', 10, 'Report received');
      st.addCustomTab('expense', 'Gen', ['Date', 'Amount']);
      st.addRegisterEntry('gas', '2026-12-01', {'Description': 'Cylinder', 'Paid': 'Yes'}, 3000, 'Cash');
      final back = AppDb.fromJson(st.db.toJson());
      expect(back.arifTransfers.first.amount, 1000);
      expect(back.arifReports.first.weightKg, 10);
      expect(back.customTabs.first.name, 'Gen');
      expect(back.expenses.first.registerId, 'gas');
      expect(back.expenses.first.values['Paid'], 'Yes');
      expect(back.profile.ntn, '6516279');
    });

    test('old cloud doc (no new keys) still loads', () {
      final back = AppDb.fromJson({
        'products': [],
        'sales': [],
        'customers': [],
        'expenses': [
          {'id': 'x1', 'category': 'Transport', 'amount': 500, 'date': '2026-12-01', 'note': ''}
        ],
        'movements': [],
        'workers': [],
      });
      expect(back.expenses.first.registerId, '');
      expect(back.arifTransfers, isEmpty);
    });
  });

  group('home helpers', () {
    test('dailySales + weeklySales + receivable', () {
      final st = _state();
      st.addToCart(st.db.products.first, 1);
      st.custNameCtrl.text = 'Ahmed';
      st.paidNowCtrl.text = '0';
      st.saveDoc();
      expect(st.todaySales, 5500);
      expect(st.khataReceivable, 5500);
      expect(st.weeklySales().last, 5500);
      final month = todayStr().substring(0, 7);
      expect(st.dailySales(month).fold(0.0, (a, b) => a + b), 5500);
    });
  });
}
