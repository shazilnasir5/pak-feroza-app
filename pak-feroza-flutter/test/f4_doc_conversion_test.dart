// F4 (2026-12-18): invoice/quotation document quantities convert to
// the product's base unit (kg for weight products, bottles for
// bottle products), same-product lines merge when the per-base-unit
// price matches, and Amount always equals the source line total.
import 'package:flutter_test/flutter_test.dart';
import 'package:na_traders/models.dart';

Product _sauce() => Product(
      id: '1',
      name: 'Chocolate Sauce',
      category: 'Sauce',
      unit: 'piece',
      perCarton: 12,
      detail: '1300 ml bottle',
      price: 1250,
      cost: 1000,
    );

Product _filling() => Product(
      id: '3',
      name: 'Demo Filling',
      category: 'Filling',
      unit: 'piece',
      perCarton: 2,
      detail: '5 kg bucket (2 per carton)',
      price: 5500,
      cost: 4200,
    );

Product _filling900() => Product(
      id: '4',
      name: 'Demo Filling (900 gm)',
      category: 'Filling',
      unit: 'piece',
      perCarton: 12,
      detail: '900 gm bottle (12 per carton)',
      price: 1100,
      cost: 800,
    );

Product? _find(String id) {
  for (final p in [_sauce(), _filling(), _filling900()]) {
    if (p.id == id) return p;
  }
  return null;
}

void main() {
  group('F4 invoice conversion', () {
    test('seed invoice: 20 kg @ 1100 = 22000, 12 bottles @ 1250 = 15000', () {
      final lines = invoiceDocLines([
        SaleItem(productId: '3', name: 'Demo Filling', qtyPieces: 4, price: 5500),
        SaleItem(productId: '1', name: 'Chocolate Sauce', qtyPieces: 12, price: 1250),
      ], _find);
      expect(lines.length, 2);
      expect(lines[0].qtyText, '20 kg');
      expect(lines[0].unitPrice, 1100);
      expect(lines[0].amount, 22000);
      expect(lines[1].qtyText, '12 bottles');
      expect(lines[1].unitPrice, 1250);
      expect(lines[1].amount, 15000);
    });

    test('2 cartons + 6 loose bottles merge into 30 bottles', () {
      final lines = invoiceDocLines([
        SaleItem(productId: '1', name: 'Chocolate Sauce', qtyPieces: 24, price: 1250),
        SaleItem(productId: '1', name: 'Chocolate Sauce', qtyPieces: 6, price: 1250),
      ], _find);
      expect(lines.length, 1);
      expect(lines.single.qtyText, '30 bottles');
      expect(lines.single.unitPrice, 1250);
      expect(lines.single.amount, 37500);
    });

    test('1 carton 2x5kg + 1 loose 5kg merges into 15 kg', () {
      final lines = invoiceDocLines([
        SaleItem(productId: '3', name: 'Demo Filling', qtyPieces: 2, price: 5500),
        SaleItem(productId: '3', name: 'Demo Filling', qtyPieces: 1, price: 5500),
      ], _find);
      expect(lines.length, 1);
      expect(lines.single.qtyText, '15 kg');
      expect(lines.single.unitPrice, 1100);
      expect(lines.single.amount, 16500);
    });

    test('different per-kg prices stay separate, amounts exact', () {
      final lines = invoiceDocLines([
        SaleItem(productId: '3', name: 'Demo Filling', qtyPieces: 2, price: 5500),
        SaleItem(productId: '3', name: 'Demo Filling', qtyPieces: 1, price: 6000),
      ], _find);
      expect(lines.length, 2);
      expect(lines[0].qtyText, '10 kg');
      expect(lines[0].amount, 11000);
      expect(lines[1].qtyText, '5 kg');
      expect(lines[1].unitPrice, 1200);
      expect(lines[1].amount, 6000);
    });

    test('900 gm filling converts to kg (12 bottles = 10.8 kg)', () {
      final lines = invoiceDocLines([
        SaleItem(productId: '4', name: 'Demo Filling (900 gm)', qtyPieces: 12, price: 1100),
      ], _find);
      expect(lines.single.qtyText, '10.8 kg');
      expect(lines.single.amount, 13200);
      expect(lines.single.unitPrice, closeTo(1222.22, 0.01));
    });

    test('amount preservation: sum of lines equals sum of source totals', () {
      final items = [
        SaleItem(productId: '3', name: 'Demo Filling', qtyPieces: 3, price: 5333),
        SaleItem(productId: '1', name: 'Chocolate Sauce', qtyPieces: 7, price: 1275),
        SaleItem(productId: '4', name: 'Demo Filling (900 gm)', qtyPieces: 5, price: 1150),
      ];
      final lines = invoiceDocLines(items, _find);
      final src = items.fold(0.0, (s, i) => s + i.qtyPieces * i.price);
      final out = lines.fold(0.0, (s, l) => s + l.amount);
      expect(out, src);
      // Quantity x unit price reproduces each amount (within a paisa).
      for (final l in lines) {
        expect(l.baseQty * l.unitPrice, closeTo(l.amount, 0.01));
      }
    });

    test('unknown product falls back to snapshot parsing', () {
      final lines = invoiceDocLines([
        SaleItem(productId: 'gone', name: 'Strawberry Sauce', qtyPieces: 12, price: 1150),
        SaleItem(productId: 'gone2', name: 'Blueberry Filling', qtyPieces: 2, price: 5500),
      ], _find);
      expect(lines[0].qtyText, '12 bottles');
      expect(lines[1].qtyText, '10 kg');
    });
  });

  group('F4 quotation conversion', () {
    test('weight product: total kg + per-kg rate, amount exact', () {
      final lines = quotationDocLines([
        SaleItem(
            productId: '3',
            name: 'Demo Filling',
            qtyPieces: 10,
            price: 1100,
            weightLabel: '10kg'),
      ], _find);
      expect(lines.single.qtyText, '10 kg');
      expect(lines.single.unitPrice, 1100);
      expect(lines.single.amount, 11000);
    });

    test('fractional kg from weightLabel (10.8kg) keeps amount exact', () {
      // Saved item rounds qty to 11 with adjusted price; the document
      // must still show 10.8 kg and the true per-kg rate.
      final lines = quotationDocLines([
        SaleItem(
            productId: '4',
            name: 'Demo Filling (900 gm)',
            qtyPieces: 11,
            price: 13200 / 11,
            weightLabel: '10.8kg'),
      ], _find);
      expect(lines.single.qtyText, '10.8 kg');
      expect(lines.single.amount, closeTo(13200, 0.01));
      expect(lines.single.unitPrice, closeTo(1222.22, 0.01));
    });

    test('bottle product: total bottles + per-bottle rate', () {
      final lines = quotationDocLines([
        SaleItem(
            productId: '1',
            name: 'Chocolate Sauce',
            qtyPieces: 12,
            price: 1250,
            weightLabel: '12 Bottle'),
      ], _find);
      expect(lines.single.qtyText, '12 bottles');
      expect(lines.single.unitPrice, 1250);
      expect(lines.single.amount, 15000);
    });
  });
}
