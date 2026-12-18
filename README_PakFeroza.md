# Pak Feroza — Source Code

Ye Pak Feroza app ka mukammal source code hai (2026-12-18 wala version,
F1–F4 screenshot-feedback changes ke saath). Is zip mein do hisay hain:

- `pak-feroza-flutter/` — Flutter app (Android APK + web build yahin se banta hai)
- `pak-feroza-desktop/` — Windows/Mac desktop wrapper (Electron), jo Flutter
  ke web build ko desktop app mein band karta hai

## Versions (yehi istemal karna)

- **Flutter 3.35.7** (Dart 3.9.2) — `flutter --version` se check kar lo
- Android: JDK 17 ya 21, Android SDK (Flutter ke saath wala setup theek hai)
- Desktop wrapper: Node.js 20+ aur npm
- **Kotlin Gradle Plugin (KGP) 1.9.25 ko upgrade NA karna** — naya version
  is project ke plugins ke saath masla karta hai. Gradle 8.11.1 / AGP 8.9.1
  pehle se set hain, inhein bhi waisa hi rehne do.

## Flutter app — setup aur build

```bash
cd pak-feroza-flutter
flutter pub get
flutter run                 # phone/emulator par debug run
flutter test                # saaray tests (179) — sab pass honay chahiyein
flutter build apk --debug   # debug APK (signing key ki zaroorat nahi)
flutter build apk --release # release APK (signing wala hissa neeche dekho)
```

`android/local.properties` zip mein nahi hai — Flutter pehli `pub get` /
`run` par khud bana leta hai (tumharay machine ke SDK paths ke saath).

## Desktop (Windows/Mac) — setup aur build

Desktop app Flutter ke **web build** ko Electron mein chalata hai:

```bash
# 1) Flutter web build banao
cd pak-feroza-flutter
flutter build web --release

# 2) Web build ko wrapper ke app/ folder mein copy karo
#    (pak-feroza-flutter/build/web ka saara content pak-feroza-desktop/app/ mein)
cp -r build/web/* ../pak-feroza-desktop/app/

# 3) Electron wrapper build karo
cd ../pak-feroza-desktop
npm install
npm start                   # desktop app chala kar check karne ke liye
npx electron-builder --win  # Windows portable .exe (dist/ mein)
npx electron-builder --mac  # Mac .dmg + zip (dist/ mein)
```

Note: desktop builds unsigned hain — Windows par "Run anyway" aur Mac par
"Open anyway" wala warning aayega, ye normal hai.

Phone-as-scanner (phone se scan karke laptop par bill) aur desktop Google
sign-in ke liye wrapper ke andar `phone_link_server.js` (port 47291) aur
`auth_server.js` (port 47292) chaltay hain — ye `main.js` khud start kar
deta hai, alag se kuch nahi karna.

## Firebase

- Project: **na-traders-eb2af** ("NA Traders"), Firestore region asia-south1
- `android/app/google-services.json` aur `lib/firebase_options.dart` zip
  mein shamil hain — app isi project se connect hota hai
- Har user ka data sirf usi ke account ke neeche save hota hai
  (`/users/{userId}`), Firestore rules pehle se lagi hui hain
- **Khayal rakhna:** testing ke liye apnay asal Google account se sign in
  mat karna — test data tumharay asal cloud data ko overwrite kar sakta
  hai. Testing ke liye offline mode ya koi doosra account istemal karo.

## Release signing (IMPORTANT)

Security ki wajah se **release keystore aur `android/key.properties` is
zip mein NAHI hain**:

- **Debug builds** (`flutter run`, `flutter build apk --debug`) baghair
  keystore ke chal jayen ge.
- **Release APK** ke liye Pak Feroza ka asal keystore chahiye hoga —
  Muse se alag se maang lena. Keystore milne par:
  1. Keystore file `android/pak-feroza-release.keystore` par rakho
  2. `android/key.properties` file banao jis mein `storeFile`,
     `storePassword`, `keyAlias`, `keyPassword` hon (values Muse de dega)
  3. Phir `flutter build apk --release` chalao
- Agar tum apna naya keystore bana kar release APK banao ge to wo APK
  maujooda installed app ke **upar install nahi hoga** (signature alag
  hoga) — pehle purani app uninstall karni paregi aur data bhi jayega.
  Company ko dene wali final build asal keystore se hi banni chahiye.

## Build errors aayen to

Muse ki build machine par kuch khaas setup tha jo aam machine par zaroori
nahi hota — pehle hamesha saada `flutter pub get` try karna. Agar phir bhi
plugin build errors aayen to ye note kaam aayega:

- Muse ki machine par pub-cache mein teen plugins patch kiye gaye thay:
  `mobile_scanner 7.5.0`, `cloud_firestore 5.6.12`,
  `google_sign_in_android 6.2.1` — aur ek local Maven repo istemal hua tha.
  Aam Windows/Mac machine par ye patches aam tor par **nahi** chahiyein
  hotay; agar kisi plugin ka Android build fail ho to pehle
  `flutter clean && flutter pub get` karo, phir bhi na ho to Muse se
  pooch lena — patch ki tafseel mil jayegi.
- `pubspec.lock` zip mein hai, taake bilkul wohi package versions aayen
  jin par app test hua hai. Lock file delete mat karna.

## Project ka khaaka

- `lib/` — saara app code: `main.dart` (entry), `store.dart` (state +
  saara business logic), `models.dart` (data models + invoice/quotation
  quantity conversion), `pdf_docs.dart` (invoice/quotation/ledger/rate-list
  documents), `xlsx.dart` (Excel export), `screens_*.dart` (har section
  ki screen), `theme.dart` (design system — navy/orange, liquid glass)
- `test/` — 179 tests, jin mein document conversion aur Excel ke tests
  bhi hain
- `assets/` — logo, template graphics (header/footer), fonts
- App ka data phone/laptop par local save hota hai aur Google account se
  Firebase par sync hota hai (Gmail storage istemal nahi hoti)
