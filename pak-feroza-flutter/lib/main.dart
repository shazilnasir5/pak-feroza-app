// Pak Feroza — Flutter port of the standalone HTML app.
// Same features, same Roman Urdu text, blue/navy theme from the logo.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'cloud_sync.dart';
import 'helpers.dart';
import 'lang.dart';
import 'screens_home_products.dart';
import 'screens_bill.dart';
import 'screens_extra.dart';
import 'screens_arif.dart';
import 'screens_quotation.dart';
import 'screens_rest.dart';
import 'store.dart';
import 'theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  try {
    // Timeout zaroori: web par Firebase JS (gstatic CDN) na milne par
    // initializeApp() kabhi resolve nahi hota — bina timeout app safed
    // screen par atak jati hai. Timeout par offline mode mein chalegi.
    await CloudSync.initFirebase().timeout(const Duration(seconds: 8));
  } catch (_) {
    // Firebase na chale to bhi app offline chalegi.
  }
  runApp(const NATradersApp());
}

class NATradersApp extends StatelessWidget {
  const NATradersApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AppState>(
      create: (_) => AppState()..init(),
      child: Consumer<AppState>(
        builder: (context, st, _) => MaterialApp(
          title: 'Pak Feroza',
          debugShowCheckedModeBanner: false,
          navigatorKey: navigatorKey,
          theme: AppTheme.light(),
          // Bada text: poori app ka text 20% bara.
          builder: (ctx, child) => MediaQuery(
            data: MediaQuery.of(
              ctx,
            ).copyWith(textScaler: TextScaler.linear(st.bigText ? 1.2 : 1.0)),
            child: child!,
          ),
          home: const AuthGate(),
        ),
      ),
    );
  }
}

/// Decides what the user sees first: loading, login screen, a short
/// "sync ho raha hai" step after sign-in, or the main app.
/// (Setup wizard hata diya gaya 2026-12-09 — app seedha Home par khulti hai.)
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _offline = false;
  bool _signingIn = false;
  bool _syncing = false;
  String? _syncedUid;

  @override
  void initState() {
    super.initState();
    // Admin button se "wapas login" — offline mode bhi khatam.
    CloudSync.loginResetTick.addListener(_onLoginReset);
  }

  @override
  void dispose() {
    CloudSync.loginResetTick.removeListener(_onLoginReset);
    super.dispose();
  }

  void _onLoginReset() {
    if (mounted) setState(() => _offline = false);
  }

  @override
  Widget build(BuildContext context) {
    // Firebase available hi nahi (init fail) to seedha app kholo — offline.
    if (!CloudSync.available) {
      final loaded = context.select<AppState, bool>((s) => s.loaded);
      if (!loaded) {
        return _gateScaffold(
          const CircularProgressIndicator(color: AppColors.brand),
        );
      }
      return const HomeShell();
    }
    // Blink fix: AuthGate must NOT rebuild on every store notify (+/- tap).
    // It only needs `loaded`; auth state comes from the StreamBuilder.
    // `read` does not subscribe, so syncOnSignIn below stays usable.
    final st = context.read<AppState>();
    final loaded = context.select<AppState, bool>((s) => s.loaded);
    return StreamBuilder<User?>(
      stream: CloudSync.authStateChanges,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return _gateScaffold(
            const CircularProgressIndicator(color: AppColors.brand),
          );
        }
        final user = snap.data;
        if (user == null) {
          _syncedUid = null;
          if (!_offline) {
            return _LoginScreen(
              signingIn: _signingIn,
              onSignIn: () async {
                setState(() => _signingIn = true);
                final u = await CloudSync.signInWithGoogle();
                if (mounted) {
                  setState(() => _signingIn = false);
                  if (u == null) showToast(trc('auth_signin_failed'));
                }
              },
              onOffline: () => setState(() => _offline = true),
            );
          }
          // Offline mode: seedha main app.
          return const HomeShell();
        }
        if (!loaded) {
          return _gateScaffold(
            const CircularProgressIndicator(color: AppColors.brand),
          );
        }
        if (_syncedUid != user.uid) {
          _syncedUid = user.uid;
          _syncing = true;
          WidgetsBinding.instance.addPostFrameCallback((_) async {
            final msg = await st.syncOnSignIn();
            if (mounted) {
              setState(() => _syncing = false);
              if (msg != null) showToast(msg);
            }
          });
        }
        if (_syncing) {
          return _gateScaffold(
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: AppColors.brand),
                SizedBox(height: 16),
                Text(trc('auth_syncing'), style: TextStyle(fontSize: 15)),
              ],
            ),
          );
        }
        return const HomeShell();
      },
    );
  }
}

Widget _gateScaffold(Widget child) {
  return Scaffold(body: Center(child: child));
}

class _LoginScreen extends StatefulWidget {
  final bool signingIn;
  final VoidCallback onSignIn;
  final VoidCallback onOffline;
  const _LoginScreen({
    required this.signingIn,
    required this.onSignIn,
    required this.onOffline,
  });
  @override
  State<_LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<_LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _pass2Ctrl = TextEditingController();
  int _view = 0; // 0 = welcome, 1 = sign in, 2 = sign up
  bool get _signUp => _view == 2;
  bool _busy = false;
  bool _resetBusy = false;
  String? _error;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _pass2Ctrl.dispose();
    super.dispose();
  }

  bool _validEmail(String e) {
    final at = e.indexOf('@');
    return at > 0 && e.indexOf('.', at) > at + 1 && !e.contains(' ');
  }

  Future<void> _submitEmail() async {
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;
    if (!_validEmail(email)) {
      setState(() => _error = trc('login_email_bad'));
      return;
    }
    if (pass.length < 6) {
      setState(() => _error = trc('login_pass_short'));
      return;
    }
    if (_signUp && pass != _pass2Ctrl.text) {
      setState(() => _error = trc('login_pass_mismatch'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final res = _signUp
        ? await CloudSync.signUpWithEmail(email, pass)
        : await CloudSync.signInWithEmail(email, pass);
    if (!mounted) return;
    setState(() => _busy = false);
    if (res.error != null) {
      setState(
        () => _error = CloudSync.emailAuthError(
          context.read<AppState>().lang,
          res.error!,
        ),
      );
    }
    // Kamyabi par authStateChanges khud HomeShell ki taraf le jayega
    // aur wahan syncOnSignIn() chalega.
  }

  Future<void> _forgotPassword() async {
    final email = _emailCtrl.text.trim();
    if (!_validEmail(email)) {
      setState(() => _error = trc('login_email_first'));
      return;
    }
    setState(() {
      _resetBusy = true;
      _error = null;
    });
    final err = await CloudSync.sendPasswordReset(email);
    if (!mounted) return;
    setState(() => _resetBusy = false);
    if (err == null) {
      showToast(trfc('login_reset_sent', {'e': email}));
    } else {
      setState(
        () => _error = CloudSync.emailAuthError(
          context.read<AppState>().lang,
          err,
        ),
      );
    }
  }

  bool _showPass = false;

  // ---- Shazil ki design pic wala style (navy/orange, laal nahi) ----
  static const _headerGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFF26A1B), Color(0xFFC24E0E)],
  );
  static const _welcomeGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFF26A1B), Color(0xFF9A4A12), Color(0xFF0A2A5E)],
    stops: [0.0, 0.55, 1.0],
  );

  Widget _eyeToggle() {
    return GlassIconButton(
      _showPass ? Icons.visibility_off_outlined : Icons.visibility_outlined,
      onTap: () => setState(() => _showPass = !_showPass),
    );
  }

  /// Line wala field: chhota navy label upar, neeche underline.
  Widget _lineField({
    required String label,
    required TextEditingController controller,
    required String hint,
    bool password = false,
    bool emailCheck = false,
    TextInputType? keyboardType,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: AppColors.heading,
          ),
        ),
        TextField(
          controller: controller,
          obscureText: password && !_showPass,
          keyboardType: keyboardType,
          onChanged: emailCheck ? (_) => setState(() {}) : null,
          style: const TextStyle(fontSize: 15, color: AppColors.ink),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(fontSize: 14.5, color: AppColors.muted),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 9),
            enabledBorder: const UnderlineInputBorder(
              borderSide: BorderSide(color: AppColors.line, width: 1.2),
            ),
            focusedBorder: const UnderlineInputBorder(
              borderSide: BorderSide(color: AppColors.accent, width: 1.8),
            ),
            suffixIcon: password
                ? _eyeToggle()
                : (emailCheck && _validEmail(controller.text.trim())
                      ? const Icon(
                          Icons.check,
                          size: 19,
                          color: AppColors.navy2,
                        )
                      : null),
            suffixIconConstraints: const BoxConstraints(
              minWidth: 36,
              minHeight: 30,
            ),
          ),
        ),
      ],
    );
  }

  /// Gol (pill) navy glass button — pic wala SIGN IN / SIGN UP.
  Widget _pillPrimary(String text, VoidCallback? onPressed) {
    return GestureDetector(
      onTap: onPressed,
      child: GlassSurface(
        radius: 999,
        fill: const [Color(0xE61B3A6B), Color(0xE60A2A5E)],
        borderColor: const Color(0x47FFFFFF),
        blur: 16,
        shadowColor: const Color(0x400A2A5E),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 15),
          child: Center(
            child: Text(
              text.toUpperCase(),
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Gol glass button (welcome par SIGN IN) — translucent, safed border.
  Widget _pillOutline(String text, VoidCallback onPressed) {
    return GestureDetector(
      onTap: onPressed,
      child: GlassSurface(
        radius: 999,
        fill: const [Color(0x33FFFFFF), Color(0x1FFFFFFF)],
        borderColor: const Color(0xD9FFFFFF),
        blur: 16,
        shadowColor: const Color(0x1A0A2A5E),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 15),
          child: Center(
            child: Text(
              text.toUpperCase(),
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Gol safed glass button (welcome par SIGN UP).
  Widget _pillWhite(String text, VoidCallback onPressed) {
    return GestureDetector(
      onTap: onPressed,
      child: GlassSurface(
        radius: 999,
        fill: const [Color(0xE6FFFFFF), Color(0xCCFFFFFF)],
        borderColor: const Color(0xE6FFFFFF),
        blur: 16,
        shadowColor: const Color(0x260A2A5E),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 15),
          child: Center(
            child: Text(
              text.toUpperCase(),
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: AppColors.heading,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Google button: safed glass pill, neela "G" — pehchan saaf.
  Widget _googleButton(String lang) {
    return GestureDetector(
      onTap: widget.signingIn ? null : widget.onSignIn,
      child: GlassSurface(
        radius: 999,
        fill: const [Color(0xE6FFFFFF), Color(0xCCFFFFFF)],
        borderColor: const Color(0xE6FFFFFF),
        blur: 16,
        shadowColor: const Color(0x1F0A2A5E),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.g_mobiledata,
                size: 27,
                color: Color(0xFF4285F4),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  widget.signingIn
                      ? tr(lang, 'login_signing_in')
                      : tr(lang, 'login_google'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.heading,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Offline: glass pill (card ke andar halka glass, navy text).
  Widget _offlineButton(String lang) {
    return GestureDetector(
      onTap: widget.onOffline,
      child: GlassSurface(
        radius: 999,
        fill: const [Color(0x99FFFFFF), Color(0x73FFFFFF)],
        borderColor: const Color(0x8C123A7A),
        blur: 14,
        shadowColor: const Color(0x140A2A5E),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.cloud_off_outlined,
                size: 20,
                color: AppColors.navy2,
              ),
              const SizedBox(width: 9),
              Flexible(
                child: Text(
                  tr(lang, 'login_offline_mode'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.heading,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Welcome screen: poora gradient, logo, Welcome, LOGIN / SIGN UP.
  Widget _welcomeView(String lang) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 92,
            height: 92,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Image.asset(
              'assets/logo_mark.png',
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          tr(lang, 'login_title'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            letterSpacing: 2.5,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 42),
        Text(
          tr(lang, 'login_welcome'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          tr(lang, 'login_tagline'),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14.5,
            color: Colors.white.withValues(alpha: 0.85),
          ),
        ),
        const SizedBox(height: 30),
        _pillOutline(
          tr(lang, 'login_tab_login'),
          () => setState(() => _view = 1),
        ),
        const SizedBox(height: 12),
        _pillWhite(
          tr(lang, 'login_tab_signup'),
          () => setState(() => _view = 2),
        ),
        const SizedBox(height: 26),
        _googleButton(lang),
        const SizedBox(height: 10),
        Text(
          tr(lang, 'account_gmail_web_note'),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            color: Colors.white.withValues(alpha: 0.75),
          ),
        ),
        const SizedBox(height: 18),
        GestureDetector(
          onTap: widget.onOffline,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.cloud_off_outlined,
                size: 19,
                color: Colors.white,
              ),
              const SizedBox(width: 8),
              Text(
                tr(lang, 'login_offline_mode'),
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Sign In / Sign Up screen: upar gradient header, neeche safed card.
  Widget _authScreen(String lang, {required bool wide}) {
    final header = Container(
      width: double.infinity,
      decoration: const BoxDecoration(gradient: _headerGradient),
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconButton(
            style: IconButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.16),
              shape: const CircleBorder(),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.30)),
            ),
            icon: const Icon(Icons.arrow_back, color: Colors.white, size: 24),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: () => setState(() => _view = 0),
          ),
          const SizedBox(height: 12),
          Text(
            _signUp
                ? tr(lang, 'login_create')
                : '${tr(lang, 'login_welcome')}\n${tr(lang, 'login_tab_login')}!',
            style: const TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              height: 1.15,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            tr(lang, 'login_sub'),
            style: TextStyle(
              fontSize: 13.5,
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
    final card = Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 26, 24, 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _lineField(
            label: 'Gmail',
            controller: _emailCtrl,
            hint: 'example@gmail.com',
            emailCheck: true,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 20),
          _lineField(
            label: 'Password',
            controller: _passCtrl,
            hint: '••••••',
            password: true,
          ),
          if (_signUp) ...[
            const SizedBox(height: 20),
            _lineField(
              label: tr(lang, 'login_pass_again'),
              controller: _pass2Ctrl,
              hint: '••••••',
              password: true,
            ),
          ],
          if (!_signUp)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _resetBusy ? null : _forgotPassword,
                child: Text(
                  tr(lang, 'login_forgot'),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.navy2,
                  ),
                ),
              ),
            ),
          if (_error != null) ...[
            const SizedBox(height: 6),
            Text(
              _error!,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.accent,
              ),
            ),
          ],
          const SizedBox(height: 14),
          _pillPrimary(
            _busy
                ? tr(lang, 'login_wait')
                : _signUp
                ? tr(lang, 'login_create')
                : tr(lang, 'login_tab_login'),
            _busy ? null : _submitEmail,
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              const Expanded(child: Divider(color: AppColors.line)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  lang == 'en' ? 'or' : 'ya',
                  style: const TextStyle(fontSize: 13, color: AppColors.muted),
                ),
              ),
              const Expanded(child: Divider(color: AppColors.line)),
            ],
          ),
          const SizedBox(height: 16),
          _googleButton(lang),
          const SizedBox(height: 8),
          Text(
            tr(lang, 'account_gmail_web_note'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
          ),
          const SizedBox(height: 14),
          _offlineButton(lang),
          const SizedBox(height: 22),
          Align(
            alignment: Alignment.centerRight,
            child: GestureDetector(
              onTap: () => setState(() => _view = _signUp ? 1 : 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _signUp
                        ? tr(lang, 'login_have_account')
                        : tr(lang, 'login_new_account'),
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _signUp
                        ? tr(lang, 'login_tab_login')
                        : tr(lang, 'login_tab_signup'),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    if (!wide) {
      return Container(
        decoration: const BoxDecoration(gradient: _headerGradient),
        child: SafeArea(
          child: SingleChildScrollView(child: Column(children: [header, card])),
        ),
      );
    }
    return Container(
      decoration: const BoxDecoration(gradient: _welcomeGradient),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: Column(children: [header, card]),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<AppState>().lang;
    final wide = MediaQuery.of(context).size.width >= 900;
    if (_view == 0) {
      return Scaffold(
        body: Container(
          decoration: const BoxDecoration(gradient: _welcomeGradient),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 30,
                  vertical: 36,
                ),
                child: _welcomeView(lang),
              ),
            ),
          ),
        ),
      );
    }
    return Scaffold(body: _authScreen(lang, wide: wide));
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  // Laptop sidebar band/khula: cross (X) se band ho jata hai taake
  // table ko poori screen mile; upar wali patti se wapas khulta hai.
  bool _sidebarOpen = true;

  @override
  Widget build(BuildContext context) {
    // Shell rebuilds ONLY when the tab changes (blink rule).
    final tab = context.select<AppState, int>((s) => s.tab);
    final lang = context.select<AppState, String>((s) => s.lang);
    final width = MediaQuery.of(context).size.width;
    if (width >= 700) {
      // Laptop/tablet: navy sidebar (cross se icon-rail ban jata
      // hai taake table ko zyada jagah mile). 700–1100 par rail.
      final rail = width < 1100 || !_sidebarOpen;
      return Scaffold(
        body: Row(
          children: [
            if (rail)
              _IconRail(
                tab: tab,
                lang: lang,
                onExpand: width >= 1100
                    ? () => setState(() => _sidebarOpen = true)
                    : null,
              )
            else
              _DesktopSidebar(
                tab: tab,
                lang: lang,
                onClose: () => setState(() => _sidebarOpen = false),
              ),
            Expanded(
              child: Container(
                color: AppColors.pageBg,
                child: DesktopCenter(child: _tabScreen(tab)),
              ),
            ),
          ],
        ),
      );
    }
    return Scaffold(
      extendBody: true,
      appBar: _buildAppBar(lang),
      body: Container(color: AppColors.pageBg, child: _tabScreen(tab)),
      bottomNavigationBar: _buildBottomBar(tab, lang),
    );
  }

  PreferredSize _buildAppBar(String lang) {
    return PreferredSize(
      preferredSize: const Size.fromHeight(64),
      child: AppBar(
        automaticallyImplyLeading: false,
        elevation: 0,
        backgroundColor: Colors.transparent,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF0B2F66), Color(0xFF071F45)],
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Image.asset(
                      'assets/logo_mark.png',
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) =>
                          const SizedBox(width: 40, height: 40),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'PAK FEROZA',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: oswaldStyle(size: 19, color: Colors.white),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            tr(lang, 'app_subtitle'),
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: Colors.white.withValues(alpha: 0.78),
                              letterSpacing: 0.6,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white.withValues(alpha: 0.14),
                      shape: const CircleBorder(),
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.28),
                      ),
                    ),
                    icon: const Icon(
                      Icons.settings_outlined,
                      color: Colors.white,
                      size: 23,
                    ),
                    tooltip: 'Settings',
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const SettingsScreen(),
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 4),
                  // Admin avatar — account sheet kholta hai.
                  GestureDetector(
                    onTap: () => showAccountSheet(context),
                    child: Container(
                      width: 38,
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.30),
                        ),
                      ),
                      child: const Icon(
                        Icons.person,
                        size: 20,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  int _barIndex(int tab) {
    switch (tab) {
      case AppState.tabHome:
        return 0;
      case AppState.tabProducts:
        return 1;
      case AppState.tabBill:
        return 2;
      case AppState.tabKhata:
        return 3;
      default:
        return 4;
    }
  }

  /// More sheet ki ek row: saada icon + bold label + chevron.
  Widget _moreRow({
    required IconData icon,
    required String label,
    required bool peach,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Row(
            children: [
              Icon(icon, size: 24, color: AppColors.navy2),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.heading,
                  ),
                ),
              ),
              const Icon(Icons.chevron_right, size: 20, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }

  void _showMoreSheet(String lang) {
    final st = context.read<AppState>();
    const sections = <(IconData, String, int)>[
      (Icons.receipt_long_outlined, 'nav_sales', AppState.tabSales),
      (Icons.request_quote_outlined, 'nav_quotation', AppState.tabQuotation),
      (Icons.groups_outlined, 'nav_gilgit', AppState.tabGilgit),
      (Icons.wallet_outlined, 'nav_expenses', AppState.tabExpenses),
      (Icons.account_balance_wallet_outlined, 'nav_arif', AppState.tabArif),
      (Icons.price_change_outlined, 'nav_ratelist', AppState.tabRateList),
    ];
    showAppModal(
      context,
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr(lang, 'nav_more'),
            style: oswaldStyle(size: 20, color: AppColors.heading),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < sections.length; i++)
            _moreRow(
              icon: sections[i].$1,
              label: tr(lang, sections[i].$2),
              peach: i.isEven,
              onTap: () {
                Navigator.of(context).pop();
                st.setTab(sections[i].$3);
              },
            ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Divider(color: AppColors.line, height: 1),
          ),
          _moreRow(
            icon: Icons.bar_chart_outlined,
            label: tr(lang, 'settings_month_report'),
            peach: true,
            onTap: () {
              Navigator.of(context).pop();
              Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const ReportScreen()));
            },
          ),
          _moreRow(
            icon: Icons.settings_outlined,
            label: tr(lang, 'nav_settings'),
            peach: false,
            onTap: () {
              Navigator.of(context).pop();
              Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
            },
          ),
        ],
      ),
    );
  }

  /// Neeche wali menu bar: floating Liquid Glass pill — kinaron se
  /// alag, gol, real blur, selected item par soft glass highlight
  /// jo smooth slide hota hai. Icons/labels blur ke upar, bilkul
  /// saaf.
  Widget _buildBottomBar(int tab, String lang) {
    final bar = _barIndex(tab);
    final items = <(IconData, IconData, String)>[
      (Icons.home_outlined, Icons.home, tr(lang, 'nav_home')),
      (Icons.inventory_2_outlined, Icons.inventory_2, tr(lang, 'nav_products')),
      (Icons.receipt_outlined, Icons.receipt, tr(lang, 'nav_bill')),
      (Icons.book_outlined, Icons.book, tr(lang, 'nav_khata')),
      (Icons.more_horiz, Icons.more_horiz, tr(lang, 'nav_more')),
    ];
    void onTap(int i) {
      final st = context.read<AppState>();
      switch (i) {
        case 0:
          st.setTab(AppState.tabHome);
          break;
        case 1:
          st.setTab(AppState.tabProducts);
          break;
        case 2:
          st.setTab(AppState.tabBill);
          break;
        case 3:
          st.setTab(AppState.tabKhata);
          break;
        default:
          _showMoreSheet(lang);
      }
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: GlassSurface(
          radius: 999,
          fill: const [Color(0xBFFFFFFF), Color(0x8CFFFFFF)],
          borderColor: const Color(0xB3FFFFFF),
          blur: 20,
          shadowColor: const Color(0x290A2A5E),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Row(
              children: [
                for (var i = 0; i < items.length; i++)
                  Expanded(
                    child: GestureDetector(
                      onTap: () => onTap(i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOut,
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        decoration: i == bar
                            ? BoxDecoration(
                                gradient: const LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Color(0xE61B3A6B),
                                    Color(0xE60A2A5E),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: const Color(0x47FFFFFF),
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x330A2A5E),
                                    blurRadius: 10,
                                    offset: Offset(0, 4),
                                  ),
                                ],
                              )
                            : BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                              ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              i == bar ? items[i].$2 : items[i].$1,
                              size: 23,
                              color: i == bar ? Colors.white : AppColors.ink2,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              items[i].$3,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: i == bar
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                color: i == bar ? Colors.white : AppColors.ink2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tabScreen(int tab) {
    switch (tab) {
      case AppState.tabProducts:
        return const ProductsScreen();
      case AppState.tabBill:
        return const BillScreen();
      case AppState.tabSales:
        return const SalesScreen();
      case AppState.tabKhata:
        return const KhataScreen();
      case AppState.tabQuotation:
        return const QuotationScreen();
      case AppState.tabExpenses:
        return const ExpensesScreen();
      case AppState.tabGilgit:
        return const GilgitScreen();
      case AppState.tabArif:
        return const ArifScreen();
      case AppState.tabRateList:
        return const RateListScreen();
      default:
        return const HomeScreen();
    }
  }
}

/// Desktop sidebar — navy. Upar logo + cross (band karne ke liye),
/// beech mein sections, neeche divider ke baad Month Report aur
/// corner par Settings, sab se neeche Admin button (account).
class _DesktopSidebar extends StatelessWidget {
  final int tab;
  final String lang;
  final VoidCallback onClose;
  const _DesktopSidebar({
    required this.tab,
    required this.lang,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    const items = <(IconData, String, int)>[
      (Icons.home_outlined, 'nav_home', AppState.tabHome),
      (Icons.inventory_2_outlined, 'nav_products', AppState.tabProducts),
      (Icons.receipt_outlined, 'nav_bill', AppState.tabBill),
      (Icons.receipt_long_outlined, 'nav_sales', AppState.tabSales),
      (Icons.book_outlined, 'nav_khata', AppState.tabKhata),
      (Icons.request_quote_outlined, 'nav_quotation', AppState.tabQuotation),
      (Icons.groups_outlined, 'nav_gilgit', AppState.tabGilgit),
      (Icons.wallet_outlined, 'nav_expenses', AppState.tabExpenses),
      (Icons.account_balance_wallet_outlined, 'nav_arif', AppState.tabArif),
      (Icons.price_change_outlined, 'nav_ratelist', AppState.tabRateList),
    ];
    return Container(
      width: 216,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0B2F66), Color(0xFF071F45)],
        ),
      ),
      child: Stack(
        children: [
          // Neeche halki si wave — reference jaisi narm chamak.
          Positioned(
            left: -70,
            bottom: -90,
            child: Container(
              width: 230,
              height: 230,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.045),
              ),
            ),
          ),
          Positioned(
            right: -90,
            bottom: 40,
            child: Container(
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.refBlue.withValues(alpha: 0.10),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Image.asset(
                        'assets/logo_mark.png',
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) =>
                            const SizedBox(width: 38, height: 38),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Pak Feroza',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            width: 30,
                            height: 3.5,
                            decoration: BoxDecoration(
                              color: AppColors.accent,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.14),
                        shape: const CircleBorder(),
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.28),
                        ),
                      ),
                      icon: const Icon(
                        Icons.close,
                        color: Colors.white,
                        size: 20,
                      ),
                      tooltip: 'Menu band karo',
                      onPressed: onClose,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (icon, key, index) in items)
                        _SidebarItem(
                          icon: icon,
                          label: tr(lang, key),
                          selected: tab == index,
                          onTap: () => context.read<AppState>().setTab(index),
                        ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Divider(
                  height: 1,
                  color: Colors.white.withValues(alpha: 0.18),
                ),
              ),
              const SizedBox(height: 8),
              _SidebarItem(
                icon: Icons.bar_chart_outlined,
                label: tr(lang, 'settings_month_report'),
                selected: false,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ReportScreen()),
                  );
                },
              ),
              _SidebarItem(
                icon: Icons.settings_outlined,
                label: tr(lang, 'nav_settings'),
                selected: false,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SettingsScreen()),
                  );
                },
              ),
              // Admin button sab se neeche — tap par account khulta
              // hai (logout / wapas login).
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => showAccountSheet(context),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.07),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.14),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColors.navy2,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.25),
                              ),
                            ),
                            child: const Text(
                              'PF',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Pak Feroza',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                                Text(
                                  'Admin',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: Colors.white.withValues(alpha: 0.6),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right,
                            size: 18,
                            color: Colors.white.withValues(alpha: 0.6),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _SidebarItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Selected: halka glass pill (safed translucent + border).
    // Inactive: safed icon, halka safed label.
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 3, 12, 3),
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: selected
              ? BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                )
              : BoxDecoration(borderRadius: BorderRadius.circular(12)),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            splashColor: Colors.white.withValues(alpha: 0.10),
            highlightColor: Colors.white.withValues(alpha: 0.05),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Row(
                children: [
                  Icon(
                    icon,
                    size: 21,
                    color: Colors.white.withValues(alpha: selected ? 1 : 0.9),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: Colors.white.withValues(
                          alpha: selected ? 1 : 0.85,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Icon-rail sidebar: tablet (700–1100) ya laptop par menu band
/// karne par. Sirf icons, selected par glass pill, neeche admin.
class _IconRail extends StatelessWidget {
  final int tab;
  final String lang;
  final VoidCallback? onExpand;
  const _IconRail({required this.tab, required this.lang, this.onExpand});

  @override
  Widget build(BuildContext context) {
    const items = <(IconData, String, int)>[
      (Icons.home_outlined, 'nav_home', AppState.tabHome),
      (Icons.inventory_2_outlined, 'nav_products', AppState.tabProducts),
      (Icons.receipt_outlined, 'nav_bill', AppState.tabBill),
      (Icons.receipt_long_outlined, 'nav_sales', AppState.tabSales),
      (Icons.book_outlined, 'nav_khata', AppState.tabKhata),
      (Icons.request_quote_outlined, 'nav_quotation', AppState.tabQuotation),
      (Icons.groups_outlined, 'nav_gilgit', AppState.tabGilgit),
      (Icons.wallet_outlined, 'nav_expenses', AppState.tabExpenses),
      (Icons.account_balance_wallet_outlined, 'nav_arif', AppState.tabArif),
      (Icons.price_change_outlined, 'nav_ratelist', AppState.tabRateList),
    ];
    Widget railBtn(
      IconData icon,
      String tip,
      bool selected,
      VoidCallback onTap,
    ) {
      return Tooltip(
        message: tip,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          child: Material(
            color: Colors.transparent,
            child: Ink(
              decoration: selected
                  ? BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.16),
                      ),
                    )
                  : BoxDecoration(borderRadius: BorderRadius.circular(12)),
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  height: 44,
                  child: Icon(icon, size: 22, color: Colors.white),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      width: 68,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0B2F66), Color(0xFF071F45)],
        ),
      ),
      child: Column(
        children: [
          const SizedBox(height: 16),
          Container(
            width: 40,
            height: 40,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Image.asset(
              'assets/logo_mark.png',
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) =>
                  const SizedBox(width: 34, height: 34),
            ),
          ),
          if (onExpand != null) ...[
            const SizedBox(height: 8),
            IconButton(
              style: IconButton.styleFrom(
                backgroundColor: Colors.white.withValues(alpha: 0.14),
                shape: const CircleBorder(),
                side: BorderSide(color: Colors.white.withValues(alpha: 0.28)),
              ),
              icon: const Icon(
                Icons.chevron_right,
                color: Colors.white,
                size: 22,
              ),
              tooltip: 'Menu kholo',
              onPressed: onExpand,
            ),
          ],
          const SizedBox(height: 10),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  for (final (icon, key, index) in items)
                    railBtn(
                      icon,
                      tr(lang, key),
                      tab == index,
                      () => context.read<AppState>().setTab(index),
                    ),
                ],
              ),
            ),
          ),
          railBtn(
            Icons.bar_chart_outlined,
            tr(lang, 'settings_month_report'),
            false,
            () {
              Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const ReportScreen()));
            },
          ),
          railBtn(Icons.settings_outlined, tr(lang, 'nav_settings'), false, () {
            Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
          }),
          const SizedBox(height: 8),
          Tooltip(
            message: 'Pak Feroza Admin',
            child: GestureDetector(
              onTap: () => showAccountSheet(context),
              child: Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.navy2,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.25),
                  ),
                ),
                child: const Text(
                  'PF',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],
      ),
    );
  }
}
