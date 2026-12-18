// First-run setup wizard — zero start ke baad company apna profile
// aur products khud set karti hai. Step 1: company profile (template
// values pehle se bhare hue — badal sakte hain). Step 2: products
// (add / CSV import / demo data). Finish par main app khulti hai.
// Maujooda data wale users ko wizard kabhi nahi dikhta (needsSetup).
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../helpers.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import 'screens_home_products.dart' show showProductModal;

class SetupWizardScreen extends StatefulWidget {
  const SetupWizardScreen({super.key});
  @override
  State<SetupWizardScreen> createState() => _SetupWizardScreenState();
}

class _SetupWizardScreenState extends State<SetupWizardScreen> {
  int _step = 0;
  bool _busy = false;

  late final TextEditingController _nameCtrl;
  late final TextEditingController _phone1Ctrl;
  late final TextEditingController _phone2Ctrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _webCtrl;
  late final TextEditingController _citiesCtrl;
  late final TextEditingController _taglineCtrl;
  late final TextEditingController _prefixCtrl;

  @override
  void initState() {
    super.initState();
    final p = context.read<AppState>().db.profile;
    _nameCtrl = TextEditingController(text: p.name);
    _phone1Ctrl = TextEditingController(text: p.phone1);
    _phone2Ctrl = TextEditingController(text: p.phone2);
    _emailCtrl = TextEditingController(text: p.email);
    _webCtrl = TextEditingController(text: p.website);
    _citiesCtrl = TextEditingController(text: p.cities);
    _taglineCtrl = TextEditingController(text: p.footerTagline);
    _prefixCtrl = TextEditingController(text: p.barcodePrefix);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phone1Ctrl.dispose();
    _phone2Ctrl.dispose();
    _emailCtrl.dispose();
    _webCtrl.dispose();
    _citiesCtrl.dispose();
    _taglineCtrl.dispose();
    _prefixCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveProfile(AppState st) async {
    final p = CompanyProfile(
      name: _nameCtrl.text.trim().isEmpty ? CompanyProfile.defaults().name : _nameCtrl.text.trim(),
      shortName: CompanyProfile.defaults().shortName,
      tagline: st.db.profile.tagline,
      phone1: _phone1Ctrl.text.trim(),
      phone2: _phone2Ctrl.text.trim(),
      email: _emailCtrl.text.trim(),
      website: _webCtrl.text.trim(),
      cities: _citiesCtrl.text.trim(),
      footerTagline: _taglineCtrl.text.trim(),
      barcodePrefix: _prefixCtrl.text.trim().isEmpty
          ? 'PF'
          : _prefixCtrl.text.trim().toUpperCase(),
    );
    // Short name: naam ka pehla hissa (e.g. 'Pak Feroza').
    final words = p.name.split(' ');
    if (words.length >= 2) p.shortName = '${words[0]} ${words[1]}';
    await st.updateProfile(p);
  }

  Future<void> _importCsv(AppState st) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv'],
      withData: true,
    );
    if (result == null || result.files.single.bytes == null) return;
    setState(() => _busy = true);
    final text = utf8.decode(result.files.single.bytes!);
    final res = await st.importProductsCsv(text);
    if (!mounted) return;
    setState(() => _busy = false);
    showToast(res.added > 0
        ? '${res.added} products add ho gaye${res.errors.isNotEmpty ? ' (${res.errors.length} lines skip)' : ''}'
        : 'Koi product add nahi hua${res.errors.isNotEmpty ? ' — ${res.errors.first}' : ''}');
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Image.asset('assets/logo.png', height: 96, fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const SizedBox(height: 96)),
              ),
              const SizedBox(height: 12),
              Center(
                child: Text('PAK FEROZA', style: oswaldStyle(size: 28, color: AppColors.brand3)),
              ),
              const Center(
                child: Text('Setup — pehli dafa', style: TextStyle(color: AppColors.ink2)),
              ),
              const SizedBox(height: 20),
              SegControl<int>(
                options: const [(0, '1 · Company'), (1, '2 · Products')],
                value: _step,
                onChanged: (v) => setState(() => _step = v),
              ),
              const SizedBox(height: 20),
              if (_step == 0) ...[
                const Text('Company profile',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                const Muted(
                    'Ye naam, phone aur website bills, quotations, rate list aur ledger par chhapte hain. Baad mein Settings se badal sakte ho.',
                    size: 12),
                const SizedBox(height: 14),
                const FieldLabel('Company ka poora naam *'),
                TextField(controller: _nameCtrl, decoration: fieldDecoration()),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const FieldLabel('Phone 1'),
                          TextField(controller: _phone1Ctrl, keyboardType: TextInputType.phone, decoration: fieldDecoration()),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const FieldLabel('Phone 2'),
                          TextField(controller: _phone2Ctrl, keyboardType: TextInputType.phone, decoration: fieldDecoration()),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const FieldLabel('Email'),
                TextField(controller: _emailCtrl, keyboardType: TextInputType.emailAddress, decoration: fieldDecoration()),
                const SizedBox(height: 10),
                const FieldLabel('Website'),
                TextField(controller: _webCtrl, decoration: fieldDecoration()),
                const SizedBox(height: 10),
                const FieldLabel('Sheher (cities)'),
                TextField(controller: _citiesCtrl, decoration: fieldDecoration()),
                const SizedBox(height: 10),
                const FieldLabel('Footer tagline'),
                TextField(controller: _taglineCtrl, decoration: fieldDecoration()),
                const SizedBox(height: 10),
                const FieldLabel('Barcode prefix (naye barcodes is se shuru honge)'),
                TextField(controller: _prefixCtrl, decoration: fieldDecoration()),
                const SizedBox(height: 16),
                FrostButton('Save karo aur products par jao', kind: BtnKind.primary, block: true,
                    onPressed: _busy
                        ? null
                        : () async {
                            await _saveProfile(st);
                            setState(() => _step = 1);
                          }),
              ] else ...[
                const Text('Products add karo',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                const Muted(
                    'App khaali shuru hoti hai — koi product pehle se nahi hai. Apne products khud add karo, CSV se import karo, ya demo data se dekh lo.',
                    size: 12),
                const SizedBox(height: 14),
                AppCard(
                  child: Row(
                    children: [
                      const Icon(Icons.inventory_2, color: AppColors.brand, size: 28),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          st.db.products.isEmpty
                              ? 'Abhi koi product nahi.'
                              : '${st.db.products.length} product${st.db.products.length > 1 ? 's' : ''} add ho gaye.',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                        ),
                      ),
                    ],
                  ),
                ),
                FrostButton('+ Product add karo', kind: BtnKind.primary, block: true,
                    onPressed: () => showProductModal(context, st, null)),
                const SizedBox(height: 8),
                FrostButton('CSV file se import karo', block: true,
                    onPressed: _busy ? null : () => _importCsv(st)),
                const SizedBox(height: 8),
                FrostButton('Demo data bharo (dekhne ke liye)', block: true, onPressed: () async {
                  await st.loadDemoData();
                  showToast('Demo data add ho gaya');
                }),
                const SizedBox(height: 16),
                FrostButton('Shuru karo', kind: BtnKind.primary, block: true, onPressed: () async {
                  await st.setSetupDone(true);
                }),
                const SizedBox(height: 8),
                const Center(
                  child: Muted('Products baad mein bhi add kar sakte ho — Products tab se.', size: 12),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
