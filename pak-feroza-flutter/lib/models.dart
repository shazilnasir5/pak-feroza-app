// Data models + JSON (de)serialization, mirroring the HTML app's localStorage
// schema and the fullstack backup format (na-traders-backup.json).
import '../helpers.dart';

/// Company profile — the business the app belongs to. Defaults are the
/// Pak Feroza template's written content (name, phones, email, website,
/// cities); the setup wizard lets the company change them, and every
/// document (bill / invoice / quotation / rate list / ledger) uses them.
class CompanyProfile {
  String name; // 'Pak Feroza Fruit Packing Baltistan (Private) Limited.'
  String shortName; // 'Pak Feroza'
  String tagline; // 'A Product of Gilgit Baltistan'
  String phone1; // '0327-5753676'
  String phone2; // '0342-8858995'
  String email; // 'pakferoza@live.com'
  String website; // 'www.pakferoza.com'
  String cities; // 'Karachi, Lahore, Islamabad'
  String footerTagline; // 'Pak Feroza fruit Topping & Filling'
  String barcodePrefix; // 'PF' — new barcodes start with this
  String ntn; // invoice template: Company NTN # 6516279
  String quotePhone1; // quotation template Contact us
  String quotePhone2;

  CompanyProfile({
    this.name = 'Pak Feroza Fruit Packing Baltistan (Private) Limited.',
    this.shortName = 'Pak Feroza',
    this.tagline = 'A Product of Gilgit Baltistan',
    this.phone1 = '0327-5753676',
    this.phone2 = '0342-8858995',
    this.email = 'pakferoza@live.com',
    this.website = 'www.pakferoza.com',
    this.cities = 'Karachi, Lahore, Islamabad',
    this.footerTagline = 'Pak Feroza fruit Topping & Filling',
    this.barcodePrefix = 'PF',
    this.ntn = '6516279',
    this.quotePhone1 = '0300-9238871',
    this.quotePhone2 = '0335-9238871',
  });

  factory CompanyProfile.defaults() => CompanyProfile();

  Map<String, dynamic> toJson() => {
        'name': name,
        'shortName': shortName,
        'tagline': tagline,
        'phone1': phone1,
        'phone2': phone2,
        'email': email,
        'website': website,
        'cities': cities,
        'footerTagline': footerTagline,
        'barcodePrefix': barcodePrefix,
        'ntn': ntn,
        'quotePhone1': quotePhone1,
        'quotePhone2': quotePhone2,
      };

  factory CompanyProfile.fromJson(Map<String, dynamic>? j) {
    final d = CompanyProfile.defaults();
    if (j == null) return d;
    return CompanyProfile(
      name: (j['name'] ?? d.name).toString(),
      shortName: (j['shortName'] ?? d.shortName).toString(),
      tagline: (j['tagline'] ?? d.tagline).toString(),
      phone1: (j['phone1'] ?? d.phone1).toString(),
      phone2: (j['phone2'] ?? d.phone2).toString(),
      email: (j['email'] ?? d.email).toString(),
      website: (j['website'] ?? d.website).toString(),
      cities: (j['cities'] ?? d.cities).toString(),
      footerTagline: (j['footerTagline'] ?? d.footerTagline).toString(),
      barcodePrefix: (j['barcodePrefix'] ?? d.barcodePrefix).toString(),
      ntn: (j['ntn'] ?? d.ntn).toString(),
      quotePhone1: (j['quotePhone1'] ?? d.quotePhone1).toString(),
      quotePhone2: (j['quotePhone2'] ?? d.quotePhone2).toString(),
    );
  }
}

class Product {
  String id;
  String name;
  double price; // sale price
  double cost; // khareed ki qeemat
  /// Wholesale rate (rate tier 2) — 0 = not set, retail price applies.
  double wsPrice;
  String category;
  String unit;
  int perCarton; // pieces per carton (pc); 1 = no carton concept
  String detail;
  String barcode;
  /// This variant's packaging, e.g. '5 kg bucket', '900 gm bottle',
  /// '1300 ml bottle'. Empty on old data — derived from name/detail.
  String packaging;
  /// Links the packagings of one flavour (e.g. Strawberry Filling
  /// 900 gm + 5 kg). Empty = standalone product. Grouping is
  /// display-only — every variant keeps its own stock, price, cost
  /// and barcode.
  String groupId;
  int cartons;
  int pieces;

  Product({
    required this.id,
    required this.name,
    this.price = 0,
    this.cost = 0,
    this.wsPrice = 0,
    this.category = '',
    this.unit = 'pc',
    this.perCarton = 1,
    this.detail = '',
    this.barcode = '',
    this.packaging = '',
    this.groupId = '',
    this.cartons = 0,
    this.pieces = 0,
  });

  int get totalPieces => cartons * bigUnitSize + pieces;

  set totalPieces(int v) {
    if (bigUnitSize > 1) {
      cartons = v ~/ bigUnitSize;
      pieces = v % bigUnitSize;
    } else {
      cartons = 0;
      pieces = v;
    }
  }

  /// Big unit for billing + stock: Carton of bottles/buckets, or a Bucket
  /// of kg. null = no big unit (open/loose — Khasta, kg only).
  /// Derived from category/name/detail on purpose: old stored data has
  /// Glazed Cherry with perCarton 0 (bucket is 16 kg) and the sauces with
  /// EMPTY category, so category alone cannot resolve them.
  String? get bigUnitName {
    final cat = category.trim().toLowerCase();
    if (cat == 'sauce' || cat == 'filling') return 'Carton';
    if (name.toLowerCase().contains('glazed cherry')) return 'Bucket';
    // Purana data jisme category khaali hai: naam/detail se andaza lagao.
    final n = name.toLowerCase();
    if (n.contains('sauce') || n.contains('filling')) return 'Carton';
    if (detail.toLowerCase().contains('bottle')) return 'Carton';
    return null;
  }

  /// Base units in one big unit. Sauce/Filling honour the stored perCarton
  /// (editable in the product form), defaulting to 12 / 2; Glazed Cherry
  /// is always 16 kg per bucket; Khasta has none (0).
  int get bigUnitSize {
    if (name.toLowerCase().contains('glazed cherry')) return 16;
    final cat = category.trim().toLowerCase();
    if (cat == 'sauce') return perCarton > 1 ? perCarton : 12;
    if (cat == 'filling') return perCarton > 1 ? perCarton : 2;
    // Purana data jisme category khaali hai: naam/detail se andaza lagao.
    final n = name.toLowerCase();
    if (n.contains('sauce')) return perCarton > 1 ? perCarton : 12;
    if (n.contains('filling')) return perCarton > 1 ? perCarton : 2;
    if (detail.toLowerCase().contains('bottle')) return perCarton > 1 ? perCarton : 12;
    return 0;
  }

  bool get hasBigUnit => bigUnitName != null && bigUnitSize > 1;

  /// Filling hai ya nahi (category ya naam se). Fillings do packagings
  /// mein aati hain: 5 kg bucket aur 900 gm bottle.
  bool get isFilling {
    final cat = category.trim().toLowerCase();
    if (cat == 'filling') return true;
    return name.toLowerCase().contains('filling');
  }

  /// 900 gm wali variant — naam '(900 gm)' par khatam hota hai.
  bool get is900gmVariant => name.toLowerCase().trim().endsWith('(900 gm)');

  /// Flavour ka naam, packaging ke baghair — "Strawberry Filling (900 gm)"
  /// aur "Strawberry Filling" dono ka flavour "Strawberry Filling" hai.
  String get flavourName {
    if (!is900gmVariant) return name.trim();
    return name.substring(0, name.length - ' (900 gm)'.length).trimRight();
  }

  /// Naam bina aakhri '(...)' suffix ke — group ka flavour naam,
  /// kisi bhi packaging ke liye (jaise 'Strawberry Filling (900 gm)'
  /// -> 'Strawberry Filling').
  String get baseName {
    final n = name.trim();
    if (n.endsWith(')') && n.contains('(')) {
      return n.substring(0, n.lastIndexOf('(')).trimRight();
    }
    return n;
  }

  /// Big unit ka saaf lafzoun wala label — fillings par carton ki
  /// packing bhi likhi hoti hai ("Carton 2 x 5 kg"), baqi products
  /// par sirf big unit ka naam ("Carton" / "Bucket"). Saada text
  /// hi rakha hai — koi khaas nishaan (×, —) nahi, taake invoice
  /// par box/cross wala masla na aaye.
  String get bigUnitLabel {
    if (isFilling && hasBigUnit) {
      return is900gmVariant ? 'Carton $bigUnitSize x 900 gm' : 'Carton $bigUnitSize x 5 kg';
    }
    return bigUnitName ?? '';
  }

  /// Small unit ka saaf lafzoun wala label — fillings par packaging ka
  /// naam ("5 kg bucket" / "900 gm bottle"), baqi par piece word.
  String get smallUnitLabel {
    if (isFilling) return is900gmVariant ? '900 gm bottle' : '5 kg bucket';
    final w = pieceWord;
    return w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}';
  }

  /// This variant's packaging label — the stored value when set, else
  /// derived from name/detail (old data). Used in the packaging
  /// selector and on bills / rate lists.
  String get packagingLabel {
    if (packaging.trim().isNotEmpty) return packaging.trim();
    if (is900gmVariant) return '900 gm bottle';
    if (isFilling) return '5 kg bucket';
    if (detail.trim().isNotEmpty) return detail.trim();
    return smallUnitLabel;
  }

  /// Short packaging label for the selector chips: '5 kg', '900 gm',
  /// '1300 ml', 'Bucket' — first two words of the packaging label.
  String get packagingShort {
    final parts = packagingLabel.split(' ').where((w) => w.isNotEmpty).toList();
    if (parts.length <= 2) return packagingLabel;
    return '${parts[0]} ${parts[1]}';
  }

  /// Label for the small-unit stepper, e.g. Bottles / Buckets / Kg.
  String get smallLabel {
    final w = pieceWord;
    if (w == 'kg') return 'Kg';
    if (w == 'pc') return 'Pieces';
    return '${w[0].toUpperCase()}${w.substring(1)}s';
  }

  /// "12 bottles", "16 kg" — the small units in one big unit.
  String get oneBigUnitText => '$bigUnitSize ${_plural(pieceWord)}';

  /// Singular word for one piece of this product: bottle / bucket / unit / pc.
  String get pieceWord {
    // 900 gm pack: bottle hai, bucket nahi. Naam mein '900' ho to bottle.
    // Detail par poora '900 gm' check karo — 5 kg wali ke detail mein
    // '900 g chhoti packing' bhi likha hai, khaali '900' usay bhi
    // bottle bana deta (ghalat).
    final n = name.toLowerCase();
    if (n.contains('900')) return 'bottle';
    final d = detail.toLowerCase();
    if (d.contains('900 gm')) return 'bottle';
    final cat = category.trim().toLowerCase();
    if (cat == 'sauce') return 'bottle';
    if (cat == 'filling') return 'bucket';
    // Purana data jisme category khaali hai: detail se andaza lagao.
    if (d.contains('bottle')) return 'bottle';
    if (d.contains('bucket')) return 'bucket';
    final u = unit.trim();
    final ul = u.toLowerCase();
    if (u.isNotEmpty && ul != 'pc' && ul != 'piece' && ul != 'pieces') return u;
    return 'pc';
  }

  /// F4 (2026-12-18): document Quantity ka base unit — sauce jaisi
  /// bottle products bottles mein ginni jati hain; fillings (5 kg
  /// bucket aur 900 gm bottle dono) kg mein.
  bool get isBottleBase => pieceWord == 'bottle' && !isFilling;

  /// Ek base piece ka kg (kg-base products ke liye): 5 kg bucket = 5,
  /// 900 gm bottle = 0.9, Glazed Cherry/Khasta ke pieces khud kg
  /// hain = 1. Naam/packaging parse sirf aakhri fallback hai.
  double get baseKgPerPiece {
    if (isFilling) return is900gmVariant ? 0.9 : 5;
    if (name.toLowerCase().contains('glazed cherry')) return 1;
    if (pieceWord == 'kg') return 1;
    final s = '$packaging $detail $name'.toLowerCase();
    final gm = RegExp(r'(\d+(?:\.\d+)?)\s*(?:gm|g\b|gram)').firstMatch(s);
    if (gm != null) return (double.tryParse(gm.group(1)!) ?? 0) / 1000;
    final kg = RegExp(r'(\d+(?:\.\d+)?)\s*kg').firstMatch(s);
    if (kg != null) return double.tryParse(kg.group(1)!) ?? 0;
    return 0;
  }

  String _plural(String w) {
    if (w == 'pc' || w == 'kg') return w;
    if (w.endsWith('s')) return w;
    return '${w}s';
  }

  /// Formats any piece count in plain words, e.g. "5 carton",
  /// "5 carton + 3 bottles", "3 bucket + 2 kg", "7 bottles", "45 kg".
  String stockTextFor(int count) {
    final w = pieceWord;
    String pieces(int n) => n == 1 ? '1 $w' : '$n ${_plural(w)}';
    final big = bigUnitName;
    final size = bigUnitSize;
    if (big != null && size > 1) {
      final c = count ~/ size;
      final r = count % size;
      final bw = big.toLowerCase();
      if (r == 0) return '$c $bw';
      if (c == 0) return pieces(count);
      return '$c $bw + ${pieces(r)}';
    }
    return pieces(count);
  }

  /// Small-unit-only text, e.g. "13 bottles", "48 kg" — never split into
  /// big units. Used when the bill line is in small-unit mode.
  String smallQtyText(int count) {
    final w = pieceWord;
    return count == 1 ? '1 $w' : '$count ${_plural(w)}';
  }

  /// Quantity text in the chosen unit: big mode splits into big units
  /// ("3 bucket", "1 carton + 1 bottle"), small mode is plain base units.
  String qtyTextFor(int count, bool useBig) {
    if (!useBig) return smallQtyText(count);
    final big = bigUnitName;
    final size = bigUnitSize;
    if (big == null || size <= 1) return smallQtyText(count);
    final c = count ~/ size;
    final r = count % size;
    final bw = big.toLowerCase();
    if (r == 0) return '$c $bw';
    if (c == 0) return smallQtyText(count);
    return '$c $bw + ${r == 1 ? '1 $pieceWord' : '$r ${_plural(pieceWord)}'}';
  }

  /// Stock label stored forms se banta hai (build #11 change #5):
  /// cartons aur pieces jaise daale gaye waisay hi dikhte hain —
  /// total se overall conversion nahi hoti.
  String get stockLabel {
    final big = bigUnitName;
    if (big == null || bigUnitSize <= 1) return smallQtyText(pieces);
    final bw = big.toLowerCase();
    final parts = <String>[];
    if (cartons > 0) parts.add('$cartons $bw');
    if (pieces > 0) parts.add(pieces == 1 ? '1 $pieceWord' : '$pieces ${_plural(pieceWord)}');
    if (parts.isEmpty) return '0 ${_plural(pieceWord)}';
    return parts.join(' + ');
  }

  /// Is variant ki stock cost: is variant ka stock × is variant ki
  /// apni cost price. Har packaging ki cost alag hoti hai (900 gm
  /// bottle vs 5 kg bucket vs carton), is liye kabhi bhi aik flat
  /// product cost use nahi hoti — har variant apni cost se.
  double get stockCost => totalPieces * cost;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'price': price,
        'cost': cost,
        'wsPrice': wsPrice,
        'category': category,
        'unit': unit,
        'perCarton': perCarton,
        'detail': detail,
        'barcode': barcode,
        'packaging': packaging,
        'groupId': groupId,
        'cartons': cartons,
        'pieces': pieces,
      };

  factory Product.fromJson(Map<String, dynamic> j) => Product(
        id: (j['id'] ?? newId()).toString(),
        name: (j['name'] ?? '').toString(),
        // Seed-price quirk fix: the old backup format uses
        // salePrice/purchasePrice — accept both key spellings.
        price: (j['price'] as num?)?.toDouble() ??
            (j['salePrice'] as num?)?.toDouble() ??
            0,
        cost: (j['cost'] as num?)?.toDouble() ??
            (j['purchasePrice'] as num?)?.toDouble() ??
            0,
        wsPrice: (j['wsPrice'] as num?)?.toDouble() ?? 0,
        category: (j['category'] ?? '').toString(),
        unit: (j['unit'] ?? 'pc').toString(),
        perCarton: (j['perCarton'] as num?)?.toInt() ?? 1,
        detail: (j['detail'] ?? '').toString(),
        barcode: (j['barcode'] ?? '').toString(),
        packaging: (j['packaging'] ?? '').toString(),
        groupId: (j['groupId'] ?? '').toString(),
        cartons: (j['cartons'] as num?)?.toInt() ?? 0,
        pieces: (j['pieces'] as num?)?.toInt() ?? 0,
      );
}

/// Product list ki ek row: aam product akela, ya ek flavour jiski
/// kai packagings (5 kg bucket, 900 gm bottle, carton …) ek hi card
/// mein grouped hain. Grouping SIRF display ki hai — har variant ka
/// apna stock, price, cost aur barcode rehta hai; stock/cart/bill
/// hamesha variant par hota hai.
class ProductRow {
  /// All variants of this flavour, in list order. A single product
  /// has exactly one variant (itself).
  final List<Product> variants;
  const ProductRow({required this.variants});

  factory ProductRow.single(Product p) => ProductRow(variants: [p]);
  factory ProductRow.pair(Product primary, Product? gm900) =>
      ProductRow(variants: gm900 == null ? [primary] : [primary, gm900]);

  /// First variant — aam product par product khud; group par pehli
  /// packaging. Sirf 900 gm wali variant maujood ho to wohi primary
  /// hoti hai.
  Product get primary => variants.first;

  /// 900 gm wali variant — sirf tab jab group mein maujood ho.
  /// (Legacy filling API — nayi packaging wale groups mein null.)
  Product? get gm900 {
    for (final v in variants) {
      if (v.is900gmVariant) return v;
    }
    return null;
  }

  bool get hasBothVariants => variants.length > 1;
  bool get hasMultipleVariants => variants.length > 1;
  bool get isFillingGroup => primary.isFilling;
  String get flavour => primary.groupId.trim().isNotEmpty ? primary.baseName : primary.flavourName;

  /// Group key for the variant selector: explicit groupId when set,
  /// else the flavour name (legacy filling groups).
  String get groupKey =>
      primary.groupId.trim().isNotEmpty ? primary.groupId.trim() : flavour.toLowerCase();
}

/// Products ko display rows mein group karo: har flavour ek row
/// (jitni packagings hon, sab ek saath), baqi products aik-aik row.
/// Grouping pehle explicit groupId se hoti hai; purana data (groupId
/// khaali) fillings ke liye flavour naam se group hota hai.
/// List ki tartib waisi hi rehti hai — group us jagah aata hai jahan
/// us flavour ki pehli variant mili thi. Kisi flavour ki sirf ek
/// variant maujood ho to woh akeli row ban jati hai (selector nahi).
List<ProductRow> groupProductRows(List<Product> products) {
  final byGroup = <String, List<Product>>{};
  for (final p in products) {
    final g = p.groupId.trim();
    if (g.isEmpty) continue;
    byGroup.putIfAbsent(g, () => []).add(p);
  }
  final fiveKg = <String, Product>{};
  final nineHundred = <String, Product>{};
  for (final p in products) {
    if (!p.isFilling || p.groupId.trim().isNotEmpty) continue;
    if (p.is900gmVariant) {
      nineHundred[p.flavourName.toLowerCase()] = p;
    } else {
      fiveKg[p.flavourName.toLowerCase()] = p;
    }
  }
  final seen = <String>{};
  final rows = <ProductRow>[];
  for (final p in products) {
    final g = p.groupId.trim();
    if (g.isNotEmpty) {
      final key = 'g:$g';
      if (seen.contains(key)) continue;
      seen.add(key);
      rows.add(ProductRow(variants: byGroup[g]!));
      continue;
    }
    if (!p.isFilling) {
      rows.add(ProductRow.single(p));
      continue;
    }
    final key = p.flavourName.toLowerCase();
    if (seen.contains(key)) continue;
    seen.add(key);
    final kg5 = fiveKg[key];
    rows.add(ProductRow.pair(kg5 ?? nineHundred[key]!, kg5 != null ? nineHundred[key] : null));
  }
  return rows;
}

class SaleItem {
  String productId;
  String name;
  int qtyPieces;
  double price; // sale price snapshot
  double cost; // cost snapshot
  /// Packaging snapshot for documents (e.g. '5 kg bucket', 'Carton').
  String packaging;
  /// Weight label snapshot for quotation/invoice rows (e.g. '10kg',
  /// '12 Bottle', '100KG').
  String weightLabel;
  /// Quantity label snapshot as sold (e.g. '2 Carton', '6kg', '5 pieces').
  String qtyLabel;

  SaleItem({
    required this.productId,
    required this.name,
    this.qtyPieces = 0,
    this.price = 0,
    this.cost = 0,
    this.packaging = '',
    this.weightLabel = '',
    this.qtyLabel = '',
  });

  Map<String, dynamic> toJson() => {
        'productId': productId,
        'name': name,
        'qtyPieces': qtyPieces,
        'price': price,
        'cost': cost,
        'packaging': packaging,
        'weightLabel': weightLabel,
        'qtyLabel': qtyLabel,
      };

  factory SaleItem.fromJson(Map<String, dynamic> j) => SaleItem(
        productId: (j['productId'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        qtyPieces: (j['qtyPieces'] as num?)?.toInt() ?? 0,
        price: (j['price'] as num?)?.toDouble() ?? 0,
        cost: (j['cost'] as num?)?.toDouble() ?? 0,
        packaging: (j['packaging'] ?? '').toString(),
        weightLabel: (j['weightLabel'] ?? '').toString(),
        qtyLabel: (j['qtyLabel'] ?? '').toString(),
      );
}

/// Document (invoice/quotation) ki ek table line — F4 conversion ke
/// baad: Quantity base unit mein, Unit Price per base unit, Amount
/// hamesha source line total ke barabar (rounding Amount ko kabhi
/// nahi badalti).
class DocItemLine {
  final String name;
  final String qtyText;
  final double baseQty;
  final double unitPrice;
  final double amount;
  const DocItemLine({
    required this.name,
    required this.qtyText,
    required this.baseQty,
    required this.unitPrice,
    required this.amount,
  });
}

/// Base quantity ka saaf number: 20, 10.8, 0.9 (fazool decimal nahi).
String fmtBaseQty(double v) {
  final r = (v * 10).round() / 10;
  if (r == r.roundToDouble()) return '${r.round()}';
  return r.toStringAsFixed(1);
}

/// Product na mile (delete/manual row) to item ke snapshot se andaza:
/// naam mein sauce = bottles; packaging/naam se kg factor.
({bool bottleBase, double kgFactor}) _snapshotBase(SaleItem item) {
  final n = item.name.toLowerCase();
  if (n.contains('sauce')) return (bottleBase: true, kgFactor: 0);
  if (n.contains('filling')) {
    return (bottleBase: false, kgFactor: n.contains('900') ? 0.9 : 5);
  }
  final s = '${item.packaging} ${item.name}'.toLowerCase();
  final gm = RegExp(r'(\d+(?:\.\d+)?)\s*(?:gm|g\b|gram)').firstMatch(s);
  if (gm != null) {
    return (bottleBase: false, kgFactor: (double.tryParse(gm.group(1)!) ?? 0) / 1000);
  }
  final kg = RegExp(r'(\d+(?:\.\d+)?)\s*kg').firstMatch(s);
  if (kg != null) {
    return (bottleBase: false, kgFactor: double.tryParse(kg.group(1)!) ?? 0);
  }
  return (bottleBase: false, kgFactor: 0);
}

/// Ek SaleItem ko base-unit line mein badlo. [quotation] true ho to
/// qtyPieces pehle se base quantity hai (kg/bottles) — weightLabel ka
/// number asal quantity hai (10.8kg jaisi fractional bhi).
({String qtyText, double baseQty, double unitPrice, double amount, String mergeKey})
    _convertItem(SaleItem item, Product? p, {required bool quotation}) {
  final amount = item.qtyPieces * item.price;
  final base = p != null
      ? (bottleBase: p.isBottleBase, kgFactor: p.baseKgPerPiece)
      : _snapshotBase(item);
  final key0 = item.productId.isNotEmpty ? item.productId : item.name.toLowerCase();
  if (base.bottleBase) {
    var bottles = item.qtyPieces.toDouble();
    if (quotation) {
      final m = RegExp(r'\d+(?:\.\d+)?').firstMatch(item.weightLabel);
      final w = m == null ? 0.0 : (double.tryParse(m.group(0)!) ?? 0);
      if (w > 0) bottles = w;
    }
    final unit = bottles > 0 ? amount / bottles : item.price;
    return (
      qtyText: '${fmtBaseQty(bottles)} ${bottles == 1 ? 'bottle' : 'bottles'}',
      baseQty: bottles,
      unitPrice: unit,
      amount: amount,
      mergeKey: '$key0|b|${unit.toStringAsFixed(2)}',
    );
  }
  if (base.kgFactor > 0) {
    var kg = quotation ? item.qtyPieces.toDouble() : item.qtyPieces * base.kgFactor;
    if (quotation) {
      final m = RegExp(r'\d+(?:\.\d+)?').firstMatch(item.weightLabel);
      final w = m == null ? 0.0 : (double.tryParse(m.group(0)!) ?? 0);
      if (w > 0) kg = w;
    }
    final unit = kg > 0 ? amount / kg : item.price;
    return (
      qtyText: '${fmtBaseQty(kg)} kg',
      baseQty: kg,
      unitPrice: unit,
      amount: amount,
      mergeKey: '$key0|kg|${unit.toStringAsFixed(2)}',
    );
  }
  // Base unit maloom nahi — purana label/price jaisa hai waisa.
  return (
    qtyText: item.qtyLabel.isNotEmpty ? item.qtyLabel : '${item.qtyPieces}',
    baseQty: item.qtyPieces.toDouble(),
    unitPrice: item.price,
    amount: amount,
    mergeKey: '$key0|raw|${item.price.toStringAsFixed(2)}',
  );
}

/// Invoice lines (F1+F4): Item Description sirf product naam,
/// Quantity base unit mein converted, ek hi product ki mukhtalif
/// packaging wali lines ek ho jati hain jab per-base-unit price
/// barabar ho; price mukhtalif ho to lines alag rehti hain taake
/// Amount bilkul exact rahe.
List<DocItemLine> invoiceDocLines(
    List<SaleItem> items, Product? Function(String id) findProduct) {
  final order = <String>[];
  final byKey = <String, ({String name, String qtyText, double baseQty, double amount, String kind})>{};
  for (final item in items) {
    final c = _convertItem(item, findProduct(item.productId), quotation: false);
    final kind = c.mergeKey.split('|')[1];
    final existing = byKey[c.mergeKey];
    if (existing == null) {
      order.add(c.mergeKey);
      byKey[c.mergeKey] = (
        name: item.name,
        qtyText: c.qtyText,
        baseQty: c.baseQty,
        amount: c.amount,
        kind: kind,
      );
    } else {
      final bq = existing.baseQty + c.baseQty;
      byKey[c.mergeKey] = (
        name: existing.name,
        qtyText: kind == 'b'
            ? '${fmtBaseQty(bq)} ${bq == 1 ? 'bottle' : 'bottles'}'
            : (kind == 'kg' ? '${fmtBaseQty(bq)} kg' : fmtBaseQty(bq)),
        baseQty: bq,
        amount: existing.amount + c.amount,
        kind: kind,
      );
    }
  }
  return [
    for (final k in order)
      DocItemLine(
        name: byKey[k]!.name,
        qtyText: byKey[k]!.qtyText,
        baseQty: byKey[k]!.baseQty,
        unitPrice: byKey[k]!.baseQty > 0
            ? byKey[k]!.amount / byKey[k]!.baseQty
            : 0,
        amount: byKey[k]!.amount,
      ),
  ];
}

/// Quotation lines (F4): rows jaisi enter ki gayi waisi hi rehti
/// hain; Weight Bucket total kg (bottle products par total bottles),
/// Rate/KG per-kg rate (bottle products par per-bottle rate).
List<DocItemLine> quotationDocLines(
    List<SaleItem> items, Product? Function(String id) findProduct) {
  return [
    for (final item in items)
      () {
        final c = _convertItem(item, findProduct(item.productId), quotation: true);
        return DocItemLine(
          name: item.name,
          qtyText: c.qtyText,
          baseQty: c.baseQty,
          unitPrice: c.unitPrice,
          amount: c.amount,
        );
      }(),
  ];
}

class Sale {
  String id;
  String number; // BILL-0001 / INV-0001 / QTN-0001
  String type; // bill | invoice | quotation
  String date; // YYYY-MM-DD
  String customerName;
  String customerPhone;
  String customerId;
  List<SaleItem> items;
  double discount;
  double paid;
  double total;
  double costTotal;
  /// Delivery status — 'pending' | 'delivered'. Bills/invoices par
  /// one-tap chip se badalta hai; quotations par istemal nahi hota.
  String delivery;

  /// Invoice template fields (build #11): P.O Number + Bill To address.
  String poNumber;
  String customerAddress;
  /// Quotation validity text (template Term and Condition — Validity row
  /// is editable per quotation; empty = template default text).
  String validity;

  Sale({
    required this.id,
    required this.number,
    required this.type,
    required this.date,
    this.customerName = '',
    this.customerPhone = '',
    this.customerId = '',
    List<SaleItem>? items,
    this.discount = 0,
    this.paid = 0,
    this.total = 0,
    this.costTotal = 0,
    this.delivery = 'pending',
    this.poNumber = '',
    this.customerAddress = '',
    this.validity = '',
  }) : items = items ?? [];

  Map<String, dynamic> toJson() => {
        'id': id,
        'number': number,
        'type': type,
        'date': date,
        'customerName': customerName,
        'customerPhone': customerPhone,
        'customerId': customerId,
        'items': items.map((e) => e.toJson()).toList(),
        'discount': discount,
        'paid': paid,
        'total': total,
        'costTotal': costTotal,
        'delivery': delivery,
        'poNumber': poNumber,
        'customerAddress': customerAddress,
        'validity': validity,
      };

  factory Sale.fromJson(Map<String, dynamic> j) => Sale(
        id: (j['id'] ?? newId()).toString(),
        number: (j['number'] ?? '').toString(),
        type: (j['type'] ?? 'bill').toString(),
        date: (j['date'] ?? todayStr()).toString(),
        customerName: (j['customerName'] ?? '').toString(),
        customerPhone: (j['customerPhone'] ?? '').toString(),
        customerId: (j['customerId'] ?? '').toString(),
        items: ((j['items'] as List?) ?? [])
            .map((e) => SaleItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        discount: (j['discount'] as num?)?.toDouble() ?? 0,
        paid: (j['paid'] as num?)?.toDouble() ?? 0,
        total: (j['total'] as num?)?.toDouble() ?? 0,
        costTotal: (j['costTotal'] as num?)?.toDouble() ?? 0,
        delivery: (j['delivery'] ?? 'pending').toString(),
        poNumber: (j['poNumber'] ?? '').toString(),
        customerAddress: (j['customerAddress'] ?? '').toString(),
        validity: (j['validity'] ?? '').toString(),
      );
}

class LedgerEntry {
  String id;
  String date;
  /// udhaar | payment | discount | extra. Discount kam karta hai
  /// (balance −), extra barhata hai (balance +) — payment ki tarah
  /// discount bhi baqaya kam karta hai, extra udhaar ki tarah barhata hai.
  String type; // udhaar | payment | discount | extra
  double amount;
  String note;
  String saleId;
  /// Payment ka tareeqa: Cash / JazzCash / Bank Transfer (sirf payment
  /// entries par; baqi entries par khaali).
  String method;
  /// Ledger columns (build #11): Description ka product naam, Quantity
  /// label (jis hisaab se bheja — '6kg', '2 Carton'), Price per KG.
  String productName;
  String quantityLabel;
  double pricePerKg;

  /// True jab entry balance barhati hai (udhaar ya extra).
  bool get addsToBalance => type == 'udhaar' || type == 'extra';

  LedgerEntry({
    required this.id,
    required this.date,
    required this.type,
    this.amount = 0,
    this.note = '',
    this.saleId = '',
    this.method = '',
    this.productName = '',
    this.quantityLabel = '',
    this.pricePerKg = 0,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'type': type,
        'amount': amount,
        'note': note,
        'saleId': saleId,
        'method': method,
        'productName': productName,
        'quantityLabel': quantityLabel,
        'pricePerKg': pricePerKg,
      };

  factory LedgerEntry.fromJson(Map<String, dynamic> j) => LedgerEntry(
        id: (j['id'] ?? newId()).toString(),
        date: (j['date'] ?? todayStr()).toString(),
        type: (j['type'] ?? 'udhaar').toString(),
        amount: (j['amount'] as num?)?.toDouble() ?? 0,
        note: (j['note'] ?? '').toString(),
        saleId: (j['saleId'] ?? '').toString(),
        method: (j['method'] ?? '').toString(),
        productName: (j['productName'] ?? '').toString(),
        quantityLabel: (j['quantityLabel'] ?? '').toString(),
        pricePerKg: (j['pricePerKg'] as num?)?.toDouble() ?? 0,
      );
}

class Customer {
  String id;
  String name;
  String phone;
  /// Bill To address (invoice template) — khaali ho sakta hai.
  String address;
  /// Credit limit (Rs) — 0 = koi limit nahi. Naya bill is limit se
  /// zyada udhaar banaye to bill save nahi hota.
  double creditLimit;
  List<LedgerEntry> entries;
  /// Is customer ke apne rates: productId -> sale price (per base
  /// unit). Har customer ka rate alag hota hai — bill/invoice/
  /// quotation banate waqt price badli jaye to wo rate yahan save
  /// ho jata hai, aur agli dafa usi customer ke bill mein khud
  /// lag jata hai. Cost price is se kabhi nahi badalti.
  Map<String, double> rates;

  Customer({required this.id, required this.name, this.phone = '', this.address = '', this.creditLimit = 0, List<LedgerEntry>? entries, Map<String, double>? rates})
      : entries = entries ?? [],
        rates = rates ?? {};

  double get balance {
    var b = 0.0;
    for (final e in entries) {
      b += e.addsToBalance ? e.amount : -e.amount;
    }
    return b;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'phone': phone,
        'address': address,
        'creditLimit': creditLimit,
        'entries': entries.map((e) => e.toJson()).toList(),
        'rates': rates,
      };

  factory Customer.fromJson(Map<String, dynamic> j) => Customer(
        id: (j['id'] ?? newId()).toString(),
        name: (j['name'] ?? '').toString(),
        phone: (j['phone'] ?? '').toString(),
        address: (j['address'] ?? '').toString(),
        creditLimit: (j['creditLimit'] as num?)?.toDouble() ?? 0,
        entries: ((j['entries'] as List?) ?? [])
            .map((e) => LedgerEntry.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        rates: ((j['rates'] as Map?) ?? {}).map(
          (k, v) => MapEntry(k.toString(), (v as num?)?.toDouble() ?? 0),
        ),
      );
}

class Expense {
  String id;
  String category;
  double amount;
  String date;
  String note;
  /// Build #11: register (tab) id — 'petrol', 'purchase', 'electricity',
  /// 'gas', 'cargo', 'mess', 'others', 'store', 'transport' ya custom
  /// tab ki id. Purani entries par khaali (migration mein 'others').
  String registerId;
  /// Paid Channel: 'Cash' | 'Online' | '' (purani entries).
  String paidChannel;
  /// Register ke baqi columns ki values (column naam -> value).
  Map<String, String> values;

  Expense({
    required this.id,
    required this.category,
    this.amount = 0,
    required this.date,
    this.note = '',
    this.registerId = '',
    this.paidChannel = '',
    Map<String, String>? values,
  }) : values = values ?? {};

  Map<String, dynamic> toJson() => {
        'id': id,
        'category': category,
        'amount': amount,
        'date': date,
        'note': note,
        'registerId': registerId,
        'paidChannel': paidChannel,
        'values': values,
      };

  factory Expense.fromJson(Map<String, dynamic> j) => Expense(
        id: (j['id'] ?? newId()).toString(),
        category: (j['category'] ?? 'Deegar').toString(),
        amount: (j['amount'] as num?)?.toDouble() ?? 0,
        date: (j['date'] ?? todayStr()).toString(),
        note: (j['note'] ?? '').toString(),
        registerId: (j['registerId'] ?? '').toString(),
        paidChannel: (j['paidChannel'] ?? '').toString(),
        values: ((j['values'] as Map?) ?? {})
            .map((k, v) => MapEntry(k.toString(), v.toString())),
      );
}

/// Gilgit Work ki ek entry (build #11): ek date par worker ka kaam kg
/// mein — Machine column ya Chanti column (jis type ka kaam kiya).
/// Payment ka koi hissa nahi (Answer A — payment removed).
/// Purani 'work'/'payment' entries migration mein: work ka kg Machine
/// mein chala jata hai, payment entries hata di jati hain.
class WorkerEntry {
  String id;
  String date;
  String type; // hamesha 'work' (purana field, compat ke liye)
  double kg; // purana total (compat) — machineKg + chantiKg
  double rate; // purana field (compat, istemal nahi hota)
  double amount; // purana field (compat, istemal nahi hota)
  String note;
  double machineKg;
  double chantiKg;

  WorkerEntry({
    required this.id,
    required this.date,
    this.type = 'work',
    this.kg = 0,
    this.rate = 0,
    this.amount = 0,
    this.note = '',
    this.machineKg = 0,
    this.chantiKg = 0,
  });

  double get totalKg => machineKg + chantiKg;

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'type': type,
        'kg': totalKg,
        'rate': rate,
        'amount': amount,
        'note': note,
        'machineKg': machineKg,
        'chantiKg': chantiKg,
      };

  factory WorkerEntry.fromJson(Map<String, dynamic> j) {
    final m = (j['machineKg'] as num?)?.toDouble();
    final c = (j['chantiKg'] as num?)?.toDouble();
    final legacyKg = (j['kg'] as num?)?.toDouble() ?? 0;
    return WorkerEntry(
      id: (j['id'] ?? newId()).toString(),
      date: (j['date'] ?? todayStr()).toString(),
      type: 'work',
      kg: legacyKg,
      rate: (j['rate'] as num?)?.toDouble() ?? 0,
      amount: (j['amount'] as num?)?.toDouble() ?? 0,
      note: (j['note'] ?? '').toString(),
      machineKg: m ?? legacyKg,
      chantiKg: c ?? 0,
    );
  }
}

/// Gilgit Work ka worker (Chanti and Machine Updates): har worker ka
/// apna tab, Date | Machine | Chanti entries, Total Weight.
class Worker {
  String id;
  String name;
  /// Purana field (compat) — Gilgit Work mein rate/payment nahi hai.
  double ratePerKg;
  List<WorkerEntry> entries;

  Worker({required this.id, required this.name, this.ratePerKg = 0, List<WorkerEntry>? entries})
      : entries = entries ?? [];

  double get totalKg => entries.fold(0.0, (s, e) => s + e.totalKg);
  double get totalMachine => entries.fold(0.0, (s, e) => s + e.machineKg);
  double get totalChanti => entries.fold(0.0, (s, e) => s + e.chantiKg);
  double kgInMonth(String month) => entries
      .where((e) => e.date.startsWith(month))
      .fold(0.0, (s, e) => s + e.totalKg);
  double machineInMonth(String month) => entries
      .where((e) => e.date.startsWith(month))
      .fold(0.0, (s, e) => s + e.machineKg);
  double chantiInMonth(String month) => entries
      .where((e) => e.date.startsWith(month))
      .fold(0.0, (s, e) => s + e.chantiKg);

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'ratePerKg': ratePerKg,
        'entries': entries.map((e) => e.toJson()).toList(),
      };

  factory Worker.fromJson(Map<String, dynamic> j) => Worker(
        id: (j['id'] ?? newId()).toString(),
        name: (j['name'] ?? '').toString(),
        ratePerKg: (j['ratePerKg'] as num?)?.toDouble() ?? 0,
        // Answer A: purani payment entries load par hata di jati hain.
        entries: ((j['entries'] as List?) ?? [])
            .where((e) => (e as Map)['type'] != 'payment')
            .map((e) => WorkerEntry.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

class StockMove {
  String id;
  String productId;
  String productName;
  String date;
  String type; // in | out
  int qtyPieces;
  String note;
  /// Build #11: outgoing (invoice/bill) entries par amount — kitne
  /// paison mein gaya. Stock-in par 0 (price nahi aati).
  double amount;
  /// Stock kis form mein aaya/gaya: 'Carton' | 'Bucket' | 'Piece' |
  /// packaging label. formQty usi form ki quantity hai (conversion
  /// nahi hoti).
  String formLabel;
  int formQty;

  StockMove({
    required this.id,
    required this.productId,
    required this.productName,
    required this.date,
    required this.type,
    this.qtyPieces = 0,
    this.note = '',
    this.amount = 0,
    this.formLabel = '',
    this.formQty = 0,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'productId': productId,
        'productName': productName,
        'date': date,
        'type': type,
        'qtyPieces': qtyPieces,
        'note': note,
        'amount': amount,
        'formLabel': formLabel,
        'formQty': formQty,
      };

  factory StockMove.fromJson(Map<String, dynamic> j) => StockMove(
        id: (j['id'] ?? newId()).toString(),
        productId: (j['productId'] ?? '').toString(),
        productName: (j['productName'] ?? '').toString(),
        date: (j['date'] ?? todayStr()).toString(),
        type: (j['type'] ?? 'in').toString(),
        qtyPieces: (j['qtyPieces'] as num?)?.toInt() ?? 0,
        note: (j['note'] ?? '').toString(),
        amount: (j['amount'] as num?)?.toDouble() ?? 0,
        formLabel: (j['formLabel'] ?? '').toString(),
        formQty: (j['formQty'] as num?)?.toInt() ?? 0,
      );
}

/// Arif Account — Amount Transfer tab ki entry (amount_to_arif.xlsx:
/// S.No | Date | Transfer From/To | Amount Paid).
class ArifTransfer {
  String id;
  String date;
  String fromName;
  String toName;
  double amount;
  String channel; // Cash | Online
  String remarks;

  ArifTransfer({
    required this.id,
    required this.date,
    this.fromName = '',
    this.toName = '',
    this.amount = 0,
    this.channel = 'Cash',
    this.remarks = '',
  });

  String get fromTo => '$fromName to $toName';

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'fromName': fromName,
        'toName': toName,
        'amount': amount,
        'channel': channel,
        'remarks': remarks,
      };

  factory ArifTransfer.fromJson(Map<String, dynamic> j) => ArifTransfer(
        id: (j['id'] ?? newId()).toString(),
        date: (j['date'] ?? todayStr()).toString(),
        fromName: (j['fromName'] ?? '').toString(),
        toName: (j['toName'] ?? '').toString(),
        amount: (j['amount'] as num?)?.toDouble() ?? 0,
        channel: (j['channel'] ?? 'Cash').toString(),
        remarks: (j['remarks'] ?? '').toString(),
      );
}

/// Arif Weight Summary ki row (Transfer(2026) sheet: S.No | Description
/// | Amount Transfer to Arif | Weight | Amount).
class ArifSummaryRow {
  String id;
  String description;
  double transferAmount;
  double weightKg;
  double amount;

  ArifSummaryRow({
    required this.id,
    this.description = '',
    this.transferAmount = 0,
    this.weightKg = 0,
    this.amount = 0,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'description': description,
        'transferAmount': transferAmount,
        'weightKg': weightKg,
        'amount': amount,
      };

  factory ArifSummaryRow.fromJson(Map<String, dynamic> j) => ArifSummaryRow(
        id: (j['id'] ?? newId()).toString(),
        description: (j['description'] ?? '').toString(),
        transferAmount: (j['transferAmount'] as num?)?.toDouble() ?? 0,
        weightKg: (j['weightKg'] as num?)?.toDouble() ?? 0,
        amount: (j['amount'] as num?)?.toDouble() ?? 0,
      );
}

/// Arif Report ki rozana entry (Arif_Report.xlsx: S.No | Day | Date |
/// Weight (kg) | Status).
class ArifReportEntry {
  String id;
  String date;
  double weightKg;
  String status;

  ArifReportEntry({
    required this.id,
    required this.date,
    this.weightKg = 0,
    this.status = 'Report received',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'weightKg': weightKg,
        'status': status,
      };

  factory ArifReportEntry.fromJson(Map<String, dynamic> j) => ArifReportEntry(
        id: (j['id'] ?? newId()).toString(),
        date: (j['date'] ?? todayStr()).toString(),
        weightKg: (j['weightKg'] as num?)?.toDouble() ?? 0,
        status: (j['status'] ?? 'Report received').toString(),
      );
}

/// User ka banaya hua custom tab (Expenses "New Tab" / Arif new tab):
/// naam + user ke choose kiye hue columns.
class CustomTab {
  String id;
  String name;
  String scope; // 'expense' | 'arif'
  List<String> columns;

  CustomTab({
    required this.id,
    required this.name,
    this.scope = 'expense',
    List<String>? columns,
  }) : columns = columns ?? [];

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'scope': scope,
        'columns': columns,
      };

  factory CustomTab.fromJson(Map<String, dynamic> j) => CustomTab(
        id: (j['id'] ?? newId()).toString(),
        name: (j['name'] ?? '').toString(),
        scope: (j['scope'] ?? 'expense').toString(),
        columns: ((j['columns'] as List?) ?? []).map((e) => e.toString()).toList(),
      );
}

/// Arif custom tab ki entry (generic columns).
class ArifTabEntry {
  String id;
  String tabId;
  String date;
  Map<String, String> values;
  double amount;

  ArifTabEntry({
    required this.id,
    required this.tabId,
    required this.date,
    Map<String, String>? values,
    this.amount = 0,
  }) : values = values ?? {};

  Map<String, dynamic> toJson() => {
        'id': id,
        'tabId': tabId,
        'date': date,
        'values': values,
        'amount': amount,
      };

  factory ArifTabEntry.fromJson(Map<String, dynamic> j) => ArifTabEntry(
        id: (j['id'] ?? newId()).toString(),
        tabId: (j['tabId'] ?? '').toString(),
        date: (j['date'] ?? todayStr()).toString(),
        values: ((j['values'] as Map?) ?? {})
            .map((k, v) => MapEntry(k.toString(), v.toString())),
        amount: (j['amount'] as num?)?.toDouble() ?? 0,
      );
}

/// Monthly report aggregate, computed by AppState.reportFor().
class ReportData {
  final String month;
  final double totalSale;
  final double totalCost;
  final double gross;
  /// Gross profit on money already received (paid sales).
  final double grossRealised;
  /// Gross profit still waiting on udhaar (unpaid) sales.
  final double grossPending;
  final double totalExp;
  final double net;
  /// Realised net: realised gross − kharchay. The pending profit is NOT
  /// in this number — it only becomes real when the customer pays.
  final double netRealised;
  final double due;
  final bool noCost;
  final List<Map<String, dynamic>> perProd;
  final List<Expense> exps;
  final int billsCount;
  final int quotsCount;

  ReportData({
    required this.month,
    this.totalSale = 0,
    this.totalCost = 0,
    this.gross = 0,
    this.grossRealised = 0,
    this.grossPending = 0,
    this.totalExp = 0,
    this.net = 0,
    this.netRealised = 0,
    this.due = 0,
    this.noCost = false,
    List<Map<String, dynamic>>? perProd,
    List<Expense>? exps,
    this.billsCount = 0,
    this.quotsCount = 0,
  })  : perProd = perProd ?? [],
        exps = exps ?? [];
}

class Counters {
  int bill;
  int invoice;
  int quotation;

  Counters({this.bill = 0, this.invoice = 0, this.quotation = 0});

  Map<String, dynamic> toJson() => {'bill': bill, 'invoice': invoice, 'quotation': quotation};

  factory Counters.fromJson(Map<String, dynamic>? j) => Counters(
        bill: (j?['bill'] as num?)?.toInt() ?? 0,
        invoice: (j?['invoice'] as num?)?.toInt() ?? 0,
        quotation: (j?['quotation'] as num?)?.toInt() ?? 0,
      );
}

class AppDb {
  List<Product> products;
  List<Sale> sales;
  List<Customer> customers;
  List<Expense> expenses;
  List<StockMove> movements;
  List<Worker> workers;
  Counters counters;
  /// Arif Account (build #11).
  List<ArifTransfer> arifTransfers;
  List<ArifSummaryRow> arifSummary;
  List<ArifReportEntry> arifReports;
  List<ArifTabEntry> arifTabEntries;
  /// User ke banaye custom tabs (Expenses + Arif).
  List<CustomTab> customTabs;
  /// Company profile (name, phones, email, website, barcode prefix).
  /// Cloud sync ke saath har device par same rehta hai.
  CompanyProfile profile;

  AppDb({
    List<Product>? products,
    List<Sale>? sales,
    List<Customer>? customers,
    List<Expense>? expenses,
    List<StockMove>? movements,
    List<Worker>? workers,
    Counters? counters,
    List<ArifTransfer>? arifTransfers,
    List<ArifSummaryRow>? arifSummary,
    List<ArifReportEntry>? arifReports,
    List<ArifTabEntry>? arifTabEntries,
    List<CustomTab>? customTabs,
    CompanyProfile? profile,
  })  : products = products ?? [],
        sales = sales ?? [],
        customers = customers ?? [],
        expenses = expenses ?? [],
        movements = movements ?? [],
        workers = workers ?? [],
        counters = counters ?? Counters(),
        arifTransfers = arifTransfers ?? [],
        arifSummary = arifSummary ?? [],
        arifReports = arifReports ?? [],
        arifTabEntries = arifTabEntries ?? [],
        customTabs = customTabs ?? [],
        profile = profile ?? CompanyProfile.defaults();

  Map<String, dynamic> toJson() => {
        'products': products.map((e) => e.toJson()).toList(),
        'sales': sales.map((e) => e.toJson()).toList(),
        'customers': customers.map((e) => e.toJson()).toList(),
        'expenses': expenses.map((e) => e.toJson()).toList(),
        'movements': movements.map((e) => e.toJson()).toList(),
        'workers': workers.map((e) => e.toJson()).toList(),
        'counters': counters.toJson(),
        'arifTransfers': arifTransfers.map((e) => e.toJson()).toList(),
        'arifSummary': arifSummary.map((e) => e.toJson()).toList(),
        'arifReports': arifReports.map((e) => e.toJson()).toList(),
        'arifTabEntries': arifTabEntries.map((e) => e.toJson()).toList(),
        'customTabs': customTabs.map((e) => e.toJson()).toList(),
        'profile': profile.toJson(),
      };

  factory AppDb.fromJson(Map<String, dynamic> j) => AppDb(
        products: ((j['products'] as List?) ?? [])
            .map((e) => Product.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        sales: ((j['sales'] as List?) ?? [])
            .map((e) => Sale.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        customers: ((j['customers'] as List?) ?? [])
            .map((e) => Customer.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        expenses: ((j['expenses'] as List?) ?? [])
            .map((e) => Expense.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        movements: ((j['movements'] as List?) ?? [])
            .map((e) => StockMove.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        workers: ((j['workers'] as List?) ?? [])
            .map((e) => Worker.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        counters: Counters.fromJson(j['counters'] as Map<String, dynamic>?),
        arifTransfers: ((j['arifTransfers'] as List?) ?? [])
            .map((e) => ArifTransfer.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        arifSummary: ((j['arifSummary'] as List?) ?? [])
            .map((e) => ArifSummaryRow.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        arifReports: ((j['arifReports'] as List?) ?? [])
            .map((e) => ArifReportEntry.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        arifTabEntries: ((j['arifTabEntries'] as List?) ?? [])
            .map((e) => ArifTabEntry.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        customTabs: ((j['customTabs'] as List?) ?? [])
            .map((e) => CustomTab.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        profile: CompanyProfile.fromJson(j['profile'] as Map<String, dynamic>?),
      );

  /// Normalize an imported backup into the standalone schema.
  /// Handles BOTH the standalone format and the fullstack backup format:
  /// fullstack products carry `stockQty` (total pieces) and `saleItems` /
  /// `ledgerEntries` / `stockMovements` are separate top-level lists joined
  /// by saleId / customerId / productId.
  static AppDb normalizeImport(Map<String, dynamic> raw) {
    final db = AppDb();

    // --- products ---
    for (final e in (raw['products'] as List? ?? [])) {
      final j = Map<String, dynamic>.from(e as Map);
      final p = Product.fromJson(j);
      // Fullstack backup: stock given as total pieces in `stockQty`.
      if (j.containsKey('stockQty') && !j.containsKey('cartons')) {
        p.totalPieces = (j['stockQty'] as num?)?.toInt() ?? 0;
      }
      // Fullstack uses `piecesPerCarton` instead of `perCarton`.
      if (j.containsKey('piecesPerCarton')) {
        p.perCarton = (j['piecesPerCarton'] as num?)?.toInt() ?? 1;
        if (j.containsKey('stockQty')) {
          p.totalPieces = (j['stockQty'] as num?)?.toInt() ?? 0;
        }
      }
      db.products.add(p);
    }

    // --- sales (standalone: items embedded; fullstack: saleItems list) ---
    final saleItemsBySale = <String, List<Map<String, dynamic>>>{};
    for (final e in (raw['saleItems'] as List? ?? [])) {
      final j = Map<String, dynamic>.from(e as Map);
      final sid = (j['saleId'] ?? '').toString();
      saleItemsBySale.putIfAbsent(sid, () => []).add(j);
    }
    for (final e in (raw['sales'] as List? ?? [])) {
      final j = Map<String, dynamic>.from(e as Map);
      final sale = Sale.fromJson(j);
      final extra = saleItemsBySale[sale.id];
      if (extra != null && sale.items.isEmpty) {
        sale.items = extra.map((it) {
          final p = db.products.where((x) => x.id == (it['productId'] ?? '').toString()).firstOrNull;
          return SaleItem(
            productId: (it['productId'] ?? '').toString(),
            name: (it['name'] ?? p?.name ?? '').toString(),
            qtyPieces: (it['qtyPieces'] as num?)?.toInt() ?? (it['quantity'] as num?)?.toInt() ?? 0,
            price: (it['price'] as num?)?.toDouble() ?? p?.price ?? 0,
            cost: (it['cost'] as num?)?.toDouble() ?? p?.cost ?? 0,
          );
        }).toList();
      }
      db.sales.add(sale);
    }

    // --- customers + ledger entries ---
    final entriesByCustomer = <String, List<Map<String, dynamic>>>{};
    for (final e in (raw['ledgerEntries'] as List? ?? [])) {
      final j = Map<String, dynamic>.from(e as Map);
      final cid = (j['customerId'] ?? '').toString();
      entriesByCustomer.putIfAbsent(cid, () => []).add(j);
    }
    for (final e in (raw['customers'] as List? ?? [])) {
      final j = Map<String, dynamic>.from(e as Map);
      final c = Customer.fromJson(j);
      final extra = entriesByCustomer[c.id];
      if (extra != null && c.entries.isEmpty) {
        c.entries = extra.map((it) => LedgerEntry.fromJson(it)).toList();
      }
      db.customers.add(c);
    }

    // --- expenses ---
    for (final e in (raw['expenses'] as List? ?? [])) {
      db.expenses.add(Expense.fromJson(Map<String, dynamic>.from(e as Map)));
    }

    // --- stock movements (standalone: `movements`; fullstack: `stockMovements`) ---
    final moves = (raw['movements'] as List?) ?? (raw['stockMovements'] as List?) ?? [];
    for (final e in moves) {
      db.movements.add(StockMove.fromJson(Map<String, dynamic>.from(e as Map)));
    }

    // --- workers (Extra/Seasonal) ---
    for (final e in (raw['workers'] as List? ?? [])) {
      db.workers.add(Worker.fromJson(Map<String, dynamic>.from(e as Map)));
    }

    // --- counters ---
    if (raw['counters'] is Map) {
      db.counters = Counters.fromJson(Map<String, dynamic>.from(raw['counters'] as Map));
    } else {
      // Rebuild from sales so numbering continues correctly.
      for (final s in db.sales) {
        final n = int.tryParse(s.number.split('-').last) ?? 0;
        if (s.type == 'bill' && n > db.counters.bill) db.counters.bill = n;
        if (s.type == 'invoice' && n > db.counters.invoice) db.counters.invoice = n;
        if (s.type == 'quotation' && n > db.counters.quotation) db.counters.quotation = n;
      }
    }
    return db;
  }
}
