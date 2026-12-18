// Delete security: har delete se pehle user ka set kiya hua code
// manga jata hai. Code set na ho to pehle delete par code set
// karwana parta hai — taake company ke data par hamesha lock ho.
// (Gmail ka password app ke andar kabhi nahi manga jata.)
import 'package:flutter/material.dart';
import '../helpers.dart';
import '../lang.dart';
import 'cloud_sync.dart';
import 'store.dart';
import 'theme.dart';

/// Delete gate kis tareeqe se tasdeeq mangega:
/// - signed-in email/password account: account password se reauth
/// - signed-in Google account: Google se dobara confirm (reauth)
/// - offline + code set: app lock code
/// - offline + code nahi: pehle code set karwana
/// Signed-in user ke paas code bhi set ho to code fallback bhi milta
/// hai (reauth fail ho jaye to delete hamesha ke liye band na ho).
enum DeleteGateMode { reauthPassword, reauthGoogle, code, setCode }

DeleteGateMode deleteGateMode({
  required bool signedIn,
  required bool passwordAccount,
  required bool hasCode,
}) {
  if (signedIn) {
    return passwordAccount ? DeleteGateMode.reauthPassword : DeleteGateMode.reauthGoogle;
  }
  return hasCode ? DeleteGateMode.code : DeleteGateMode.setCode;
}

/// Delete confirm + tasdeeq. Tasdeeq kamyab ho to true; warna
/// false aur kuch delete nahi hota.
Future<bool> confirmDeleteWithCode(
  BuildContext context,
  AppState st, {
  required String title,
  required String body,
}) async {
  var ok = false;
  final codeCtrl = TextEditingController();
  final passCtrl = TextEditingController();
  final newCtrl = TextEditingController();
  final confirmCtrl = TextEditingController();
  final signedIn = CloudSync.currentUser != null;
  final mode = deleteGateMode(
    signedIn: signedIn,
    passwordAccount: CloudSync.isPasswordAccount,
    hasCode: st.hasDeleteCode,
  );
  await showAppModal<void>(
    context,
    StatefulBuilder(
      builder: (ctx, setM) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: oswaldStyle(size: 18)),
          const SizedBox(height: 8),
          Text(body, style: const TextStyle(fontSize: 14)),
          const SizedBox(height: 14),
          if (mode == DeleteGateMode.reauthPassword) ...[
            Text(tr(st.lang, 'sec_reauth_note'),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            FieldLabel(tr(st.lang, 'sec_account_password')),
            TextField(controller: passCtrl, obscureText: true, decoration: fieldDecoration()),
          ] else if (mode == DeleteGateMode.reauthGoogle) ...[
            Text(tr(st.lang, 'sec_reauth_note'),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            FrostButton(tr(st.lang, 'sec_reauth_google'), kind: BtnKind.primary, block: true, onPressed: () async {
              final r = await CloudSync.reauthenticate();
              if (r.ok) {
                ok = true;
                if (ctx.mounted) Navigator.of(ctx).pop();
              } else {
                showToast(tr(st.lang, 'sec_reauth_failed'));
              }
            }),
          ],
          if (mode == DeleteGateMode.code || (signedIn && st.hasDeleteCode)) ...[
            if (signedIn) ...[
              const SizedBox(height: 12),
              Muted(tr(st.lang, 'sec_or_code'), size: 12),
              const SizedBox(height: 6),
            ],
            FieldLabel(tr(st.lang, 'sec_enter')),
            TextField(
              controller: codeCtrl,
              obscureText: true,
              decoration: fieldDecoration(hint: '••••'),
            ),
          ] else if (mode == DeleteGateMode.setCode) ...[
            Text(tr(st.lang, 'sec_first_delete'),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            FieldLabel(tr(st.lang, 'sec_new')),
            TextField(controller: newCtrl, obscureText: true, decoration: fieldDecoration()),
            const SizedBox(height: 10),
            FieldLabel(tr(st.lang, 'sec_confirm')),
            TextField(controller: confirmCtrl, obscureText: true, decoration: fieldDecoration()),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FrostButton(tr(st.lang, 'sec_delete_confirm'), kind: BtnKind.danger, onPressed: () async {
                  // Code dala ho to code se tasdeeq (offline ya fallback).
                  if (codeCtrl.text.isNotEmpty) {
                    if (!st.verifyDeleteCode(codeCtrl.text)) {
                      showToast(tr(st.lang, 'sec_wrong'));
                      return;
                    }
                    ok = true;
                    if (ctx.mounted) Navigator.of(ctx).pop();
                    return;
                  }
                  if (mode == DeleteGateMode.reauthPassword) {
                    final r = await CloudSync.reauthenticate(emailPassword: passCtrl.text);
                    if (!r.ok) {
                      showToast(tr(st.lang, 'sec_reauth_failed'));
                      return;
                    }
                    ok = true;
                    if (ctx.mounted) Navigator.of(ctx).pop();
                    return;
                  }
                  if (mode == DeleteGateMode.reauthGoogle) {
                    // Google confirm button upar hai; yahan sirf code fallback.
                    showToast(tr(st.lang, 'sec_reauth_failed'));
                    return;
                  }
                  if (mode == DeleteGateMode.code) {
                    showToast(tr(st.lang, 'sec_wrong'));
                    return;
                  }
                  // setCode: pehle code set karo, phir delete.
                  final code = newCtrl.text.trim();
                  if (code.length < 4) {
                    showToast(tr(st.lang, 'sec_too_short'));
                    return;
                  }
                  if (code != confirmCtrl.text.trim()) {
                    showToast(tr(st.lang, 'sec_mismatch'));
                    return;
                  }
                  await st.setDeleteCode(code);
                  showToast(tr(st.lang, 'sec_saved'));
                  ok = true;
                  if (ctx.mounted) Navigator.of(ctx).pop();
                }),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FrostButton(tr(st.lang, 'common_cancel'), onPressed: () => Navigator.of(ctx).pop()),
              ),
            ],
          ),
        ],
      ),
    ),
  );
  return ok;
}

/// Settings se code set/badlo. Code laga ho to pehle purana code
/// sahi dalna hoga.
Future<void> showSetDeleteCodeDialog(BuildContext context, AppState st) async {
  final curCtrl = TextEditingController();
  final newCtrl = TextEditingController();
  final confirmCtrl = TextEditingController();
  await showAppModal<void>(
    context,
    StatefulBuilder(
      builder: (ctx, setM) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(tr(st.lang, 'sec_title'), style: oswaldStyle(size: 18)),
          const SizedBox(height: 6),
          Muted(tr(st.lang, 'sec_sub'), size: 12),
          const SizedBox(height: 12),
          if (st.hasDeleteCode) ...[
            FieldLabel(tr(st.lang, 'sec_current')),
            TextField(controller: curCtrl, obscureText: true, decoration: fieldDecoration()),
            const SizedBox(height: 10),
          ],
          FieldLabel(tr(st.lang, 'sec_new')),
          TextField(controller: newCtrl, obscureText: true, decoration: fieldDecoration()),
          const SizedBox(height: 10),
          FieldLabel(tr(st.lang, 'sec_confirm')),
          TextField(controller: confirmCtrl, obscureText: true, decoration: fieldDecoration()),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FrostButton(tr(st.lang, 'common_save'), kind: BtnKind.primary, onPressed: () async {
                  if (st.hasDeleteCode && !st.verifyDeleteCode(curCtrl.text)) {
                    showToast(tr(st.lang, 'sec_wrong'));
                    return;
                  }
                  final code = newCtrl.text.trim();
                  if (code.length < 4) {
                    showToast(tr(st.lang, 'sec_too_short'));
                    return;
                  }
                  if (code != confirmCtrl.text.trim()) {
                    showToast(tr(st.lang, 'sec_mismatch'));
                    return;
                  }
                  await st.setDeleteCode(code);
                  showToast(tr(st.lang, 'sec_saved'));
                  if (ctx.mounted) Navigator.of(ctx).pop();
                }),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FrostButton(tr(st.lang, 'common_cancel'), onPressed: () => Navigator.of(ctx).pop()),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
