// Firebase options for the WEB build (desktop: Electron-wrapped
// Flutter web). The Android build uses google-services.json instead.
//
// Project: 'NA Traders' (na-traders-eb2af). apiKey / authDomain /
// projectId / storageBucket / messagingSenderId are the project's real
// values (same as in google-services.json).
//
// appId is a PLACEHOLDER — replace it with the real web appId after
// registering a web app in Firebase console (Project settings → Your
// apps → Add app → Web). Web init + email/password auth work with the
// placeholder; Google Sign-In on desktop ALSO needs the web app
// registered (and the app served over http://localhost, not file:// —
// the Electron shell loads from file://, whose origin Google/Firebase
// will not accept for the sign-in popup).
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static FirebaseOptions get web => const FirebaseOptions(
        apiKey: 'AIzaSyACNpkwIkgED34nLteyqYEVZhYbrW_IJp8',
        appId: '1:635370275782:web:2e1301e9c243faabc8e8c7',
        messagingSenderId: '635370275782',
        projectId: 'na-traders-eb2af',
        authDomain: 'na-traders-eb2af.firebaseapp.com',
        storageBucket: 'na-traders-eb2af.firebasestorage.app',
      );
}
