// App state — mirrors the HTML app's localStorage logic 1:1.
import 'dart:async';
import 'dart:convert';
import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../helpers.dart';
import '../lang.dart';
import '../models.dart';
import 'cloud_sync.dart';
import 'csv_export.dart';

const _storeKey = 'naTradersStandalone_v1';
const _deleteCodeKey = 'pf_delete_code_hash';
const _updatedAtKey = 'na_traders_updated_at';
const _bigTextKey = 'na_traders_big_text';
const _lastSyncKey = 'na_traders_last_sync';
const _langKey = 'na_traders_lang';
const _setupDoneKey = 'na_traders_setup_done';
const _phoneIpKey = 'na_traders_phone_ip';
const _phoneCodeKey = 'na_traders_phone_code';
const _phoneConnectedKey = 'na_traders_phone_connected';
const _phoneSendKey = 'na_traders_phone_send';

class CartItem {
  String productId;
  int qtyPieces;
  /// Display unit for this bill line: true = big unit (Carton/Bucket),
  /// false = small unit (Bottle/Bucket/Kg). Quantity always stays in
  /// base units (qtyPieces); this only changes how it is shown/edited.
  bool useBig;
  /// Bill-time price override (null = product's price / rate tier).
  /// Set by tapping the line total — the bill keeps this price even
  /// if the product's price changes later.
  double? priceOverride;
  CartItem({required this.productId, this.qtyPieces = 1, this.useBig = false, this.priceOverride});
}

class CartTotals {
  final double sub;
  final double disc;
  final double total;
  CartTotals(this.sub, this.disc, this.total);
}

class HomeStats {
  final int totalProducts;
  final int lowStock;
  final double todaySale;
  /// Today's sale already received in cash (paid part).
  final double todayCash;
  /// Today's sale still to receive (udhaar part).
  final double todayCredit;
  /// Aaj ka munafa — mila hua (paid) vs baqaya (udhaar).
  final double todayProfitRealised;
  final double todayProfitPending;
  /// Aaj mile hue paise — bills se + khata payments se (cash, munafa nahi).
  final double todayMoneyIn;
  /// Aaj bills se mile paise (paid part).
  final double todayMoneyInBills;
  /// Aaj khata payments se mile paise (purane bills par).
  final double todayMoneyInKhata;
  /// Aaj ki sales mein koi item jiski cost price nahi lagi.
  final bool todayNoCost;
  /// Chune hue mahine ki sales mein koi item jiski cost price nahi lagi.
  final bool monthNoCost;
  final double monthSale;
  final double totalDue;
  /// This month's gross profit on money already received.
  final double monthProfitRealised;
  /// This month's gross profit waiting on udhaar sales.
  final double monthProfitPending;
  HomeStats({
    this.totalProducts = 0,
    this.lowStock = 0,
    this.todaySale = 0,
    this.todayCash = 0,
    this.todayCredit = 0,
    this.todayProfitRealised = 0,
    this.todayProfitPending = 0,
    this.todayMoneyIn = 0,
    this.todayMoneyInBills = 0,
    this.todayMoneyInKhata = 0,
    this.todayNoCost = false,
    this.monthNoCost = false,
    this.monthSale = 0,
    this.totalDue = 0,
    this.monthProfitRealised = 0,
    this.monthProfitPending = 0,
  });
}

/// All-time totals for the Settings "total earning" section.
class OverallTotals {
  final int productsSold; // kul pieces beche
  final double moneyIn; // kul paise aaye (paid)
  final double revenue; // kul sale (total)
  final double profitRealised;
  final double profitPending;
  final double totalExp;
  final int billsCount;
  OverallTotals({
    this.productsSold = 0,
    this.moneyIn = 0,
    this.revenue = 0,
    this.profitRealised = 0,
    this.profitPending = 0,
    this.totalExp = 0,
    this.billsCount = 0,
  });
}

class AppState extends ChangeNotifier {
  AppDb db = AppDb();
  bool loaded = false;

  /// ms since epoch of the last local save. 0 means "seed data only,
  /// never changed by the user" — used by cloud sync to tell a fresh
  /// install (bundled 11 products) apart from real local data.
  int localUpdatedAt = 0;

  int tab = 0;
  String docType = 'bill';

  // Build #11 tabs: Scan menu se bahar hai. Month Report aur Settings
  // pushed screens hain (menu ke neeche / corner se khulte hain).
  static const tabHome = 0;
  static const tabProducts = 1;
  static const tabBill = 2;
  static const tabSales = 3;
  static const tabKhata = 4;
  static const tabQuotation = 5;
  static const tabExpenses = 6;
  static const tabGilgit = 7;
  static const tabArif = 8;
  static const tabRateList = 9;

  /// Bill/Invoice form ke extra fields (invoice template).
  final poCtrl = TextEditingController();
  final addressCtrl = TextEditingController();
  final validityCtrl = TextEditingController();
  String docDate = todayStr();
  String salesFilter = 'all';
  String reportMonth = monthStr(DateTime.now());
  String? openLedgerId;

  /// Home ka munafa kis mahine ka dikhana hai — default current month.
  String homeMonth = monthStr(DateTime.now());
  /// Sales tab ki search (naam / bill number / tareekh).
  String salesQuery = '';

  /// Filling flavour -> selected variant product id. Session-only
  /// (persist nahi hoti): card, stock modal aur search mein selector
  /// is se chalta hai — kaunsi packaging dikhani / use karni hai.
  /// Key: ProductRow.groupKey (explicit groupId, else flavour).
  final Map<String, String> _variantSel = {};

  bool is900Selected(String flavour) {
    final id = _variantSel[flavour.trim().toLowerCase()];
    if (id == null) return false;
    return findProduct(id)?.is900gmVariant ?? false;
  }

  void setFillingVariant(String flavour, bool is900) {
    final row = groupProductRows(db.products)
        .where((r) => r.groupKey == flavour.trim().toLowerCase())
        .firstOrNull;
    if (row == null) return;
    final target = is900 ? row.gm900 : row.primary;
    if (target != null) setSelectedVariant(row, target.id);
  }

  /// Grouped row ki woh variant jo abhi selected hai.
  Product selectedVariant(ProductRow row) {
    final id = _variantSel[row.groupKey];
    if (id != null) {
      final found = row.variants.where((v) => v.id == id).firstOrNull;
      if (found != null) return found;
    }
    return row.primary;
  }

  void setSelectedVariant(ProductRow row, String productId) {
    _variantSel[row.groupKey] = productId;
    notifyListeners();
  }

  /// Kisi product ka flavour group (agar grouped hai), warna null.
  ProductRow? fillingGroupFor(Product p) {
    for (final r in groupProductRows(db.products)) {
      if (r.variants.any((v) => v.id == p.id)) return r;
    }
    return null;
  }

  /// Settings (persisted): bada text.
  bool bigText = false;
  /// Settings (persisted): language — 'ur' (Roman Urdu) ya 'en'.
  String lang = 'ur';
  /// Setup wizard poora ho gaya — false + khaali data = wizard dikhao.
  bool setupDone = false;
  /// Phone link (persisted, mobile only): laptop ka LAN IP + pairing
  /// code, jo phone app Scan tab mein 'Laptop se jodo' se save hota hai.
  String phoneLinkIp = '';
  String phoneLinkCode = '';
  /// Phone laptop se connected hai (IP + code check ho gaya).
  bool phoneLinkConnected = false;
  /// Phone par scan laptop par bhejo (local add ki jagah).
  bool phoneLinkSendMode = false;
  /// Rate tier for bills — 'retail' ya 'wholesale'. Session-only.
  String rateTier = 'retail';

  /// Delete security: user ka set kiya hua code (sirf hash rakha jata
  /// hai). Delete tab hi hota hai jab sahi code dala jaye; code set
  /// na ho to pehle delete par code set karwana parta hai.
  String _deleteCodeHash = '';
  bool get hasDeleteCode => _deleteCodeHash.isNotEmpty;

  static String _hashCode(String code) =>
      crypto.sha256.convert(utf8.encode('pf-delete:$code')).toString();

  bool verifyDeleteCode(String code) =>
      hasDeleteCode && _hashCode(code.trim()) == _deleteCodeHash;

  Future<void> setDeleteCode(String code) async {
    _deleteCodeHash = _hashCode(code.trim());
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_deleteCodeKey, _deleteCodeHash);
    notifyListeners();
  }

  /// True jab app pehli dafa khul rahi hai (khaali data, wizard nahi
  /// hua) — tab setup wizard dikhta hai. Maujooda data wale users ko
  /// wizard kabhi nahi dikhta.
  bool get needsSetup =>
      !setupDone &&
      db.products.isEmpty &&
      db.sales.isEmpty &&
      db.customers.isEmpty;

  /// Is bill line ki unit price: bill-time override, warna rate tier
  /// (wholesale rate jab set ho), warna sale price.
  double priceFor(Product p, {double? override}) {
    if (override != null) return override;
    if (rateTier == 'wholesale' && p.wsPrice > 0) return p.wsPrice;
    return p.price;
  }

  /// Bill par likhe naam/phone se maujooda customer (khata) —
  /// per-customer rates isi se lagte hain. Naam khaali ho to null.
  Customer? currentBillCustomer() {
    final name = custNameCtrl.text.trim();
    if (name.isEmpty) return null;
    return _findCustomer(name, custPhoneCtrl.text.trim());
  }

  /// Customer chunte hi us ke save-shuda rates cart lines par laga
  /// do (priceOverride ke tor par). Jinki line par pehle se bill-time
  /// override hai, wo nahi badalti — banda khud badal chuka hai.
  void applyCustomerRates() {
    final c = currentBillCustomer();
    if (c == null || c.rates.isEmpty) return;
    var changed = false;
    for (final line in cart) {
      if (line.priceOverride != null) continue;
      final r = c.rates[line.productId];
      if (r != null && r > 0) {
        line.priceOverride = r;
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  /// Bill save hone par badli hui sale prices us customer ke rates
  /// mein save kar do — agli dafa usi customer ke bill mein khud
  /// lag jayengi. Sirf sale price; cost kabhi nahi badalti.
  void _saveCustomerRates(Customer c) {
    for (final line in cart) {
      final o = line.priceOverride;
      if (o != null && o > 0) c.rates[line.productId] = o;
    }
  }
  /// ms since epoch of the last successful cloud sync, 0 = abhi kabhi nahi.
  int lastSyncAt = 0;

  final List<CartItem> cart = [];
  /// Bill cart mein abhi add hui line ka product id — uski line
  /// ~2 second highlight rehti hai taake nazar aaye kya add hua.
  /// Sab add paths (camera scan, manual barcode, naam search,
  /// 'Bill mein', phone-link) addToCart se guzarte hain, is liye
  /// highlight yahin set hota hai. null = koi highlight nahi.
  String? lastAddedCartProductId;
  Timer? _lastAddedTimer;
  final manualCodeCtrl = TextEditingController();
  final billSearchCtrl = TextEditingController();
  final custNameCtrl = TextEditingController();
  final custPhoneCtrl = TextEditingController();
  final discountCtrl = TextEditingController(text: '0');
  final paidNowCtrl = TextEditingController(text: '0');

  /// Public refresh for screens (notifyListeners is protected).
  void refresh() => notifyListeners();

  @override
  void dispose() {
    _lastAddedTimer?.cancel();
    super.dispose();
  }

  void setTab(int i) {
    tab = i;
    notifyListeners();
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    localUpdatedAt = prefs.getInt(_updatedAtKey) ?? 0;
    bigText = prefs.getBool(_bigTextKey) ?? false;
    _deleteCodeHash = prefs.getString(_deleteCodeKey) ?? '';
    lastSyncAt = prefs.getInt(_lastSyncKey) ?? 0;
    lang = prefs.getString(_langKey) ?? 'ur';
    setCurrentLang(lang);
    setupDone = prefs.getBool(_setupDoneKey) ?? false;
    phoneLinkIp = prefs.getString(_phoneIpKey) ?? '';
    phoneLinkCode = prefs.getString(_phoneCodeKey) ?? '';
    phoneLinkConnected = prefs.getBool(_phoneConnectedKey) ?? false;
    phoneLinkSendMode = prefs.getBool(_phoneSendKey) ?? false;
    final raw = prefs.getString(_storeKey);
    if (raw != null) {
      try {
        db = AppDb.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        db = AppDb();
      }
    } else {
      // First run: ZERO start — no seed products, no prices. The
      // company adds its own products in the setup wizard.
      db = AppDb();
      // Seed only: keep localUpdatedAt 0 so cloud sync knows this
      // device has no real data yet.
      await _saveLocalOnly();
    }
    // Purane named bills jinki khata entry nahi bani — ek dafa bana do,
    // taake wo bhi khata mein dikhein.
    backfillKhataEntries();
    loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    localUpdatedAt = DateTime.now().millisecondsSinceEpoch;
    await prefs.setInt(_updatedAtKey, localUpdatedAt);
    await prefs.setBool(_bigTextKey, bigText);
    await prefs.setInt(_lastSyncKey, lastSyncAt);
    await prefs.setString(_langKey, lang);
    await prefs.setBool(_setupDoneKey, setupDone);
    await prefs.setString(_storeKey, jsonEncode(db.toJson()));
    _pushToCloud();
  }

  /// Settings toggle (bada text) — foran save karo.
  Future<void> setBigText(bool v) async {
    bigText = v;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_bigTextKey, v);
    notifyListeners();
  }

  /// Language toggle — foran save karo.
  Future<void> setLang(String v) async {
    lang = v == 'en' ? 'en' : 'ur';
    setCurrentLang(lang);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_langKey, lang);
    notifyListeners();
  }

  /// Setup wizard complete — foran save karo.
  Future<void> setSetupDone(bool v) async {
    setupDone = v;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_setupDoneKey, v);
    notifyListeners();
  }

  /// Phone link save karo (mobile: 'Laptop se jodo' se).
  Future<void> setPhoneLink({required String ip, required String code, required bool connected}) async {
    phoneLinkIp = ip;
    phoneLinkCode = code;
    phoneLinkConnected = connected;
    if (!connected) phoneLinkSendMode = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_phoneIpKey, ip);
    await prefs.setString(_phoneCodeKey, code);
    await prefs.setBool(_phoneConnectedKey, connected);
    await prefs.setBool(_phoneSendKey, phoneLinkSendMode);
    notifyListeners();
  }

  /// Phone par scan laptop par bhejo ya local add karo — toggle.
  Future<void> setPhoneLinkSendMode(bool v) async {
    phoneLinkSendMode = v;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_phoneSendKey, v);
    notifyListeners();
  }

  /// Company profile save karo (wizard / Settings se).
  Future<void> updateProfile(CompanyProfile p) async {
    db.profile = p;
    await persist();
  }

  /// Write locally without touching the cloud (used when adopting the
  /// cloud copy, so the cloud timestamp is preserved).
  Future<void> _saveLocalOnly() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_updatedAtKey, localUpdatedAt);
    await prefs.setString(_storeKey, jsonEncode(db.toJson()));
  }

  void _pushToCloud() {
    // Fire-and-forget: a failed push must never break the local save.
    // Kamyabi par sync ka waqt record karo — Home par 'Data save hai' dikhane ke liye.
    // Sirf tab jab koi user signed in hai — offline/not signed in par
    // push no-op hota hai, usay sync nahi kehte. (Tests mein Firebase
    // init nahi hota — currentUser throw karta hai, usay pakdo.)
    bool signedIn = false;
    try {
      signedIn = CloudSync.currentUser != null;
    } catch (_) {
      signedIn = false;
    }
    if (!signedIn) return;
    CloudSync.pushToCloud(db.toJson(), localUpdatedAt).then((_) {
      lastSyncAt = DateTime.now().millisecondsSinceEpoch;
      SharedPreferences.getInstance().then((p) => p.setInt(_lastSyncKey, lastSyncAt));
      notifyListeners();
    }).catchError((_) {});
  }

  /// After a Google sign-in: reconcile local data with the cloud copy.
  /// Returns a user-facing message when sync could not run, else null.
  Future<String?> syncOnSignIn() async {
    if (CloudSync.currentUser == null) return null;
    try {
      final cloud = await CloudSync.pullFromCloud();
      if (cloud == null) return null;
      if (!cloud.reached) {
        return tr(lang, 'store_sync_fail_net');
      }
      // Cloud se rabta ho gaya — sync ka waqt record karo.
      lastSyncAt = DateTime.now().millisecondsSinceEpoch;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_lastSyncKey, lastSyncAt);
      // Seed-only device: no sales/customers/expenses/movements and no
      // bills ever made — zero start, is device par abhi koi real data nahi.
      final localIsSeedOnly = localUpdatedAt == 0 &&
          db.sales.isEmpty &&
          db.customers.isEmpty &&
          db.expenses.isEmpty &&
          db.movements.isEmpty &&
          db.counters.bill == 0 &&
          db.counters.invoice == 0 &&
          db.counters.quotation == 0;
      if (cloud.data == null) {
        // Cloud khaali hai: local data upar bhejo.
        await CloudSync.pushToCloud(db.toJson(), localUpdatedAt);
        return null;
      }
      if (localIsSeedOnly || cloud.updatedAt > localUpdatedAt) {
        try {
          db = AppDb.fromJson(cloud.data!);
        } catch (_) {
          db = AppDb.normalizeImport(cloud.data!);
        }
        localUpdatedAt = cloud.updatedAt;
        await _saveLocalOnly();
        backfillKhataEntries();
        notifyListeners();
      } else if (localUpdatedAt > cloud.updatedAt) {
        await CloudSync.pushToCloud(db.toJson(), localUpdatedAt);
      }
    } catch (_) {
      return tr(lang, 'store_sync_fail');
    }
    return null;
  }

  Future<void> persist() async {
    await _save();
    notifyListeners();
  }

  // ---------- lookups ----------
  Product? findProduct(String id) {
    for (final p in db.products) {
      if (p.id == id) return p;
    }
    return null;
  }

  Product? findByBarcode(String code) {
    for (final p in db.products) {
      if (p.barcode == code) return p;
    }
    return null;
  }

  String nextBarcode() {
    final prefix = db.profile.barcodePrefix.trim().isEmpty
        ? 'PF'
        : db.profile.barcodePrefix.trim().toUpperCase();
    var max = 0;
    for (final p in db.products) {
      final n = int.tryParse(p.barcode.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
      if (n > max) max = n;
    }
    return '$prefix${(max + 1).toString().padLeft(6, '0')}';
  }

  // ---------- products ----------
  Future<void> addProduct(Product p) async {
    if (p.barcode.isEmpty) p.barcode = nextBarcode();
    db.products.add(p);
    await persist();
  }

  Future<void> updateProduct(Product p) async {
    final i = db.products.indexWhere((x) => x.id == p.id);
    if (i >= 0) db.products[i] = p;
    await persist();
  }

  Future<void> deleteProduct(Product p) async {
    db.products.removeWhere((x) => x.id == p.id);
    await persist();
  }

  /// Stock add karo — form ke hisaab se (build #11 change #5):
  /// cartons wali quantity cartons mein, pieces wali pieces mein.
  /// Overall conversion NAHI hoti (5 carton ko 7 karne par
  /// "3 carton + 1 bucket" nahi banta).
  Future<void> adjustStock(Product p, int cartons, int pieces, String note) async {
    final add = cartons * p.bigUnitSize + pieces;
    if (add <= 0) return;
    p.cartons += cartons;
    p.pieces += pieces;
    final formLabel = cartons > 0 && pieces == 0
        ? p.bigUnitLabel
        : pieces > 0 && cartons == 0
            ? p.pieceWord
            : '${p.bigUnitLabel} + ${p.pieceWord}';
    db.movements.insert(
      0,
      StockMove(
        id: newId(),
        productId: p.id,
        productName: p.name,
        date: todayStr(),
        type: 'in',
        qtyPieces: add,
        note: note,
        formLabel: formLabel,
        formQty: cartons > 0 ? cartons : pieces,
      ),
    );
    await persist();
  }

  /// Ek form ki quantity exact set karo (edit): form 'big' (carton/
  /// bucket) ya 'base' (piece/kg). Doosri form waisi hi rehti hai —
  /// conversion nahi hoti. Farq movement mein record hota hai.
  Future<void> setStockForm(Product p, String form, int qty, String note) async {
    if (qty < 0) return;
    final oldBig = p.cartons;
    final oldBase = p.pieces;
    if (form == 'big') {
      if (qty == oldBig) return;
      p.cartons = qty;
    } else {
      if (qty == oldBase) return;
      p.pieces = qty;
    }
    final delta = p.totalPieces - (oldBig * p.bigUnitSize + oldBase);
    if (delta == 0) {
      await persist();
      return;
    }
    db.movements.insert(
      0,
      StockMove(
        id: newId(),
        productId: p.id,
        productName: p.name,
        date: todayStr(),
        type: delta > 0 ? 'in' : 'out',
        qtyPieces: delta.abs(),
        note: note,
        formLabel: form == 'big' ? p.bigUnitLabel : p.pieceWord,
        formQty: qty,
      ),
    );
    await persist();
  }

  /// Stock ko exact total par set karo (purana rasta — tests/compat).
  /// Pieces se adjust hota hai; cartons tab hi chhoote hain jab
  /// pieces kam par jayen (physical deduction).
  Future<void> setStock(Product p, int newTotal, String note) async {
    final old = p.totalPieces;
    if (newTotal == old || newTotal < 0) return;
    var delta = newTotal - old;
    if (delta > 0) {
      p.pieces += delta;
    } else {
      var rem = -delta;
      final fromPieces = rem < p.pieces ? rem : p.pieces;
      p.pieces -= fromPieces;
      rem -= fromPieces;
      if (rem > 0 && p.bigUnitSize > 1) {
        final cartonsNeeded = (rem + p.bigUnitSize - 1) ~/ p.bigUnitSize;
        p.cartons -= cartonsNeeded;
        if (p.cartons < 0) p.cartons = 0;
        p.pieces += cartonsNeeded * p.bigUnitSize - rem;
      }
    }
    db.movements.insert(
      0,
      StockMove(
        id: newId(),
        productId: p.id,
        productName: p.name,
        date: todayStr(),
        type: delta > 0 ? 'in' : 'out',
        qtyPieces: delta.abs(),
        note: note,
      ),
    );
    await persist();
  }

  /// Stock se pieces nikalo (sale/goods): pehle loose pieces, phir
  /// cartons khul kar — ye physical hai, display conversion nahi.
  void _deductStock(Product p, int qty) {
    var rem = qty;
    final fromPieces = rem < p.pieces ? rem : p.pieces;
    p.pieces -= fromPieces;
    rem -= fromPieces;
    if (rem > 0 && p.bigUnitSize > 1) {
      final cartonsNeeded = (rem + p.bigUnitSize - 1) ~/ p.bigUnitSize;
      p.cartons -= cartonsNeeded;
      if (p.cartons < 0) p.cartons = 0;
      p.pieces += cartonsNeeded * p.bigUnitSize - rem;
      if (p.pieces < 0) p.pieces = 0;
    }
  }

  /// Product ke ek piece ka kg (quotation Weight Bucket ke liye):
  /// packaging/name se parse — 900 gm = 0.9, 5 kg = 5, 1300 ml = 1.3.
  double kgPerPiece(Product p) {
    final s = '${p.packaging} ${p.detail} ${p.name}'.toLowerCase();
    final gm = RegExp(r'(\d+(?:\.\d+)?)\s*(?:gm|g\b|gram)').firstMatch(s);
    if (gm != null) return (double.tryParse(gm.group(1)!) ?? 0) / 1000;
    final ml = RegExp(r'(\d+(?:\.\d+)?)\s*ml').firstMatch(s);
    if (ml != null) return (double.tryParse(ml.group(1)!) ?? 0) / 1000;
    final kg = RegExp(r'(\d+(?:\.\d+)?)\s*kg').firstMatch(s);
    if (kg != null) return double.tryParse(kg.group(1)!) ?? 0;
    return 0;
  }

  String weightLabelFor(Product p, int qtyPieces) {
    final kg = kgPerPiece(p) * qtyPieces;
    if (kg <= 0) return '$qtyPieces ${p.pieceWord}';
    final label = kg == kg.roundToDouble() ? '${kg.toInt()}kg' : '${kg.toStringAsFixed(1)}kg';
    return label;
  }

  String qtyLabelFor(Product p, int qtyPieces, {bool asBig = false}) {
    if (asBig && p.bigUnitSize > 1 && qtyPieces % p.bigUnitSize == 0) {
      return '${qtyPieces ~/ p.bigUnitSize} ${p.bigUnitLabel}';
    }
    return '$qtyPieces ${p.pieceWord}';
  }

  // ---------- scan / cart ----------
  void handleCode(String code) {
    final p = findByBarcode(code.trim());
    if (p == null) {
      showToast(trf(lang, 'store_barcode_not_found', {'c': code}));
      return;
    }
    // One big unit (1 carton / 1 bucket) per scan; Khasta has no big
    // unit so it adds 1 kg. (Old code added p.perCarton — 0 for
    // Glazed Cherry/Khasta, so scanning them added nothing.)
    addToCart(p, p.bigUnitSize > 0 ? p.bigUnitSize : 1, asBig: p.hasBigUnit);
    Beeper.beep();
    showToast(trf(lang, 'store_product_added', {'n': p.name}));
  }

  void addToCart(Product p, int qtyPieces, {bool asBig = false}) {
    final existing = cart.where((c) => c.productId == p.id).firstOrNull;
    if (existing != null) {
      existing.qtyPieces += qtyPieces;
    } else {
      // Bill par koi known customer ho aur us ka is product ka rate
      // save ho, to nayi line par wahi rate lag jaye.
      final rate = currentBillCustomer()?.rates[p.id];
      cart.add(CartItem(
        productId: p.id,
        qtyPieces: qtyPieces,
        useBig: asBig,
        priceOverride: (rate != null && rate > 0) ? rate : null,
      ));
    }
    // Bill cart highlight: abhi add hui line ~2 second highlight
    // rehti hai. Dobara add karne par (qty barhne par) timer dobara
    // shuru hota hai — line phir se highlight hoti hai.
    lastAddedCartProductId = p.id;
    _lastAddedTimer?.cancel();
    _lastAddedTimer = Timer(const Duration(milliseconds: 2000), () {
      lastAddedCartProductId = null;
      notifyListeners();
    });
    notifyListeners();
  }

  CartTotals cartTotals() {
    var sub = 0.0;
    for (final c in cart) {
      final p = findProduct(c.productId);
      if (p != null) sub += c.qtyPieces * priceFor(p, override: c.priceOverride);
    }
    final disc = double.tryParse(discountCtrl.text) ?? 0;
    return CartTotals(sub, disc, (sub - disc).clamp(0, double.infinity));
  }

  void clearCart() {
    cart.clear();
    _lastAddedTimer?.cancel();
    lastAddedCartProductId = null;
    custNameCtrl.clear();
    custPhoneCtrl.clear();
    discountCtrl.text = '0';
    paidNowCtrl.text = '0';
    notifyListeners();
  }

  Sale? saveDoc() {
    if (cart.isEmpty) {
      showToast(tr(lang, 'store_add_item_first'));
      return null;
    }
    final t = cartTotals();
    final isQuotation = docType == 'quotation';
    final paid = isQuotation ? 0.0 : (double.tryParse(paidNowCtrl.text) ?? 0);
    // Overpayment guard: bill banate waqt 'Abhi diye' bill ke kul total
    // se zyada nahi ho sakta — warna baqaya negative ho jata.
    if (!isQuotation && paid > t.total) {
      showToast(trf(lang, 'store_paid_exceeds', {'p': rs(paid), 't': rs(t.total)}));
      return null;
    }
    final name = custNameCtrl.text.trim();
    final phone = custPhoneCtrl.text.trim();

    // Credit limit: customer ki limit ho aur ye bill usay cross kare
    // to bill save nahi hota — pehle khata clear karo ya limit barhao.
    if (!isQuotation && name.isNotEmpty) {
      final existing = _findCustomer(name, phone);
      if (existing != null && existing.creditLimit > 0) {
        final projected = existing.balance + (t.total - paid);
        if (projected > existing.creditLimit) {
          showToast(
              trf(lang, 'store_credit_limit', {'b': rs(projected), 'l': rs(existing.creditLimit), 'n': existing.name}));
          return null;
        }
      }
    }

    final items = <SaleItem>[];
    var costTotal = 0.0;
    for (final c in cart) {
      final p = findProduct(c.productId);
      if (p == null) continue;
      items.add(SaleItem(
        productId: p.id,
        name: p.name,
        qtyPieces: c.qtyPieces,
        price: priceFor(p, override: c.priceOverride),
        cost: p.cost,
        packaging: p.packagingLabel,
        weightLabel: weightLabelFor(p, c.qtyPieces),
        qtyLabel: qtyLabelFor(p, c.qtyPieces, asBig: c.useBig),
      ));
      costTotal += c.qtyPieces * p.cost;
    }

    final num = isQuotation
        ? 'QTN-${(++db.counters.quotation).toString().padLeft(4, '0')}'
        : docType == 'invoice'
            ? 'INV-${(++db.counters.invoice).toString().padLeft(4, '0')}'
            : 'BILL-${(++db.counters.bill).toString().padLeft(4, '0')}';

    final sale = Sale(
      id: newId(),
      number: num,
      type: docType,
      date: docDate.isEmpty ? todayStr() : docDate,
      customerName: name,
      customerPhone: phone,
      items: items,
      discount: t.disc,
      paid: paid,
      total: t.total,
      costTotal: costTotal,
      poNumber: poCtrl.text.trim(),
      customerAddress: addressCtrl.text.trim(),
      validity: validityCtrl.text.trim(),
    );
    db.sales.insert(0, sale);

    if (!isQuotation) {
      // Stock out + movement per item (amount ke saath — stock
      // history mein dikhega kitne paison mein gaya).
      for (final it in items) {
        final p = findProduct(it.productId);
        if (p == null) continue;
        _deductStock(p, it.qtyPieces);
        db.movements.insert(
          0,
          StockMove(
            id: newId(),
            productId: p.id,
            productName: p.name,
            date: sale.date,
            type: 'out',
            qtyPieces: it.qtyPieces,
            note: 'Sale ${sale.number}',
            amount: it.qtyPieces * it.price,
            formLabel: it.packaging,
            formQty: it.qtyPieces,
          ),
        );
      }
      // Khata: har bill ka record — paid ho ya udhaar, khata mein dikhe.
      // Amount hamesha baqaya hai (total − paid); fully-paid bill ki entry 0
      // ki hoti hai — balance nahi badalti, par bill khata mein dikhta hai.
      if (name.isNotEmpty) {
        final c = _findOrCreateCustomer(name, phone);
        sale.customerId = c.id;
        // Bill ka naam = khata ka naam: phone se mila purana customer
        // ho to uska naam bill par bhi wahi likha jaye.
        sale.customerName = c.name;
        c.entries.add(LedgerEntry(
          id: newId(),
          date: sale.date,
          type: 'udhaar',
          amount: sale.total - sale.paid,
          note: 'Sale ${sale.number}',
          saleId: sale.id,
          productName: items.map((e) => e.name).join(', '),
          quantityLabel: items.map((e) => e.qtyLabel).join(', '),
          pricePerKg: items.length == 1 ? items.first.price : 0,
        ));
        if (sale.customerAddress.isNotEmpty && c.address.isEmpty) {
          c.address = sale.customerAddress;
        }
        // Is bill mein badli hui sale prices is customer ke rates
        // ban jayen — agli dafa khud lagengi.
        _saveCustomerRates(c);
      }
    } else if (name.isNotEmpty) {
      // Quotation: khata/stock nahi chalta, lekin maujooda customer
      // ho to quotation par tay shuda rates us ke rates ban jayen.
      final c = _findCustomer(name, phone);
      if (c != null) _saveCustomerRates(c);
    }

    clearCart();
    poCtrl.clear();
    addressCtrl.clear();
    validityCtrl.clear();
    docDate = todayStr();
    _save();
    notifyListeners();
    showToast(trf(lang, 'store_sale_saved', {'n': sale.number}));
    return sale;
  }

  /// Quotation save karo (alag Quotation section se): rows app ke
  /// products se banti hain, Rate/KG editable, Amount = Rate × Weight.
  /// Khata/stock nahi chalta; customer maujood ho to rates save ho
  /// jate hain (Answer C wala asool quotation par bhi).
  Sale? saveQuotationSale({
    required String customerName,
    required String customerPhone,
    required String validity,
    required List<SaleItem> rows,
  }) {
    if (rows.isEmpty) {
      showToast(tr(lang, 'store_add_item_first'));
      return null;
    }
    var total = 0.0;
    var costTotal = 0.0;
    for (final r in rows) {
      total += r.qtyPieces * r.price;
      costTotal += r.qtyPieces * r.cost;
    }
    final sale = Sale(
      id: newId(),
      number: 'QTN-${(++db.counters.quotation).toString().padLeft(4, '0')}',
      type: 'quotation',
      date: todayStr(),
      customerName: customerName.trim(),
      customerPhone: customerPhone.trim(),
      items: rows,
      total: total,
      costTotal: costTotal,
      validity: validity.trim(),
    );
    db.sales.insert(0, sale);
    final c = _findCustomer(sale.customerName, sale.customerPhone);
    if (c != null) {
      sale.customerId = c.id;
      // Quotation ke rates customer ke rates ban jayen (per base unit
      // price jahan product linked hai).
      for (final r in rows) {
        if (r.productId.isNotEmpty && r.price > 0) {
          final p = findProduct(r.productId);
          if (p != null) {
            final kg = kgPerPiece(p);
            c.rates[p.id] = kg > 0 ? r.price * kg : r.price;
          }
        }
      }
    }
    _save();
    notifyListeners();
    showToast(trf(lang, 'store_sale_saved', {'n': sale.number}));
    return sale;
  }

  /// Customer dhoondo — pehle phone se (auto-link: ek hi number ke
  /// do khate nahi bante), phir naam se. Dono khaali hon to null.
  Customer? _findCustomer(String name, String phone) {
    final ph = normalizePhone(phone);
    if (ph.isNotEmpty) {
      for (final c in db.customers) {
        if (normalizePhone(c.phone).isNotEmpty && normalizePhone(c.phone) == ph) {
          return c;
        }
      }
    }
    if (name.trim().isNotEmpty) {
      for (final c in db.customers) {
        if (c.name.toLowerCase() == name.trim().toLowerCase()) return c;
      }
    }
    return null;
  }

  Customer _findOrCreateCustomer(String name, String phone) {
    final found = _findCustomer(name, phone);
    if (found != null) {
      // Phone se mila customer: naam wahi rehta hai (bill ka naam =
      // khata ka naam), phone update kar do agar naya ho.
      if (phone.isNotEmpty) found.phone = phone;
      return found;
    }
    final c = Customer(id: newId(), name: name.trim(), phone: phone.trim());
    db.customers.add(c);
    return c;
  }

  /// Bills jo kisi khata se jode nahi gaye: walk-in bills (naam nahi) aur
  /// purane bills jinki entry nahi bani (customer delete ho gaya ho, waghera).
  List<Sale> get unlinkedSales => db.sales
      .where((s) =>
          s.type != 'quotation' &&
          !_saleHasKhataEntry(s.id) &&
          !_customerExists(s.customerId))
      .toList();

  bool _saleHasKhataEntry(String saleId) =>
      db.customers.any((c) => c.entries.any((e) => e.saleId == saleId));

  bool _customerExists(String id) =>
      id.isNotEmpty && db.customers.any((c) => c.id == id);

  /// Walk-in / unlinked bill ko kisi customer ke khata mein jodo.
  /// Returns an error message, or null on success.
  String? attachSaleToCustomer(Sale sale, String customerId,
      {String name = '', String phone = ''}) {
    if (sale.type == 'quotation') return tr(lang, 'store_quot_no_khata');
    if (_saleHasKhataEntry(sale.id)) return tr(lang, 'store_bill_already_khata');
    Customer c;
    if (customerId.isNotEmpty) {
      final found = db.customers.where((x) => x.id == customerId).firstOrNull;
      if (found == null) return tr(lang, 'store_customer_not_found');
      c = found;
    } else {
      // Bill par naam pehle se ho to wahi istemal karo — dobara likhne ki
      // zaroorat nahi (bill ka naam = khata ka naam).
      final useName =
          name.trim().isNotEmpty ? name.trim() : sale.customerName.trim();
      if (useName.isEmpty) return tr(lang, 'store_customer_name_needed');
      c = _findOrCreateCustomer(useName, phone);
    }
    sale.customerId = c.id;
    sale.customerName = c.name;
    c.entries.add(LedgerEntry(
      id: newId(),
      date: todayStr(),
      type: 'udhaar',
      amount: sale.total - sale.paid,
      note: 'Sale ${sale.number}',
      saleId: sale.id,
    ));
    _save();
    notifyListeners();
    return null;
  }

  /// Purane bills (is fix se pehle ke named bills) jinki khata entry nahi
  /// bani — ek dafa bana do. Idempotent hai: jinki entry hai unhe chhoote
  /// nahi. Load aur cloud-sync ke baad chalta hai.
  void backfillKhataEntries() {
    var changed = false;
    for (final s in db.sales) {
      if (s.type == 'quotation') continue;
      if (_saleHasKhataEntry(s.id)) continue;
      Customer? c;
      if (s.customerId.isNotEmpty) {
        c = db.customers.where((x) => x.id == s.customerId).firstOrNull;
      }
      c ??= s.customerName.isNotEmpty
          ? _findCustomer(s.customerName, s.customerPhone)
          : null;
      if (c == null) continue;
      s.customerId = c.id;
      c.entries.add(LedgerEntry(
        id: newId(),
        date: s.date,
        type: 'udhaar',
        amount: s.total - s.paid,
        note: 'Sale ${s.number}',
        saleId: s.id,
      ));
      changed = true;
    }
    if (changed) _save();
  }

  /// Seed products jo abhi tak data mein nahi hain, add kar do (sirf add —
  /// maujooda products, prices ya stock ko chhedo nahi).
  /// Idempotent hai: dobara chalane par kuch nahi badalta.
  /// NOTE: zero start par init isay nahi chalata — sirf future seeds /
  /// imports ke liye rakha hai.
  Future<void> migrateSeedProducts(List<Product> seeds) async {
    var changed = false;
    for (final s in seeds) {
      final exists = db.products.any(
          (p) => p.name.trim().toLowerCase() == s.name.trim().toLowerCase());
      if (exists) continue;
      db.products.add(Product(
        id: newId(),
        name: s.name,
        price: s.price,
        cost: s.cost,
        wsPrice: s.wsPrice,
        category: s.category,
        unit: s.unit,
        perCarton: s.perCarton,
        detail: s.detail,
        barcode: s.barcode,
        packaging: s.packaging,
        groupId: s.groupId,
      ));
      changed = true;
    }
    if (changed) await _save();
  }

  Future<void> deleteSale(Sale sale) async {
    db.sales.removeWhere((s) => s.id == sale.id);
    if (sale.type != 'quotation') {
      // Stock wapas.
      for (final it in sale.items) {
        final p = findProduct(it.productId);
        if (p == null) continue;
        p.totalPieces = p.totalPieces + it.qtyPieces;
        db.movements.insert(
          0,
          StockMove(
            id: newId(),
            productId: p.id,
            productName: p.name,
            date: todayStr(),
            type: 'in',
            qtyPieces: it.qtyPieces,
            note: trf(lang, 'store_sale_deleted_note', {'n': sale.number}),
          ),
        );
      }
      // Khata entry ulta karo.
      for (final c in db.customers) {
        c.entries.removeWhere((e) => e.saleId == sale.id);
      }
    }
    await persist();
    showToast(trf(lang, 'store_sale_deleted', {'n': sale.number}));
  }

  /// Delivery status one-tap toggle: Pending <-> Delivered.
  /// Quotations par nahi hota.
  Future<void> toggleDelivery(Sale sale) async {
    if (sale.type == 'quotation') return;
    sale.delivery = sale.delivery == 'delivered' ? 'pending' : 'delivered';
    await persist();
  }

  /// Save hue bill ki details edit karo: naam, phone, abhi diye hue
  /// paise, delivery status. Paid total se zyada nahi ho sakta.
  /// Returns an error message, or null on success.
  String? updateSaleDetails(Sale sale,
      {String? name, String? phone, double? paid, String? delivery}) {
    if (sale.type == 'quotation') return tr(lang, 'store_quot_no_edit');
    if (paid != null && (paid < 0 || paid > sale.total)) {
      return trf(lang, 'store_paid_range', {'t': rs(sale.total)});
    }
    if (name != null) sale.customerName = name.trim();
    if (phone != null) sale.customerPhone = phone.trim();
    if (paid != null) {
      sale.paid = paid;
      // Khata entry ka baqaya naye paid ke hisaab se theek karo.
      for (final c in db.customers) {
        for (final e in c.entries) {
          if (e.saleId == sale.id) e.amount = sale.total - sale.paid;
        }
      }
    }
    if (delivery != null) sale.delivery = delivery;
    persist();
    return null;
  }

  /// Bill/invoice/quotation ki poori edit ek saath (atomic): naam,
  /// phone, paid, delivery, aur har item ki qty + price. Stock,
  /// total, cost, khata baqaya — sab khud theek ho jata hai.
  /// Quotation par stock/khata nahi hota, sirf items/total badalte
  /// hain. [items]: productId -> (nayi qty pieces, nayi price).
  /// Qty 0 = line khatam (sab lines 0 nahi ho sakti — bill delete karo).
  String? editSale(
    Sale sale, {
    String? name,
    String? phone,
    double? paid,
    String? delivery,
    Map<String, (int, double)>? items,
  }) {
    final isQuotation = sale.type == 'quotation';
    final newPaid = isQuotation ? sale.paid : (paid ?? sale.paid);
    var newTotal = sale.total;
    var newCost = sale.costTotal;
    if (items != null) {
      newTotal = 0;
      newCost = 0;
      var anyLine = false;
      for (final it in sale.items) {
        final edit = items[it.productId];
        final q = edit?.$1 ?? it.qtyPieces;
        final pr = edit?.$2 ?? it.price;
        if (q < 0 || pr < 0) return tr(lang, 'store_amount_positive');
        if (q > 0) anyLine = true;
        newTotal += q * pr;
        newCost += q * it.cost;
      }
      newTotal -= sale.discount;
      if (newTotal < 0) newTotal = 0;
      if (!anyLine) return tr(lang, 'store_sale_empty');
    }
    if (!isQuotation && (newPaid < 0 || newPaid > newTotal)) {
      return trf(lang, 'store_paid_range', {'t': rs(newTotal)});
    }
    // Sab theek hai — ab apply karo.
    if (name != null) sale.customerName = name.trim();
    if (phone != null) sale.customerPhone = phone.trim();
    if (!isQuotation) {
      sale.paid = newPaid;
      if (delivery != null) sale.delivery = delivery;
    }
    if (items != null) {
      for (final it in sale.items) {
        final edit = items[it.productId];
        if (edit == null) continue;
        final (q, pr) = edit;
        if (!isQuotation && q != it.qtyPieces) {
          final p = findProduct(it.productId);
          if (p != null) {
            final delta = it.qtyPieces - q; // + = stock wapas, − = aur gaya
            var total = p.totalPieces + delta;
            if (total < 0) total = 0;
            p.totalPieces = total;
            db.movements.insert(
              0,
              StockMove(
                id: newId(),
                productId: p.id,
                productName: p.name,
                date: todayStr(),
                type: delta > 0 ? 'in' : 'out',
                qtyPieces: delta.abs(),
                note: 'Edit ${sale.number}',
              ),
            );
          }
        }
        it.qtyPieces = q;
        it.price = pr;
        // Price badli ho to ye customer ka rate ban jata hai (item 1).
        if (sale.customerId.isNotEmpty) {
          for (final c in db.customers) {
            if (c.id == sale.customerId) c.rates[it.productId] = pr;
          }
        }
      }
      sale.items.removeWhere((it) => it.qtyPieces <= 0);
      sale.total = newTotal;
      sale.costTotal = newCost;
    }
    if (!isQuotation) {
      for (final c in db.customers) {
        for (final e in c.entries) {
          if (e.saleId == sale.id) e.amount = sale.total - sale.paid;
        }
      }
    }
    persist();
    return null;
  }

  /// Stock history ki manual entry edit karo (maal aaya / manual
  /// theek). Sale/return wali entries strict hain — wo bill edit se
  /// badalti hain. Edit se product ka stock delta ke hisaab se
  /// theek ho jata hai; stock negative nahi ho sakta.
  bool stockMoveEditable(StockMove m) =>
      !m.note.startsWith('Sale ') && !m.note.startsWith('Return ') && !m.note.startsWith('Edit ');

  String? updateStockMove(StockMove m,
      {required int qtyPieces, required String date, required String note}) {
    if (!stockMoveEditable(m)) return tr(lang, 'store_entry_sale_locked');
    if (qtyPieces <= 0) return tr(lang, 'store_amount_positive');
    final p = findProduct(m.productId);
    if (p != null) {
      final delta = m.type == 'in' ? qtyPieces - m.qtyPieces : m.qtyPieces - qtyPieces;
      if (p.totalPieces + delta < 0) return tr(lang, 'store_balance_negative');
      p.totalPieces = p.totalPieces + delta;
    }
    m.qtyPieces = qtyPieces;
    m.date = date;
    m.note = note.trim();
    persist();
    showToast(tr(lang, 'store_entry_updated'));
    return null;
  }

  String? deleteStockMove(StockMove m) {
    if (!stockMoveEditable(m)) return tr(lang, 'store_entry_sale_locked');
    final p = findProduct(m.productId);
    if (p != null) {
      final delta = m.type == 'in' ? -m.qtyPieces : m.qtyPieces;
      if (p.totalPieces + delta < 0) return tr(lang, 'store_balance_negative');
      p.totalPieces = p.totalPieces + delta;
    }
    db.movements.removeWhere((x) => x.id == m.id);
    persist();
    showToast(tr(lang, 'store_entry_deleted'));
    return null;
  }

  /// Bill se items wapas (return): [returns] productId -> wapas
  /// kitne pieces. Stock wapas ata hai, bill ka total/kharcha theek
  /// hota hai aur khata entry ka baqaya kam hota hai. Poori wapsi par
  /// item line khatam ho jati hai. Returns an error, or null.
  String? returnSaleItems(Sale sale, Map<String, int> returns) {
    if (sale.type == 'quotation') return tr(lang, 'store_quot_no_return');
    var newTotal = sale.total;
    var newCost = sale.costTotal;
    for (final entry in returns.entries) {
      final qty = entry.value;
      if (qty <= 0) continue;
      final it = sale.items.where((x) => x.productId == entry.key).firstOrNull;
      if (it == null) return tr(lang, 'store_item_not_found');
      if (qty > it.qtyPieces) return trf(lang, 'store_return_too_much', {'q': '${it.qtyPieces}'});
      newTotal -= qty * it.price;
      newCost -= qty * it.cost;
    }
    // Wapsi ke baad total paid se kam nahi ho sakta — warna baqaya
    // negative ho jata. Pehle paid kam karo ya kam wapas karo.
    if (newTotal < sale.paid) {
      return trf(lang, 'store_return_paid_block', {'p': rs(sale.paid), 't': rs(newTotal)});
    }
    for (final entry in returns.entries) {
      final qty = entry.value;
      if (qty <= 0) continue;
      final it = sale.items.where((x) => x.productId == entry.key).firstOrNull;
      if (it == null) continue;
      it.qtyPieces -= qty;
      final p = findProduct(it.productId);
      if (p != null) {
        p.totalPieces = p.totalPieces + qty;
        db.movements.insert(
          0,
          StockMove(
            id: newId(),
            productId: p.id,
            productName: p.name,
            date: todayStr(),
            type: 'in',
            qtyPieces: qty,
            note: 'Return ${sale.number}',
          ),
        );
      }
    }
    sale.items.removeWhere((it) => it.qtyPieces <= 0);
    sale.total = newTotal;
    sale.costTotal = newCost;
    for (final c in db.customers) {
      for (final e in c.entries) {
        if (e.saleId == sale.id) e.amount = sale.total - sale.paid;
      }
    }
    persist();
    return null;
  }

  /// Ek flavour mein nayi packaging add karo: base product aur nayi
  /// variant ko ek hi groupId se jodo. Base ka groupId khaali ho to
  /// naya group banta hai aur base ki packaging bhi set ho jati hai.
  Future<void> addPackagingVariant(Product base, Product variant) async {
    var groupId = base.groupId.trim();
    if (groupId.isEmpty) {
      groupId = newId();
      base.groupId = groupId;
      if (base.packaging.trim().isEmpty) base.packaging = base.packagingLabel;
      await updateProduct(base);
    }
    variant.groupId = groupId;
    if (variant.packaging.trim().isEmpty) variant.packaging = variant.packagingLabel;
    await addProduct(variant);
  }

  // ---------- customers / khata ----------
  String? addCustomer(String name, String phone, double opening, {double creditLimit = 0, String address = ''}) {
    if (name.trim().isEmpty) return tr(lang, 'common_name_required');
    // Build #11 change #11: Opening Balance khatam — naya customer
    // zero se shuru hota hai (opening param compat ke liye hai,
    // entry nahi banti).
    final c = Customer(id: newId(), name: name.trim(), phone: phone.trim(), address: address.trim(), creditLimit: creditLimit);
    db.customers.add(c);
    persist();
    showToast(tr(lang, 'store_customer_added'));
    return null;
  }

  /// Customer ki credit limit badlo (0 = koi limit nahi).
  Future<void> setCreditLimit(Customer c, double limit) async {
    c.creditLimit = limit < 0 ? 0 : limit;
    await persist();
  }

  String? addKhataEntry(Customer c, String type, double amount, String note,
      {String method = ''}) {
    if (amount <= 0) return tr(lang, 'store_amount_positive');
    // Overpayment guard: baqaya kam karne wali entry (payment / discount)
    // kabhi baqaya se zyada nahi ho sakti — kul raqam se zyada payment
    // likhne se balance negative ho jata. Udhaar/extra par cap nahi.
    if ((type == 'payment' || type == 'discount') && amount > c.balance) {
      return trf(lang, 'store_overpay', {'a': rs(amount), 'b': rs(c.balance), 't': type == 'discount' ? 'discount' : 'payment'});
    }
    c.entries.add(LedgerEntry(
      id: newId(),
      date: todayStr(),
      type: type,
      amount: amount,
      note: note.trim(),
      method: method,
    ));
    persist();
    showToast(tr(lang, 'store_entry_added'));
    return null;
  }

  /// Discount (minus — baqaya kam) ya Extra (plus — baqaya zyada):
  /// khata ki adjustment entry, balance par asar hota hai aur ledger
  /// + PDF dono mein dikhti hai.
  String? addAdjustment(Customer c, bool isDiscount, double amount, String note) {
    if (amount <= 0) return tr(lang, 'store_amount_positive');
    // Discount bhi baqaya se zyada nahi ho sakta (same overpayment rule).
    if (isDiscount && amount > c.balance) {
      return trf(lang, 'store_overpay_discount', {'a': rs(amount), 'b': rs(c.balance)});
    }
    c.entries.add(LedgerEntry(
      id: newId(),
      date: todayStr(),
      type: isDiscount ? 'discount' : 'extra',
      amount: amount,
      note: note.trim(),
    ));
    persist();
    showToast(isDiscount ? tr(lang, 'store_discount_added') : tr(lang, 'store_extra_added'));
    return null;
  }

  /// Khata mein saaman add karo (build #11 change #10): packaging ke
  /// hisaab se quantity, price kg/packaging se. Stock bhi nikalta hai
  /// aur customer ka rate save ho jata hai.
  String? addKhataGoods(Customer c, Product p, int qtyPieces, double price,
      {bool asBig = false, String date = ''}) {
    if (qtyPieces <= 0) return tr(lang, 'store_amount_positive');
    if (price < 0) return tr(lang, 'store_amount_positive');
    final amount = qtyPieces * price;
    final kg = kgPerPiece(p);
    c.entries.add(LedgerEntry(
      id: newId(),
      date: date.isEmpty ? todayStr() : date,
      type: 'udhaar',
      amount: amount,
      note: 'Saaman: ${p.name}',
      productName: p.name,
      quantityLabel: qtyLabelFor(p, qtyPieces, asBig: asBig),
      pricePerKg: kg > 0 ? price / kg : price,
    ));
    _deductStock(p, qtyPieces);
    db.movements.insert(
      0,
      StockMove(
        id: newId(),
        productId: p.id,
        productName: p.name,
        date: date.isEmpty ? todayStr() : date,
        type: 'out',
        qtyPieces: qtyPieces,
        note: 'Khata: ${c.name}',
        amount: amount,
        formLabel: p.packagingLabel,
        formQty: qtyPieces,
      ),
    );
    if (price > 0) c.rates[p.id] = price;
    persist();
    showToast(tr(lang, 'store_entry_added'));
    return null;
  }

  Future<void> deleteCustomer(Customer c) async {
    db.customers.removeWhere((x) => x.id == c.id);
    if (openLedgerId == c.id) openLedgerId = null;
    await persist();
    showToast(tr(lang, 'store_customer_deleted'));
  }

  // ---------- expenses ----------
  String? addExpense(String category, double amount, String date, String note) {
    if (amount <= 0) return tr(lang, 'store_amount_positive');
    db.expenses.add(Expense(
      id: newId(),
      category: category,
      amount: amount,
      date: date,
      note: note.trim(),
    ));
    persist();
    showToast(tr(lang, 'store_expense_added'));
    return null;
  }

  Future<void> deleteExpense(Expense x) async {
    db.expenses.removeWhere((e) => e.id == x.id);
    await persist();
    showToast(tr(lang, 'store_expense_deleted'));
  }

  /// Kharcha edit karo — Excel ki tarah entry badli ja sakti hai,
  /// delete karke dobara karna nahi parta.
  String? updateExpense(Expense x,
      {required String category, required double amount, required String date, required String note}) {
    if (amount <= 0) return tr(lang, 'store_amount_positive');
    if (category.trim().isEmpty) return tr(lang, 'store_name_required');
    x.category = category.trim();
    x.amount = amount;
    x.date = date;
    x.note = note.trim();
    persist();
    showToast(tr(lang, 'store_entry_updated'));
    return null;
  }

  /// Customer ki tafseel edit karo. Naam badle to us ke bills par
  /// bhi naya naam aa jata hai (bill ka naam = khata ka naam).
  String? updateCustomer(Customer c,
      {required String name, required String phone, required double creditLimit}) {
    if (name.trim().isEmpty) return tr(lang, 'store_name_required');
    c.name = name.trim();
    c.phone = phone.trim();
    c.creditLimit = creditLimit < 0 ? 0 : creditLimit;
    for (final s in db.sales) {
      if (s.customerId == c.id) s.customerName = c.name;
    }
    persist();
    showToast(tr(lang, 'store_entry_updated'));
    return null;
  }

  /// Manual khata entry edit karo (sale wali entries bill edit se
  /// badalti hain). Guards: payment/discount baqaya (is entry ko
  /// chhor kar) se zyada nahi; edit ke baad balance negative nahi.
  String? updateKhataEntry(Customer c, LedgerEntry e,
      {required double amount, required String note, required String date, String method = ''}) {
    if (e.saleId.isNotEmpty) return tr(lang, 'store_entry_sale_locked');
    if (amount <= 0) return tr(lang, 'store_amount_positive');
    final balEx = e.addsToBalance ? c.balance - e.amount : c.balance + e.amount;
    if ((e.type == 'payment' || e.type == 'discount') && amount > balEx) {
      return trf(lang, 'store_overpay',
          {'a': rs(amount), 'b': rs(balEx), 't': e.type == 'discount' ? 'discount' : 'payment'});
    }
    final newBal = e.addsToBalance ? balEx + amount : balEx - amount;
    if (newBal < 0) return tr(lang, 'store_balance_negative');
    e.amount = amount;
    e.note = note.trim();
    e.date = date;
    if (e.type == 'payment') e.method = method;
    persist();
    showToast(tr(lang, 'store_entry_updated'));
    return null;
  }

  /// Manual khata entry delete karo — sale wali entry yahan se nahi
  /// hat ti (bill delete se khud hat jati hai). Delete ke baad
  /// balance negative ho to delete nahi hota.
  String? deleteKhataEntry(Customer c, LedgerEntry e) {
    if (e.saleId.isNotEmpty) return tr(lang, 'store_entry_sale_locked');
    final newBal = e.addsToBalance ? c.balance - e.amount : c.balance + e.amount;
    if (newBal < 0) return tr(lang, 'store_balance_negative');
    c.entries.removeWhere((x) => x.id == e.id);
    persist();
    showToast(tr(lang, 'store_entry_deleted'));
    return null;
  }

  /// Expenses table ke liye: month diya ho to sirf us month ke,
  /// warna sab. Tartib date ke hisaab se purana pehle (table mein
  /// serial number aur running total isi tartib se banta hai).
  List<Expense> expensesForMonth(String? month) {
    final list = db.expenses
        .where((e) => month == null || e.date.startsWith(month))
        .toList();
    list.sort((a, b) => a.date.compareTo(b.date));
    return list;
  }

  double expenseTotalFor(String? month) =>
      expensesForMonth(month).fold(0.0, (s, e) => s + e.amount);

  // ---------- Gilgit Work (Chanti and Machine Updates) ----------
  // Build #11 change #8 + Answer A: sirf weight — payment bilkul nahi.

  String? addWorker(String name, [double ratePerKg = 0]) {
    if (name.trim().isEmpty) return tr(lang, 'store_name_required');
    db.workers.add(Worker(id: newId(), name: name.trim()));
    persist();
    return null;
  }

  Future<void> updateWorker(Worker w, {String? name, double? ratePerKg}) async {
    if (name != null && name.trim().isNotEmpty) w.name = name.trim();
    await persist();
  }

  Future<void> deleteWorker(Worker w) async {
    db.workers.removeWhere((x) => x.id == w.id);
    await persist();
  }

  /// Gilgit entry: ek date par Machine kg / Chanti kg.
  String? addGilgitEntry(Worker w, String date, double machineKg, double chantiKg, String note) {
    if (machineKg < 0 || chantiKg < 0) return tr(lang, 'store_amount_positive');
    if (machineKg == 0 && chantiKg == 0) return tr(lang, 'store_amount_positive');
    w.entries.add(WorkerEntry(
      id: newId(),
      date: date,
      type: 'work',
      machineKg: machineKg,
      chantiKg: chantiKg,
      note: note.trim(),
    ));
    persist();
    return null;
  }

  String? updateGilgitEntry(Worker w, WorkerEntry e,
      {required String date, required double machineKg, required double chantiKg, required String note}) {
    if (machineKg < 0 || chantiKg < 0) return tr(lang, 'store_amount_positive');
    if (machineKg == 0 && chantiKg == 0) return tr(lang, 'store_amount_positive');
    e.date = date;
    e.machineKg = machineKg;
    e.chantiKg = chantiKg;
    e.note = note.trim();
    persist();
    showToast(tr(lang, 'store_entry_updated'));
    return null;
  }

  String? deleteGilgitEntry(Worker w, WorkerEntry e) {
    w.entries.removeWhere((x) => x.id == e.id);
    persist();
    showToast(tr(lang, 'store_entry_deleted'));
    return null;
  }

  Future<void> deleteWorkerEntry(Worker w, WorkerEntry e) async {
    w.entries.removeWhere((x) => x.id == e.id);
    await persist();
  }

  // ---------- expense registers (build #11 change #14) ----------
  // 9 registers Entry Year 2026-27 file se — columns bilkul Excel jaise.
  // 'S.No' serial table khud dikhati hai (SR), is liye columns mein nahi.

  static const builtinRegisters = <({String id, String name, List<String> columns})>[
    (id: 'petrol', name: 'Petrol', columns: ['Date', 'Descriptions', 'Qty/Ltr', 'Unit Price', 'Amount', 'Paid Channel', 'Remarks']),
    (id: 'purchase', name: 'Purchase', columns: ['Date', 'Descriptions', 'Qty', 'Rate', 'Amount', 'Paid Channel', 'Remarks']),
    (id: 'electricity', name: 'Electricity-Networks', columns: ['Bill Month', 'Paid Amount', 'Paid Channel', 'Recharges Address']),
    (id: 'gas', name: 'Gas Cylinder', columns: ['Date', 'Description', 'Qty', 'Rate', 'Amount', 'Paid', 'Paid Channel', 'Remarks']),
    (id: 'cargo', name: 'Cargo Billti', columns: ['Date', 'Description', 'Qty', 'Billti No', 'Amount', 'Paid Channel', 'Receiver', 'From/To']),
    (id: 'mess', name: 'Mess Grocery', columns: ['Date', 'Description', 'Qty', 'Unit Price', 'Amount', 'Paid Channel', 'Remarks']),
    (id: 'others', name: 'Other Expenses', columns: ['Date', 'Description', 'Qty', 'Rate', 'Amount', 'Paid Channel', 'Remarks', 'Invoice No.', 'Bilti No']),
    (id: 'store', name: 'Store Material', columns: ['Date', 'Description', 'Qty', 'Rate', 'Amount', 'Paid Channel']),
    (id: 'transport', name: 'Transport Numbers', columns: ['Name', 'City', 'Number']),
  ];

  List<CustomTab> get expenseCustomTabs =>
      db.customTabs.where((t) => t.scope == 'expense').toList();
  List<CustomTab> get arifCustomTabs =>
      db.customTabs.where((t) => t.scope == 'arif').toList();

  /// Register ke columns (builtin ya custom tab).
  List<String> registerColumns(String registerId) {
    for (final r in builtinRegisters) {
      if (r.id == registerId) return r.columns;
    }
    for (final t in db.customTabs) {
      if (t.id == registerId) return t.columns;
    }
    return builtinRegisters.lastWhere((r) => r.id == 'others').columns;
  }

  String registerName(String registerId) {
    for (final r in builtinRegisters) {
      if (r.id == registerId) return r.name;
    }
    for (final t in db.customTabs) {
      if (t.id == registerId) return t.name;
    }
    return 'Other Expenses';
  }

  /// Purani entries (registerId khaali) Other Expenses mein dikhti hain.
  String effectiveRegister(Expense e) => e.registerId.isEmpty ? 'others' : e.registerId;

  List<Expense> registerEntries(String registerId, {String? month}) {
    final list = db.expenses
        .where((e) => effectiveRegister(e) == registerId)
        .where((e) => month == null || e.date.startsWith(month))
        .toList();
    list.sort((a, b) => a.date.compareTo(b.date));
    return list;
  }

  double registerTotal(String registerId, {String? month}) =>
      registerEntries(registerId, month: month).fold(0.0, (s, e) => s + e.amount);

  String? addRegisterEntry(String registerId, String date, Map<String, String> values,
      double amount, String paidChannel) {
    if (amount < 0) return tr(lang, 'store_amount_positive');
    final desc = values['Description'] ?? values['Descriptions'] ?? values['Name'] ?? registerName(registerId);
    db.expenses.add(Expense(
      id: newId(),
      category: desc.isEmpty ? registerName(registerId) : desc,
      amount: amount,
      date: date,
      note: values['Remarks'] ?? '',
      registerId: registerId,
      paidChannel: paidChannel,
      values: Map<String, String>.from(values),
    ));
    persist();
    showToast(tr(lang, 'store_expense_added'));
    return null;
  }

  String? updateRegisterEntry(Expense x, String date, Map<String, String> values,
      double amount, String paidChannel) {
    if (amount < 0) return tr(lang, 'store_amount_positive');
    x.date = date;
    x.amount = amount;
    x.paidChannel = paidChannel;
    x.values = Map<String, String>.from(values);
    final desc = values['Description'] ?? values['Descriptions'] ?? values['Name'];
    if (desc != null && desc.isNotEmpty) x.category = desc;
    x.note = values['Remarks'] ?? x.note;
    persist();
    showToast(tr(lang, 'store_entry_updated'));
    return null;
  }

  String? addCustomTab(String scope, String name, List<String> columns) {
    if (name.trim().isEmpty) return tr(lang, 'store_name_required');
    if (columns.isEmpty) return tr(lang, 'store_amount_positive');
    db.customTabs.add(CustomTab(
        id: newId(), name: name.trim(), scope: scope, columns: List<String>.from(columns)));
    persist();
    return null;
  }

  Future<void> deleteCustomTab(CustomTab t) async {
    db.customTabs.removeWhere((x) => x.id == t.id);
    if (t.scope == 'expense') {
      db.expenses.removeWhere((e) => e.registerId == t.id);
    } else {
      db.arifTabEntries.removeWhere((e) => e.tabId == t.id);
    }
    await persist();
  }

  // ---------- Arif Account (build #11 change #15) ----------

  double get arifTotalTransferred =>
      db.arifTransfers.fold(0.0, (s, e) => s + e.amount);
  double get arifSummaryTransfer =>
      db.arifSummary.fold(0.0, (s, e) => s + e.transferAmount);
  double get arifTotalWeight =>
      db.arifSummary.fold(0.0, (s, e) => s + e.weightKg);
  double get arifWeightAmount =>
      db.arifSummary.fold(0.0, (s, e) => s + e.amount);
  /// All-over transactions: summary ka transfer column (file jaisa);
  /// summary khaali ho to transfers ka total.
  double get arifAllOver => arifSummaryTransfer > 0 ? arifSummaryTransfer : arifTotalTransferred;
  /// Advance to Arif = all-over − weight amount.
  double get arifAdvance => arifAllOver - arifWeightAmount;

  double arifReportWeight(String month) => db.arifReports
      .where((e) => e.date.startsWith(month))
      .fold(0.0, (s, e) => s + e.weightKg);
  List<ArifReportEntry> arifReportsFor(String month) {
    final list = db.arifReports.where((e) => e.date.startsWith(month)).toList();
    list.sort((a, b) => a.date.compareTo(b.date));
    return list;
  }

  String? addArifTransfer(String date, String fromName, String toName, double amount,
      String channel, String remarks) {
    if (amount <= 0) return tr(lang, 'store_amount_positive');
    if (fromName.trim().isEmpty || toName.trim().isEmpty) return tr(lang, 'store_name_required');
    db.arifTransfers.add(ArifTransfer(
      id: newId(),
      date: date,
      fromName: fromName.trim(),
      toName: toName.trim(),
      amount: amount,
      channel: channel,
      remarks: remarks.trim(),
    ));
    persist();
    showToast(tr(lang, 'store_entry_added'));
    return null;
  }

  String? updateArifTransfer(ArifTransfer t, String date, String fromName, String toName,
      double amount, String channel, String remarks) {
    if (amount <= 0) return tr(lang, 'store_amount_positive');
    t.date = date;
    t.fromName = fromName.trim();
    t.toName = toName.trim();
    t.amount = amount;
    t.channel = channel;
    t.remarks = remarks.trim();
    persist();
    showToast(tr(lang, 'store_entry_updated'));
    return null;
  }

  Future<void> deleteArifTransfer(ArifTransfer t) async {
    db.arifTransfers.removeWhere((x) => x.id == t.id);
    await persist();
    showToast(tr(lang, 'store_entry_deleted'));
  }

  String? addArifSummaryRow(String description, double transfer, double weight, double amount) {
    if (description.trim().isEmpty) return tr(lang, 'store_name_required');
    db.arifSummary.add(ArifSummaryRow(
      id: newId(),
      description: description.trim(),
      transferAmount: transfer,
      weightKg: weight,
      amount: amount,
    ));
    persist();
    return null;
  }

  String? updateArifSummaryRow(ArifSummaryRow r, String description, double transfer,
      double weight, double amount) {
    if (description.trim().isEmpty) return tr(lang, 'store_name_required');
    r.description = description.trim();
    r.transferAmount = transfer;
    r.weightKg = weight;
    r.amount = amount;
    persist();
    showToast(tr(lang, 'store_entry_updated'));
    return null;
  }

  Future<void> deleteArifSummaryRow(ArifSummaryRow r) async {
    db.arifSummary.removeWhere((x) => x.id == r.id);
    await persist();
  }

  String? addArifReport(String date, double weightKg, String status) {
    if (weightKg <= 0) return tr(lang, 'store_amount_positive');
    db.arifReports.add(ArifReportEntry(
      id: newId(),
      date: date,
      weightKg: weightKg,
      status: status.trim().isEmpty ? 'Report received' : status.trim(),
    ));
    persist();
    return null;
  }

  String? updateArifReport(ArifReportEntry e, String date, double weightKg, String status) {
    if (weightKg <= 0) return tr(lang, 'store_amount_positive');
    e.date = date;
    e.weightKg = weightKg;
    e.status = status.trim().isEmpty ? 'Report received' : status.trim();
    persist();
    showToast(tr(lang, 'store_entry_updated'));
    return null;
  }

  Future<void> deleteArifReport(ArifReportEntry e) async {
    db.arifReports.removeWhere((x) => x.id == e.id);
    await persist();
  }

  String? addArifTabEntry(String tabId, String date, Map<String, String> values, double amount) {
    db.arifTabEntries.add(ArifTabEntry(
      id: newId(),
      tabId: tabId,
      date: date,
      values: Map<String, String>.from(values),
      amount: amount,
    ));
    persist();
    return null;
  }

  String? updateArifTabEntry(ArifTabEntry e, String date, Map<String, String> values, double amount) {
    e.date = date;
    e.values = Map<String, String>.from(values);
    e.amount = amount;
    persist();
    showToast(tr(lang, 'store_entry_updated'));
    return null;
  }

  Future<void> deleteArifTabEntry(ArifTabEntry e) async {
    db.arifTabEntries.removeWhere((x) => x.id == e.id);
    await persist();
  }

  // ---------- home / report helpers (build #11) ----------

  double get todaySales => db.sales
      .where((s) => s.type != 'quotation' && s.date == todayStr())
      .fold(0.0, (sum, s) => sum + s.total);
  double get todayExpense => db.expenses
      .where((e) => e.date == todayStr())
      .fold(0.0, (sum, e) => sum + e.amount);
  double get khataReceivable => db.customers
      .where((c) => c.balance > 0)
      .fold(0.0, (sum, c) => sum + c.balance);
  int get stockItemsCount => db.products.length;

  /// Mahine ke har din ki sales (graph ke liye), din 1..N.
  List<double> dailySales(String month) {
    final parts = month.split('-');
    final y = int.tryParse(parts[0]) ?? DateTime.now().year;
    final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 1) : 1;
    final days = DateTime(y, m + 1, 0).day;
    final out = List<double>.filled(days, 0);
    for (final s in db.sales) {
      if (s.type == 'quotation' || !s.date.startsWith(month)) continue;
      final d = int.tryParse(s.date.substring(8, 10)) ?? 0;
      if (d >= 1 && d <= days) out[d - 1] += s.total;
    }
    return out;
  }

  /// Pichle 7 din ki sales (Home Weekly Sales graph).
  List<double> weeklySales() {
    final now = DateTime.now();
    final out = List<double>.filled(7, 0);
    for (var i = 0; i < 7; i++) {
      final d = DateTime(now.year, now.month, now.day).subtract(Duration(days: 6 - i));
      final key = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      out[i] = db.sales
          .where((s) => s.type != 'quotation' && s.date == key)
          .fold(0.0, (sum, s) => sum + s.total);
    }
    return out;
  }

  /// Is hafte (pichle 7 din) ki sales ka pichle hafte se % farq.
  /// Pichle hafte sales zero ho to null (jhoota % nahi dikhana).
  int? salesTrendPct() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    double sumRange(int fromDaysAgo, int toDaysAgo) {
      var sum = 0.0;
      for (var i = fromDaysAgo; i <= toDaysAgo; i++) {
        final d = today.subtract(Duration(days: i));
        final key = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
        sum += db.sales
            .where((s) => s.type != 'quotation' && s.date == key)
            .fold(0.0, (a, s) => a + s.total);
      }
      return sum;
    }

    final thisWeek = sumRange(0, 6);
    final lastWeek = sumRange(7, 13);
    if (lastWeek <= 0) return null;
    return ((thisWeek - lastWeek) / lastWeek * 100).round();
  }

  /// Sab se naye bills/invoices (Home Recent Bills) — naye pehle.
  List<Sale> recentBills(int n) {
    final list = db.sales.where((s) => s.type != 'quotation').toList()
      ..sort((a, b) {
        final d = b.date.compareTo(a.date);
        return d != 0 ? d : b.number.compareTo(a.number);
      });
    return list.take(n).toList();
  }

  // ---------- stock history ----------

  /// Ek product ki stock history — nayi entry pehle.
  List<StockMove> stockHistoryFor(String productId) {
    final list = db.movements.where((m) => m.productId == productId).toList();
    list.sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  // ---------- report ----------
  /// Splits one sale's gross profit into realised (paid) vs pending
  /// (udhaar). Fully paid -> all realised; unpaid -> all pending;
  /// partly paid -> pro-rata by paid/total. Quotations never reach here.
  /// Bill-level discount munafa kam karta hai — customer ne kam paise
  /// diye, to munafa bhi kam hua.
  (double, double) _splitProfit(Sale s) {
    var gross = 0.0;
    for (final it in s.items) {
      gross += (it.price - it.cost) * it.qtyPieces;
    }
    gross -= s.discount;
    if (s.total <= 0) return (0.0, gross);
    final ratio = (s.paid / s.total).clamp(0.0, 1.0);
    return (gross * ratio, gross * (1 - ratio));
  }

  ReportData reportFor(String month) {
    final sales = db.sales.where((s) => s.date.startsWith(month) && s.type != 'quotation').toList();
    var totalSale = 0.0;
    var totalCost = 0.0;
    var due = 0.0;
    var noCost = false;
    final perProd = <String, Map<String, dynamic>>{};
    var billsCount = 0;
    var grossRealised = 0.0;
    var grossPending = 0.0;
    for (final s in sales) {
      totalSale += s.total;
      totalCost += s.costTotal;
      due += s.total - s.paid;
      billsCount++;
      final split = _splitProfit(s);
      grossRealised += split.$1;
      grossPending += split.$2;
      for (final it in s.items) {
        final row = perProd.putIfAbsent(it.name, () => {'name': it.name, 'qty': 0, 'rev': 0.0, 'cost': 0.0});
        row['qty'] = (row['qty'] as int) + it.qtyPieces;
        row['rev'] = (row['rev'] as double) + it.qtyPieces * it.price;
        row['cost'] = (row['cost'] as double) + it.qtyPieces * it.cost;
        if (it.cost <= 0) noCost = true;
      }
    }
    final quotsCount = db.sales.where((s) => s.date.startsWith(month) && s.type == 'quotation').length;
    final exps = db.expenses.where((x) => x.date.startsWith(month)).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    var totalExp = 0.0;
    for (final x in exps) {
      totalExp += x.amount;
    }
    final gross = totalSale - totalCost;
    return ReportData(
      month: month,
      totalSale: totalSale,
      totalCost: totalCost,
      gross: gross,
      grossRealised: grossRealised,
      grossPending: grossPending,
      totalExp: totalExp,
      net: gross - totalExp,
      netRealised: grossRealised - totalExp,
      due: due,
      noCost: noCost,
      perProd: perProd.values.toList(),
      exps: exps,
      billsCount: billsCount,
      quotsCount: quotsCount,
    );
  }

  /// Kisi din ke products ka munafa — har product: qty, revenue, cost,
  /// gross, realised, pending. Bill discount items mein revenue ke
  /// hisaab se baanta jata hai, taake rows ka total din ke total se mile.
  List<Map<String, dynamic>> perProductForDay(String date) {
    final rows = <String, Map<String, dynamic>>{};
    for (final s in db.sales) {
      if (s.type == 'quotation') continue;
      if (s.date != date) continue;
      final sub = s.items.fold<double>(0, (t, it) => t + it.qtyPieces * it.price);
      final ratio = s.total <= 0 ? 0.0 : (s.paid / s.total).clamp(0.0, 1.0);
      for (final it in s.items) {
        final rev = it.qtyPieces * it.price;
        final cst = it.qtyPieces * it.cost;
        final allocDisc = (sub > 0 && s.discount > 0) ? s.discount * rev / sub : 0.0;
        final gross = rev - cst - allocDisc;
        final row = rows.putIfAbsent(it.name, () => {
              'name': it.name,
              'qty': 0,
              'rev': 0.0,
              'cost': 0.0,
              'gross': 0.0,
              'realised': 0.0,
              'pending': 0.0,
            });
        row['qty'] = (row['qty'] as int) + it.qtyPieces;
        row['rev'] = (row['rev'] as double) + rev;
        row['cost'] = (row['cost'] as double) + cst;
        row['gross'] = (row['gross'] as double) + gross;
        row['realised'] = (row['realised'] as double) + gross * ratio;
        row['pending'] = (row['pending'] as double) + gross * (1 - ratio);
      }
    }
    final list = rows.values.toList()
      ..sort((a, b) => (b['gross'] as double).compareTo(a['gross'] as double));
    return list;
  }

  // ---------- home stats ----------
  /// Stock ki kul value, sale rate par (stock pieces × sale price).
  double stockValue() {
    var v = 0.0;
    for (final p in db.products) {
      v += p.totalPieces * p.price;
    }
    return v;
  }

  HomeStats homeStats({String? month}) {
    final today = todayStr();
    final m = month ?? monthStr(DateTime.now());
    var todaySale = 0.0;
    var todayCash = 0.0;
    var todayCredit = 0.0;
    var todayProfitRealised = 0.0;
    var todayProfitPending = 0.0;
    var todayMoneyInBills = 0.0;
    var todayNoCost = false;
    var monthNoCost = false;
    var monthSale = 0.0;
    var monthProfitRealised = 0.0;
    var monthProfitPending = 0.0;
    for (final s in db.sales) {
      if (s.type == 'quotation') continue;
      final paid = s.paid.clamp(0.0, s.total);
      if (s.date == today) {
        todaySale += s.total;
        todayCash += paid;
        todayCredit += s.total - paid;
        todayMoneyInBills += paid;
        final split = _splitProfit(s);
        todayProfitRealised += split.$1;
        todayProfitPending += split.$2;
        for (final it in s.items) {
          if (it.cost <= 0) todayNoCost = true;
        }
      }
      if (s.date.startsWith(m)) {
        monthSale += s.total;
        final split = _splitProfit(s);
        monthProfitRealised += split.$1;
        monthProfitPending += split.$2;
        for (final it in s.items) {
          if (it.cost <= 0) monthNoCost = true;
        }
      }
    }
    var totalDue = 0.0;
    var todayMoneyInKhata = 0.0;
    for (final c in db.customers) {
      if (c.balance > 0) totalDue += c.balance;
      // Aaj khata mein aayi payments (purane bills par) — aaj mile paise.
      for (final e in c.entries) {
        if (e.type == 'payment' && e.date == today) {
          todayMoneyInKhata += e.amount;
        }
      }
    }
    var low = 0;
    for (final p in db.products) {
      if (p.totalPieces <= 0) low++;
    }
    return HomeStats(
      totalProducts: db.products.length,
      lowStock: low,
      todaySale: todaySale,
      todayCash: todayCash,
      todayCredit: todayCredit,
      todayProfitRealised: todayProfitRealised,
      todayProfitPending: todayProfitPending,
      todayMoneyIn: todayMoneyInBills + todayMoneyInKhata,
      todayMoneyInBills: todayMoneyInBills,
      todayMoneyInKhata: todayMoneyInKhata,
      todayNoCost: todayNoCost,
      monthNoCost: monthNoCost,
      monthSale: monthSale,
      totalDue: totalDue,
      monthProfitRealised: monthProfitRealised,
      monthProfitPending: monthProfitPending,
    );
  }

  /// Ek din ka munafa (mila hua vs baqaya) + us din ki sale.
  (double, double, double) profitForDay(String date) {
    var realised = 0.0, pending = 0.0, sale = 0.0;
    for (final s in db.sales) {
      if (s.type == 'quotation' || s.date != date) continue;
      sale += s.total;
      final split = _splitProfit(s);
      realised += split.$1;
      pending += split.$2;
    }
    return (realised, pending, sale);
  }

  /// Ek mahine ka munafa (mila hua vs baqaya) + us mahine ki sale.
  (double, double, double) profitForMonth(String month) {
    var realised = 0.0, pending = 0.0, sale = 0.0;
    for (final s in db.sales) {
      if (s.type == 'quotation' || !s.date.startsWith(month)) continue;
      sale += s.total;
      final split = _splitProfit(s);
      realised += split.$1;
      pending += split.$2;
    }
    return (realised, pending, sale);
  }

  /// Jin mahinon mein sale hui (naye se purana), current month hamesha
  /// pehle — Home ke month switcher ke liye.
  List<String> availableMonths() {
    final set = <String>{monthStr(DateTime.now())};
    for (final s in db.sales) {
      if (s.date.length >= 7) set.add(s.date.substring(0, 7));
    }
    final list = set.toList()..sort((a, b) => b.compareTo(a));
    return list;
  }

  /// Ab tak ka kul hisaab: kitne products beche, kitne paise aaye,
  /// kul munafa (mila hua vs baqaya), kul kharchay.
  OverallTotals overallTotals() {
    var sold = 0;
    var moneyIn = 0.0;
    var revenue = 0.0;
    var realised = 0.0;
    var pending = 0.0;
    var bills = 0;
    for (final s in db.sales) {
      if (s.type == 'quotation') continue;
      bills++;
      revenue += s.total;
      moneyIn += s.paid.clamp(0.0, s.total);
      final split = _splitProfit(s);
      realised += split.$1;
      pending += split.$2;
      for (final it in s.items) {
        sold += it.qtyPieces;
      }
    }
    var exp = 0.0;
    for (final x in db.expenses) {
      exp += x.amount;
    }
    return OverallTotals(
      productsSold: sold,
      moneyIn: moneyIn,
      revenue: revenue,
      profitRealised: realised,
      profitPending: pending,
      totalExp: exp,
      billsCount: bills,
    );
  }

  /// Top customers — kul sale ke hisaab se, sab se zyada khareedne
  /// wala pehle. Har row: name, bills, total, paid, baqaya.
  List<Map<String, dynamic>> topCustomers({int limit = 5}) {
    final rows = <Map<String, dynamic>>[];
    for (final c in db.customers) {
      final bills = db.sales.where((s) => s.customerId == c.id && s.type != 'quotation').toList();
      var total = 0.0, paid = 0.0;
      for (final s in bills) {
        total += s.total;
        paid += s.paid;
      }
      if (bills.isEmpty && c.balance <= 0) continue;
      rows.add({
        'customer': c,
        'name': c.name,
        'bills': bills.length,
        'total': total,
        'paid': paid,
        'due': total - paid,
      });
    }
    rows.sort((a, b) => (b['total'] as double).compareTo(a['total'] as double));
    return rows.take(limit).toList();
  }

  /// Product-wise munafa — ab tak, sab se zyada munafa wala pehle.
  List<Map<String, dynamic>> productProfitAllTime() {
    final perProd = <String, Map<String, dynamic>>{};
    for (final s in db.sales) {
      if (s.type == 'quotation') continue;
      for (final it in s.items) {
        final row = perProd.putIfAbsent(
            it.name, () => {'name': it.name, 'qty': 0, 'rev': 0.0, 'cost': 0.0});
        row['qty'] = (row['qty'] as int) + it.qtyPieces;
        row['rev'] = (row['rev'] as double) + it.qtyPieces * it.price;
        row['cost'] = (row['cost'] as double) + it.qtyPieces * it.cost;
      }
    }
    final list = perProd.values.toList();
    list.sort((a, b) =>
        ((b['rev'] as double) - (b['cost'] as double))
            .compareTo((a['rev'] as double) - (a['cost'] as double)));
    return list;
  }

  /// Udhaar follow-up: jinka baqaya hai, sab se purane udhaar wala
  /// pehle. Har row: customer, balance, din (sab se purane baqaya bill
  /// se aaj tak), aur us bill ki tareekh.
  List<Map<String, dynamic>> followUpList() {
    final today = DateTime.now();
    final rows = <Map<String, dynamic>>[];
    for (final c in db.customers) {
      if (c.balance <= 0) continue;
      DateTime? oldest;
      for (final s in db.sales) {
        if (s.customerId != c.id || s.type == 'quotation') continue;
        if (s.total - s.paid <= 0) continue;
        final d = DateTime.tryParse(s.date);
        if (d != null && (oldest == null || d.isBefore(oldest))) oldest = d;
      }
      // Bill na mile (sirf opening udhaar) to sab se purani entry ki tareekh lo.
      oldest ??= c.entries
          .map((e) => DateTime.tryParse(e.date))
          .whereType<DateTime>()
          .fold<DateTime?>(null, (a, b) => a == null || b.isBefore(a) ? b : a);
      final days = oldest == null ? 0 : today.difference(oldest).inDays;
      rows.add({'customer': c, 'balance': c.balance, 'days': days, 'since': oldest});
    }
    rows.sort((a, b) => (b['days'] as int).compareTo(a['days'] as int));
    return rows;
  }

  /// Is customer ke wo bills jo abhi khata mein nahi hain: naam ya
  /// customerId se is ke hain, par koi khata entry nahi bani.
  List<Sale> missingBillsFor(Customer c) {
    final name = c.name.toLowerCase();
    return db.sales
        .where((s) =>
            s.type != 'quotation' &&
            !_saleHasKhataEntry(s.id) &&
            (s.customerId == c.id || s.customerName.toLowerCase() == name))
        .toList();
  }

  /// Customer ke saare missing bills ek saath khata mein jodo.
  /// Returns kitne jode gaye.
  int attachAllMissing(Customer c) {
    var n = 0;
    for (final s in missingBillsFor(c)) {
      if (attachSaleToCustomer(s, c.id) == null) n++;
    }
    return n;
  }

  /// Purana bill dobara banao: wahi items, wahi quantities cart mein
  /// daalo (quantity save karne se pehle badli ja sakti hai).
  /// Quotation dobara nahi banaya jata.
  void repeatBill(Sale sale) {
    if (sale.type == 'quotation') return;
    cart.clear();
    docType = sale.type == 'invoice' ? 'invoice' : 'bill';
    custNameCtrl.text = sale.customerName;
    custPhoneCtrl.text = sale.customerPhone;
    discountCtrl.text = '${sale.discount.toInt()}';
    paidNowCtrl.text = '0';
    for (final it in sale.items) {
      final p = findProduct(it.productId);
      if (p == null || it.qtyPieces <= 0) continue;
      cart.add(CartItem(productId: p.id, qtyPieces: it.qtyPieces, useBig: p.hasBigUnit));
    }
    notifyListeners();
  }

  /// Sales search: bill number, customer naam ya tareekh se dhoondo.
  /// Tareekh '2026-12-08' ya '08-12-2026' dono tarah likhi ja sakti hai.
  List<Sale> filteredSales() {
    final q = salesQuery.trim().toLowerCase();
    final base = db.sales.where((s) => salesFilter == 'all' || s.type == salesFilter).toList();
    if (q.isEmpty) return base;
    return base.where((s) {
      return s.number.toLowerCase().contains(q) ||
          s.customerName.toLowerCase().contains(q) ||
          s.date.contains(q) ||
          fmtDate(s.date).contains(q);
    }).toList();
  }

  // ---------- reset ----------

  Future<void> clearData(String key) async {
    if (key == 'sales' || key == 'all') {
      db.sales = [];
      db.counters = Counters();
      for (final c in db.customers) {
        c.entries.removeWhere((e) => e.saleId.isNotEmpty);
      }
    }
    if (key == 'movements' || key == 'all') {
      db.movements = [];
    }
    if (key == 'customers' || key == 'all') {
      db.customers = [];
    }
    if (key == 'expenses' || key == 'all') {
      db.expenses = [];
    }
    if (key == 'all') {
      db.workers = [];
      db.arifTransfers = [];
      db.arifSummary = [];
      db.arifReports = [];
      db.arifTabEntries = [];
      db.customTabs = [];
    }
    await persist();
  }

  /// CLEAR ALL DATA — sab kuch: products, sales, customers/khata,
  /// stock history, kharchay, counters — aur cloud Firestore doc bhi
  /// (warna sync sab wapas le aata). Company profile template
  /// defaults par wapas, aur setup wizard dobara dikhega.
  /// Local save cloud delete se pehle hota hai taake offline bhi
  /// khaali state save ho jaye.
  Future<void> clearAllData() async {
    db = AppDb();
    cart.clear();
    custNameCtrl.clear();
    custPhoneCtrl.clear();
    discountCtrl.text = '0';
    paidNowCtrl.text = '0';
    localUpdatedAt = 0;
    lastSyncAt = 0;
    setupDone = false;
    _variantSel.clear();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_updatedAtKey, 0);
    await prefs.setInt(_lastSyncKey, 0);
    await prefs.setBool(_setupDoneKey, false);
    await prefs.setString(_storeKey, jsonEncode(db.toJson()));
    // Cloud doc delete — fail ho to khamoshi se chhodo; agli save par
    // khaali data upar jayega aur cloud bhi khaali ho jayega.
    try {
      await CloudSync.deleteCloudDoc();
    } catch (_) {}
    notifyListeners();
  }

  // ---------- demo data / import ----------

  /// Demo mode: sample products + ek sample customer, taake company
  /// app dekh/ttry kar sake. Clear All Data isay bhi saaf kar deta hai.
  /// Pehle se maujooda naam dobara add nahi hote.
  Future<void> loadDemoData() async {
    final demo = <Product>[
      Product(id: newId(), name: 'Demo Filling — Strawberry', category: 'Filling', unit: 'piece', perCarton: 2, detail: '5 kg bucket', price: 6000, cost: 4500, barcode: '', packaging: '5 kg bucket'),
      Product(id: newId(), name: 'Demo Sauce — Chocolate', category: 'Sauce', unit: 'piece', perCarton: 12, detail: '1300 ml bottle', price: 1300, cost: 950, barcode: '', packaging: '1300 ml bottle'),
      Product(id: newId(), name: 'Demo Glazed Cherry', category: '', unit: 'kg', perCarton: 16, detail: '16 kg bucket', price: 1400, cost: 1000, barcode: '', packaging: '16 kg bucket'),
      Product(id: newId(), name: 'Demo Khasta', category: '', unit: 'kg', perCarton: 1, detail: 'Kg', price: 1600, cost: 1200, barcode: '', packaging: 'Kg'),
    ];
    var changed = false;
    for (final p in demo) {
      if (db.products.any((x) => x.name.toLowerCase() == p.name.toLowerCase())) continue;
      if (p.barcode.isEmpty) p.barcode = nextBarcode();
      db.products.add(p);
      changed = true;
    }
    if (!db.customers.any((c) => c.name.toLowerCase() == 'demo bakery')) {
      db.customers.add(Customer(id: newId(), name: 'Demo Bakery', phone: '03000000000'));
      changed = true;
    }
    if (changed) await persist();
  }

  /// Products CSV import karo (wizard step 2 se). Returns (added, errors).
  Future<({int added, List<String> errors})> importProductsCsv(String text) async {
    final result = parseProductsCsv(text);
    var added = 0;
    for (final p in result.products) {
      if (db.products.any((x) => x.name.trim().toLowerCase() == p.name.trim().toLowerCase())) {
        continue;
      }
      if (p.barcode.isEmpty) p.barcode = nextBarcode();
      db.products.add(p);
      added++;
    }
    if (added > 0) await persist();
    return (added: added, errors: result.errors);
  }
}
