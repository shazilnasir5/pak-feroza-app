// Firebase cloud sync: Gmail (Google) sign-in + Firestore.
// One document per user: users/{uid} with fields:
//   data      — the whole AppDb JSON (same schema as the local backup)
//   updatedAt — int, ms since epoch, of the last local save.
// The local device copy stays the source of truth offline; the cloud
// copy lets the same Gmail account use the same data on other devices.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb, ValueNotifier;
import 'package:google_sign_in/google_sign_in.dart';
import 'desktop_auth.dart';
import 'firebase_options.dart';

class CloudSync {
  static bool _initialized = false;
  static final GoogleSignIn _googleSignIn = GoogleSignIn();

  /// "Wapas login par jao" ka signal: offline mode se bhi login
  /// screen par wapas jane ke liye AuthGate isay sunta hai.
  static final ValueNotifier<int> loginResetTick = ValueNotifier(0);

  static void backToLogin() {
    loginResetTick.value++;
  }

  /// False when Firebase could not be initialised at startup — the app
  /// then works fully offline and skips the login screen.
  static bool get available => _initialized;

  static Future<void> initFirebase() async {
    if (_initialized) return;
    // Web (desktop) par Firebase web config chahiye — pehle koi
    // firebase_options.dart nahi tha, is liye desktop par init hamesha
    // fail hota tha aur app offline rehti thi. Ab web options se init
    // hota hai; email/password login + Firestore sync desktop par bhi
    // chalega (Google Sign-In ke liye console mein web app register
    // karna abhi baqi hai).
    if (kIsWeb) {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.web);
    } else {
      await Firebase.initializeApp();
    }
    _initialized = true;
  }

  /// Null when Firebase never initialised (desktop/web offline) — the
  /// getter must never throw, or Home/Settings fail to build there.
  static User? get currentUser {
    if (!_initialized) return null;
    try {
      return FirebaseAuth.instance.currentUser;
    } catch (_) {
      return null;
    }
  }

  static Stream<User?> get authStateChanges {
    if (!_initialized) return const Stream<User?>.empty();
    try {
      return FirebaseAuth.instance.authStateChanges();
    } catch (_) {
      return const Stream<User?>.empty();
    }
  }

  /// Returns the signed-in Firebase user, or null if the user cancelled
  /// the Google account picker or sign-in failed. Never throws.
  ///
  /// Desktop (Electron, web build from file://): Google's popup OAuth
  /// cannot redirect back to a file:// origin, so the Gmail button
  /// goes through the Electron shell's loopback flow instead — the
  /// system browser opens, Google redirects to 127.0.0.1:47292, and
  /// the shell hands the ID token back for signInWithCredential.
  /// No local auth server (plain browser) -> fall through to the
  /// google_sign_in plugin popup. Cancelled/failed in the browser ->
  /// null (the popup cannot help on file://, so do not try it).
  /// Android/iOS use the google_sign_in plugin as before (SHA-1).
  static Future<User?> signInWithGoogle() async {
    if (kIsWeb) {
      final loop = await DesktopAuth.signInViaLoopback();
      if (loop.outcome == DesktopAuthOutcome.ok && loop.idToken != null) {
        try {
          final result = await FirebaseAuth.instance.signInWithCredential(
              GoogleAuthProvider.credential(idToken: loop.idToken));
          return result.user;
        } catch (_) {
          return null;
        }
      }
      if (loop.outcome != DesktopAuthOutcome.unavailable) {
        return null;
      }
    }
    try {
      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return null;
      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      final result =
          await FirebaseAuth.instance.signInWithCredential(credential);
      return result.user;
    } catch (_) {
      return null;
    }
  }

  /// Delete security ke liye dobara tasdeeq: signed-in user apne
  /// account se re-authenticate kare tab hi heavy delete hota hai.
  /// Email/password account: [emailPassword] se credential banta
  /// hai. Google account: wahi Google flow jo sign-in mein hai
  /// (desktop loopback / mobile plugin) se taza credential aata
  /// hai. Tasdeeq sirf tab kamyab jab wahi account ho (uid match).
  /// Returns (ok, errorCode) — kabhi throw nahi karta.
  static Future<({bool ok, String? error})> reauthenticate(
      {String? emailPassword}) async {
    final user = currentUser;
    if (user == null) return (ok: false, error: 'no-user');
    try {
      final providers = user.providerData.map((p) => p.providerId).toSet();
      AuthCredential? credential;
      if (providers.contains('password')) {
        final email = user.email;
        if (email == null || emailPassword == null || emailPassword.isEmpty) {
          return (ok: false, error: 'password-required');
        }
        credential =
            EmailAuthProvider.credential(email: email, password: emailPassword);
      } else if (providers.contains('google.com')) {
        if (kIsWeb) {
          final loop = await DesktopAuth.signInViaLoopback();
          if (loop.outcome == DesktopAuthOutcome.ok && loop.idToken != null) {
            credential = GoogleAuthProvider.credential(idToken: loop.idToken);
          } else if (loop.outcome != DesktopAuthOutcome.unavailable) {
            return (ok: false, error: 'cancelled');
          }
        }
        if (credential == null) {
          final googleUser = await _googleSignIn.signIn();
          if (googleUser == null) return (ok: false, error: 'cancelled');
          final googleAuth = await googleUser.authentication;
          credential = GoogleAuthProvider.credential(
            accessToken: googleAuth.accessToken,
            idToken: googleAuth.idToken,
          );
        }
      } else {
        return (ok: false, error: 'unsupported-provider');
      }
      final result = await user.reauthenticateWithCredential(credential);
      if (result.user?.uid != user.uid) return (ok: false, error: 'wrong-account');
      return (ok: true, error: null);
    } on FirebaseAuthException catch (e) {
      return (ok: false, error: e.code);
    } catch (_) {
      return (ok: false, error: 'unknown');
    }
  }

  /// Signed-in user email/password wala hai ya Google wala —
  /// delete gate isi se decide karta hai ke password field dikhana
  /// hai ya Google confirm button.
  static bool get isPasswordAccount {
    final user = currentUser;
    if (user == null) return false;
    return user.providerData.any((p) => p.providerId == 'password');
  }

  static Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
  }

  /// Email/password account. (user, errorCode) — error null = kamyabi.
  /// Codes: invalid-email, invalid-credential, user-not-found,
  /// wrong-password, email-already-in-use, weak-password,
  /// operation-not-allowed, network-request-failed, unknown.
  /// Kabhi throw nahi karta.
  static Future<({User? user, String? error})> signUpWithEmail(
      String email, String password) async {
    try {
      final result = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(email: email.trim(), password: password);
      return (user: result.user, error: null);
    } on FirebaseAuthException catch (e) {
      return (user: null, error: e.code);
    } catch (_) {
      return (user: null, error: 'unknown');
    }
  }

  static Future<({User? user, String? error})> signInWithEmail(
      String email, String password) async {
    try {
      final result = await FirebaseAuth.instance
          .signInWithEmailAndPassword(email: email.trim(), password: password);
      return (user: result.user, error: null);
    } on FirebaseAuthException catch (e) {
      return (user: null, error: e.code);
    } catch (_) {
      return (user: null, error: 'unknown');
    }
  }

  /// Password reset email bhejta hai. null = bhej diya, warna error code.
  static Future<String?> sendPasswordReset(String email) async {
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email.trim());
      return null;
    } on FirebaseAuthException catch (e) {
      return e.code;
    } catch (_) {
      return 'unknown';
    }
  }

  /// Firebase error code -> user message, in the current language.
  static String emailAuthError(String lang, String code) {
    final en = lang == 'en';
    switch (code) {
      case 'invalid-email':
        return en ? 'That email does not look right — type it again' : 'Email theek nahi hai — dobara likho';
      case 'invalid-credential':
        return en ? 'Email or password is wrong — try again' : 'Email ya password ghalat hai — dobara try karo';
      case 'user-not-found':
        return en ? 'No account found for this email — create one first' : 'Is email ka account nahi mila — pehle account banao';
      case 'wrong-password':
        return en ? 'Wrong password — try again' : 'Password ghalat hai — dobara try karo';
      case 'email-already-in-use':
        return en ? 'An account with this email already exists — login' : 'Is email ka account pehle se hai — login karo';
      case 'weak-password':
        return en ? 'Password must be at least 6 characters' : 'Password kam se kam 6 harf ka hona chahiye';
      case 'operation-not-allowed':
        return en ? 'Email login is not switched on — sign in with Gmail' : 'Email login abhi on nahi hai — Gmail se sign in karo';
      case 'network-request-failed':
        return en ? 'No internet — check your connection' : 'Internet nahi hai — connection check karo';
      default:
        return en ? 'Sign-in failed — try again' : 'Sign in nahi ho saka — dobara try karo';
    }
  }

  static DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      FirebaseFirestore.instance.collection('users').doc(uid);

  static Future<void> pushToCloud(
      Map<String, dynamic> data, int updatedAt) async {
    final user = currentUser;
    if (user == null) return;
    await _userDoc(user.uid)
        .set({'data': data, 'updatedAt': updatedAt}, SetOptions(merge: true));
  }

  /// Clear All Data ke liye: poora cloud document delete karo, warna
  /// sync khaali hui local copy par purana data wapas le aata hai.
  /// Signed-in user na ho to no-op. Never throws.
  static Future<void> deleteCloudDoc() async {
    try {
      final user = currentUser;
      if (user == null) return;
      await _userDoc(user.uid).delete();
    } catch (_) {}
  }

  /// Returns the cloud copy, or null when there is no signed-in user.
  /// [reached] is false when the cloud could not be contacted at all
  /// (e.g. no internet) — that must NOT be treated as "cloud is empty".
  /// Never throws.
  static Future<({Map<String, dynamic>? data, int updatedAt, bool reached})?>
      pullFromCloud() async {
    try {
      final user = currentUser;
      if (user == null) return null;
      final snap = await _userDoc(user.uid).get();
      if (!snap.exists) return (data: null, updatedAt: 0, reached: true);
      final d = snap.data();
      if (d == null) return (data: null, updatedAt: 0, reached: true);
      final data = d['data'];
      final updatedAt = d['updatedAt'];
      if (data is! Map<String, dynamic>) {
        return (data: null, updatedAt: 0, reached: true);
      }
      return (
        data: data,
        updatedAt: updatedAt is int ? updatedAt : 0,
        reached: true
      );
    } catch (_) {
      return (data: null, updatedAt: 0, reached: false);
    }
  }
}
