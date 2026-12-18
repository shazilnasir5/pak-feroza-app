// Scan popup (build #11 change #18) — Scan ab menu mein nahi hai.
// Bill/Products ka chhota Scan button ye popup kholta hai:
// Camera se scan (mobile), USB Scanner status + code field,
// Phone/Laptop connect (IP + code). Settings ka "Scan Settings"
// bhi yahi popup kholta hai — saari scan settings is ke andar hain.
import 'dart:async';
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import '../helpers.dart';
import '../lang.dart';
import '../phone_link.dart';
import '../store.dart';
import '../theme.dart';

bool get _isDesktopPlatform {
  switch (defaultTargetPlatform) {
    case TargetPlatform.windows:
    case TargetPlatform.macOS:
    case TargetPlatform.linux:
      return true;
    case TargetPlatform.android:
    case TargetPlatform.iOS:
    case TargetPlatform.fuchsia:
      return false;
  }
}

/// Scan popup kholo — mobile par bottom sheet, laptop par dialog.
/// Scan hone par st.handleCode chalta hai (beep + bill mein add).
Future<void> showScanPopup(BuildContext context, AppState st) async {
  final wide = MediaQuery.of(context).size.width >= 900;
  if (wide) {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: _ScanPopupContent(onClose: () => Navigator.of(ctx).pop()),
        ),
      ),
    );
  } else {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _ScanPopupContent(onClose: () => Navigator.of(ctx).pop()),
    );
  }
}

/// Settings ke liye embed hone wala scan-settings hissa.
class ScanSettingsSection extends StatelessWidget {
  const ScanSettingsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CardTitle(tr(st.lang, 'scan_title')),
          const SizedBox(height: 6),
          if (_isDesktopPlatform)
            const _PhoneLinkDesktopCard(active: true)
          else
            const _PhoneLinkMobileCard(),
          const SizedBox(height: 6),
          FrostButton(tr(st.lang, 'scan_camera'),
              icon: Icons.qr_code_scanner, onPressed: () => showScanPopup(context, st)),
        ],
      ),
    );
  }
}

/// Purani ScanScreen — ab main is par route nahi karta; kahin
/// reference reh jaye to popup wala content page ki tarah dikha do.
class ScanScreen extends StatelessWidget {
  final bool active;
  const ScanScreen({super.key, required this.active});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 110),
      children: const [_ScanPopupContent()],
    );
  }
}

class _ScanPopupContent extends StatefulWidget {
  final VoidCallback? onClose;
  const _ScanPopupContent({this.onClose});
  @override
  State<_ScanPopupContent> createState() => _ScanPopupContentState();
}

class _ScanPopupContentState extends State<_ScanPopupContent> with SingleTickerProviderStateMixin {
  MobileScannerController? _controller;
  bool _cameraOn = false;
  String _lastCode = '';
  DateTime _lastAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _scanBusy = false;
  String? _scanMsg;
  late final TextEditingController _codeCtrl;

  bool get _isDesktop => _isDesktopPlatform;

  @override
  void initState() {
    super.initState();
    _codeCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _controller?.dispose();
    super.dispose();
  }

  void _startCamera() {
    _controller ??= MobileScannerController(
      formats: const [
        BarcodeFormat.code39,
        BarcodeFormat.code128,
        BarcodeFormat.ean13,
        BarcodeFormat.ean8,
        BarcodeFormat.upcA,
        BarcodeFormat.upcE
      ],
      facing: CameraFacing.back,
    );
    setState(() => _cameraOn = true);
  }

  void _stopCamera() {
    _controller?.stop();
    if (mounted) setState(() => _cameraOn = false);
  }

  /// Phone link send mode: barcode laptop par bhejo, local add nahi.
  Future<bool> _sendToLaptop(String code) async {
    final st = context.read<AppState>();
    if (!st.phoneLinkConnected || !st.phoneLinkSendMode) return false;
    final ok = await PhoneLink.sendScan(st.phoneLinkIp, st.phoneLinkCode, code);
    if (!mounted) return true;
    showToast(tr(st.lang, ok ? 'phone_link_sent' : 'phone_link_send_fail'));
    return true;
  }

  /// Camera scan: product naam thodi der dikhao, phir handleCode
  /// (beep + add) aur popup band. Unknown code par toast, popup khula.
  void _onDetect(BarcodeCapture cap) async {
    final st = context.read<AppState>();
    if (cap.barcodes.isEmpty) return;
    final val = cap.barcodes.first.rawValue;
    if (val == null || val.isEmpty) return;
    final now = DateTime.now();
    if (val == _lastCode && now.difference(_lastAt).inMilliseconds < 2500) return;
    if (_scanBusy) return;
    if (await _sendToLaptop(val.trim())) {
      _lastCode = val;
      _lastAt = now;
      await Beeper.beep();
      return;
    }
    final p = st.findByBarcode(val.trim());
    if (p == null) {
      _lastCode = val;
      _lastAt = now;
      st.handleCode(val); // "Barcode ... ka product nahi mila" toast.
      return;
    }
    _scanBusy = true;
    _lastCode = val;
    _lastAt = now;
    setState(() => _scanMsg = trf(st.lang, 'scan_scanning', {'n': p.name}));
    await Future.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;
    st.handleCode(val.trim()); // beep + bill mein add + highlight.
    widget.onClose?.call();
  }

  Future<void> _submitCode() async {
    final st = context.read<AppState>();
    final code = _codeCtrl.text.trim();
    if (code.isEmpty) return;
    if (!await _sendToLaptop(code)) {
      st.handleCode(code);
    }
    _codeCtrl.clear();
    widget.onClose?.call();
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: AppColors.peachBg, borderRadius: BorderRadius.circular(13)),
                  child: const Icon(Icons.qr_code_scanner, size: 24, color: AppColors.chipOrangeText),
                ),
                const SizedBox(width: 11),
                Expanded(child: Text(tr(st.lang, 'scan_title'), style: oswaldStyle(size: 20))),
                if (widget.onClose != null)
                  InkWell(
                    onTap: widget.onClose,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        gradient: AppColors.frostGradient,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFDCE7F4)),
                      ),
                      child: const Icon(Icons.close, size: 18, color: AppColors.ink2),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            // Camera se scan (mobile); laptop par camera scan nahi hota.
            if (!_isDesktop) ...[
              if (_cameraOn) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox(
                    height: 240,
                    width: double.infinity,
                    child: MobileScanner(
                      key: const ValueKey('popup-mobile-scanner'),
                      controller: _controller,
                      onDetect: _onDetect,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Muted(tr(st.lang, 'scan_camera_hint'), size: 12.5),
                if (_scanMsg != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.greenBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.check_circle, size: 18, color: AppColors.ok),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(_scanMsg!,
                              style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.ok)),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                FrostButton(tr(st.lang, 'scan_camera_off'), onPressed: _stopCamera),
              ] else
                FrostButton(tr(st.lang, 'scan_camera'),
                    icon: Icons.photo_camera, kind: BtnKind.primary, block: true, onPressed: _startCamera),
              const SizedBox(height: 14),
            ] else ...[
              Muted(tr(st.lang, 'scan_usb_note'), size: 12.5),
              const SizedBox(height: 10),
            ],
            // USB Scanner status + code field.
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.greenBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                    child: const Icon(Icons.usb, size: 19, color: AppColors.ok),
                  ),
                  const SizedBox(width: 10),
                  Text('${tr(st.lang, 'scan_usb')}: ',
                      style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.heading)),
                  Text(tr(st.lang, 'scan_usb_connected'),
                      style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ok)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            FieldLabel(_isDesktop ? tr(st.lang, 'scan_usb_field') : tr(st.lang, 'scan_manual_hint')),
            TextField(
              controller: _codeCtrl,
              autofocus: _isDesktop,
              keyboardType: TextInputType.text,
              textInputAction: TextInputAction.done,
              decoration: fieldDecoration(hint: tr(st.lang, 'scan_barcode_hint'), icon: Icons.qr_code_2),
              onSubmitted: (_) => _submitCode(),
            ),
            const SizedBox(height: 14),
            // Phone/Laptop connect — laptop par IP + code dikhao,
            // mobile par IP + code daal kar connect karo.
            if (_isDesktop)
              const _PhoneLinkDesktopCard(active: true)
            else
              const _PhoneLinkMobileCard(),
          ],
        ),
      ),
    );
  }
}

/// Desktop: phone link server ki halat, laptop IP + 4-digit code,
/// phone se aaye scans suno aur handleCode se bill mein add karo.
/// Polling sirf jab ye card screen par ho (popup khula ho).
class _PhoneLinkDesktopCard extends StatefulWidget {
  final bool active;
  const _PhoneLinkDesktopCard({required this.active});
  @override
  State<_PhoneLinkDesktopCard> createState() => _PhoneLinkDesktopCardState();
}

class _PhoneLinkDesktopCardState extends State<_PhoneLinkDesktopCard> {
  PhoneLinkInfo? _info;
  bool _checked = false;
  bool _listening = true;
  String? _lastCode;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void didUpdateWidget(_PhoneLinkDesktopCard old) {
    super.didUpdateWidget(old);
    _syncPolling();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  void _syncPolling() {
    final want = widget.active && _listening && _info != null;
    if (want && _pollTimer == null) {
      _poll();
      _pollTimer = Timer.periodic(kPhoneLinkPollInterval, (_) => _poll());
    } else if (!want && _pollTimer != null) {
      _pollTimer!.cancel();
      _pollTimer = null;
    }
  }

  Future<void> _refresh() async {
    final info = await PhoneLink.fetchInfo('127.0.0.1');
    if (!mounted) return;
    setState(() {
      _info = info;
      _checked = true;
    });
    _syncPolling();
  }

  Future<void> _poll() async {
    final st = context.read<AppState>();
    final codes = await PhoneLink.fetchPending('127.0.0.1');
    if (!mounted || codes.isEmpty) return;
    for (final code in codes) {
      st.handleCode(code);
    }
    setState(() => _lastCode = codes.last);
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: CardTitle(tr(st.lang, 'scan_phone_connect'), icon: Icons.phone_iphone)),
              FrostButton(tr(st.lang, 'phone_link_refresh'), small: true, icon: Icons.refresh, onPressed: _refresh),
            ],
          ),
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: _info != null ? AppColors.greenBg : AppColors.wash,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(_info != null ? Icons.phone_iphone : Icons.phone_iphone_outlined,
                    size: 18, color: _info != null ? AppColors.ok : AppColors.muted),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  !_checked
                      ? '…'
                      : _info != null
                          ? tr(st.lang, 'phone_link_server_on')
                          : tr(st.lang, 'phone_link_server_off'),
                  style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.heading),
                ),
              ),
            ],
          ),
          if (_info != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                _LinkField(tr(st.lang, 'scan_ip'), _info!.lanIp ?? '127.0.0.1'),
                const SizedBox(width: 12),
                _LinkField(tr(st.lang, 'scan_code'), _info!.code),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(tr(st.lang, 'phone_link_listen'),
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
                Switch(
                  value: _listening,
                  onChanged: (v) {
                    setState(() => _listening = v);
                    _syncPolling();
                  },
                ),
              ],
            ),
            if (_lastCode != null) ...[
              const SizedBox(height: 4),
              Muted('${tr(st.lang, 'phone_link_last')}: $_lastCode', size: 12),
            ],
          ],
          const SizedBox(height: 6),
          Muted(tr(st.lang, 'phone_link_how'), size: 12),
        ],
      ),
    );
  }
}

/// IP / code dikhane wala chhota box (desktop card mein).
class _LinkField extends StatelessWidget {
  final String label;
  final String value;
  const _LinkField(this.label, this.value);
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        decoration: BoxDecoration(
          gradient: AppColors.frostGradient,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFDCE7F4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 11.5, color: AppColors.muted, fontWeight: FontWeight.w500)),
            const SizedBox(height: 2),
            Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.heading)),
          ],
        ),
      ),
    );
  }
}

/// Mobile only: laptop se jodo — laptop ka IP + pairing code dalo, phir
/// scan laptop par bhejo (local add ki jagah).
class _PhoneLinkMobileCard extends StatefulWidget {
  const _PhoneLinkMobileCard();
  @override
  State<_PhoneLinkMobileCard> createState() => _PhoneLinkMobileCardState();
}

class _PhoneLinkMobileCardState extends State<_PhoneLinkMobileCard> {
  late final TextEditingController _ipCtrl;
  late final TextEditingController _codeCtrl;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final st = context.read<AppState>();
    _ipCtrl = TextEditingController(text: st.phoneLinkIp);
    _codeCtrl = TextEditingController(text: st.phoneLinkCode);
  }

  @override
  void dispose() {
    _ipCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final st = context.read<AppState>();
    final ip = _ipCtrl.text.trim();
    final code = _codeCtrl.text.trim();
    if (ip.isEmpty || code.isEmpty) {
      showToast(tr(st.lang, 'phone_link_wrong'));
      return;
    }
    setState(() => _busy = true);
    final info = await PhoneLink.fetchInfo(ip);
    if (!mounted) return;
    setState(() => _busy = false);
    if (info == null || info.code != code) {
      showToast(tr(st.lang, 'phone_link_wrong'));
      return;
    }
    await st.setPhoneLink(ip: ip, code: code, connected: true);
    showToast(tr(st.lang, 'phone_link_connected'));
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CardTitle(tr(st.lang, 'scan_laptop_connect'), icon: Icons.laptop_mac),
          if (!st.phoneLinkConnected) ...[
            FieldLabel(tr(st.lang, 'scan_ip')),
            TextField(
              controller: _ipCtrl,
              keyboardType: TextInputType.text,
              decoration: fieldDecoration(hint: tr(st.lang, 'phone_link_ip_hint'), icon: Icons.wifi),
            ),
            const SizedBox(height: 10),
            FieldLabel(tr(st.lang, 'scan_code')),
            TextField(
              controller: _codeCtrl,
              keyboardType: TextInputType.number,
              decoration: fieldDecoration(hint: tr(st.lang, 'phone_link_code_hint'), icon: Icons.pin_outlined),
            ),
            const SizedBox(height: 12),
            FrostButton(
              _busy ? '…' : tr(st.lang, 'scan_connect'),
              kind: BtnKind.primary,
              block: true,
              icon: Icons.link,
              onPressed: _busy ? null : _connect,
            ),
          ] else ...[
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(color: AppColors.greenBg, borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.phone_iphone, size: 18, color: AppColors.ok),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('${tr(st.lang, 'phone_link_connected')} — ${st.phoneLinkIp}',
                      style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.heading)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(tr(st.lang, 'phone_link_send_mode'),
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
                Switch(
                  value: st.phoneLinkSendMode,
                  onChanged: (v) => st.setPhoneLinkSendMode(v),
                ),
              ],
            ),
            const SizedBox(height: 4),
            FrostButton(tr(st.lang, 'phone_link_disconnect'),
                onPressed: () => st.setPhoneLink(ip: '', code: '', connected: false)),
          ],
          const SizedBox(height: 6),
          Muted(tr(st.lang, 'phone_link_how'), size: 12),
        ],
      ),
    );
  }
}
