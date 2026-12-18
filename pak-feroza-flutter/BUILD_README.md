# N.A Traders — Flutter build notes

Project: full Flutter/Dart port of `~/workspace/your_files/n-a-traders-standalone-app/n-a-traders-standalone-app.html`.
All 7 tabs, all features, same Roman Urdu strings, same red theme. `flutter analyze` is clean (0 errors).

## Status (8 Dec 2026, ~00:56 PKT) — BUILT AND DELIVERED

- **Release APK:** `~/workspace/your_files/NATraders-Flutter.apk`, 71,410,161 bytes
  (~68 MB, all ABIs), package `com.natraders.na_traders` v1.0.0, apksigner
  verified (v2, debug-signed — release build signs with debug keys per
  `android/app/build.gradle.kts`).
- Debug APK also built earlier the same night (173 MB, `app-debug.apk`).
- Flutter 3.35.7, Dart 3.9.2, JDK 21 (`~/workspace/jdk21`), Android SDK
  `~/workspace/android-sdk` (platforms 34/35/36, NDK 27.0.12077973,
  CMake 3.22.1, build-tools 34.0.0/35.0.0).

## Working build recipe (verified end to end)

```bash
rm -f ~/.gradle/daemon/8.11.1/registry.bin*   # stale daemon registry
export JAVA_TOOL_OPTIONS="-Djava.net.preferIPv6Addresses=true"  # JVM loopback fix, see below
export PATH="$HOME/workspace/flutter-sdk/flutter/bin:$PATH"
export JAVA_HOME="$HOME/workspace/jdk21"
export ANDROID_HOME="$HOME/workspace/android-sdk"
export ANDROID_SDK_ROOT="$HOME/workspace/android-sdk"
export GRADLE_USER_HOME="$HOME/.gradle"   # Java resolves user.home to /root otherwise
cd ~/workspace/natraders-flutter
flutter build apk --release
cp build/app/outputs/flutter-apk/app-release.apk ~/workspace/your_files/NATraders-Flutter.apk
```

`GRADLE_USER_HOME` matters: without it Gradle uses /root/.gradle and misses the
local-repo init script (`~/.gradle/init.d/local-repo.gradle`, buildscript-only
version — keep it in place during Flutter builds).

## Fixes applied during the build (keep them)

- **JVM loopback:** the egress proxy intercepts JVM TCP to 127.0.0.1 and closes
  it; Java to ::1 works. Always build with
  `JAVA_TOOL_OPTIONS="-Djava.net.preferIPv6Addresses=true"`. Setting the flag
  via `org.gradle.jvmargs` does NOT reach the daemon; the env var does.
  (The user's `other_tcp` Allow setting did NOT unblock JVM IPv4 loopback.)
- **Local Maven repo** `~/workspace/maven-repo/`, populated by
  `~/workspace/crawl_maven.py` (roots in `~/workspace/maven-roots-extra.txt`).
  Declared FIRST in `android/settings.gradle.kts` (pluginManagement + PREFER_SETTINGS)
  and in `flutter-sdk/.../flutter_tools/gradle/settings.gradle.kts`
  (FAIL_ON_PROJECT_REPOS — re-apply that edit if the SDK is re-downloaded).
  Java/Gradle HTTPS fails with PKIX errors; curl works, so the crawler is
  curl-based. The crawler fetches every referenced version (no "highest only"
  short-circuit) and handles the Flutter Maven repo
  (`storage.googleapis.com/download.flutter.io`) and classifier artifacts
  poorly — aapt2's linux jar was curled by hand (its POM says packaging=pom).
- **Versions that work together:** AGP **8.9.1**, Gradle **8.11.1**, KGP **1.9.25**.
  Do NOT upgrade KGP to 2.1.0/2.2.0: their G76 isolated-projects accessor calls
  `StartParameterInternal.getIsolatedProjects()` returning `BuildOption$Value`,
  which was renamed to `Option$Value` in Gradle 8.11 — NoSuchMethodError on
  Gradle 8.11.1/8.13/8.14.3 alike. Gradle 8.13/8.14.3 zips are cached in
  `~/.gradle/wrapper/dists/` if ever needed; the wrapper currently points at
  8.11.1-all via a file:// URL.
- **image/archive:** image 4.11.0 is broken upstream (calls
  `ZLibDecoder.decodeLazy`, absent from archive 4.0.7/4.0.9). `pubspec.lock`
  pins image **4.8.0** + archive **4.0.7**; no dependency_overrides.
- **Kotlin metadata:** plugin deps (camera 1.6.1, coroutines 1.11.0, stdlib
  2.2.20) carry Kotlin 2.1/2.2 metadata, rejected by the 1.9.25 compiler.
  `android/build.gradle.kts` adds `-Xskip-metadata-version-check` to every
  `KotlinCompile` task (subprojects block).
- **mobile_scanner 7.5.0 patch (pub cache):** its code relies on Kotlin 2.x
  smart casts; under 1.9.25 two lines fail. Patched in place (original kept as
  `MobileScanner.kt.bak-orig`):
  `~/.pub-cache/hosted/pub.dev/mobile_scanner-7.5.0/.../MobileScanner.kt`
  line 167 `invertedBitmap!!`, line 243 `baseBitmap!!`. Re-apply after any
  `pub cache clean` / fresh `pub get`.
- **Heap:** `-Xmx3072m` in both `~/.gradle/gradle.properties` and
  `android/gradle.properties` (JetifyTransform on the ~100 MB engine jar OOMs
  at 1536m). VM has ~6 GB total; do not raise much further.
- **Duplicate classes:** `android/build.gradle.kts` forces
  activity-ktx 1.9.0, collection-ktx 1.4.2, lifecycle-runtime-ktx 2.7.0,
  tracing-ktx 1.3.0, and excludes `androidx.datastore:datastore-core-jvm`.
  (Do NOT exclude `androidx.annotation:annotation-jvm` — compile classpaths
  resolve annotation classes through it; excluding it breaks javac.)
- **Resource merge:** `android/app/build.gradle.kts` packaging pickFirsts:
  `META-INF/androidx/annotation/annotation/LICENSE.txt`,
  `META-INF/kotlin-project-structure-metadata.json`, `commonMain/**`,
  `nativeMain/**` (KMP placeholder metadata shipped by several jars).
- **CMake 3.22.1** installed at `~/workspace/android-sdk/cmake/3.22.1/`
  (Flutter's Gradle plugin forces an empty CMake project to make AGP
  download the NDK; AGP 8.9.1 demands CMake 3.22.1).
- **lint-gradle 31.9.1** fetched for `:file_picker:extractDebugAnnotations`
  (resolved via a detached config, not declared in any POM).
- **Release engine artifacts** (`io.flutter:*_release`, same engine hash
  `1.0.0-035316565ad77281a75305515e4682e6c4c6f7ca`) fetched separately from the
  debug ones; both sets now in the local repo.
- **Platform 34** is the ext7 variant (`platform-34-ext7_r03.zip`) with a
  hand-written `source.properties` (plain platform-34 404s on dl.google.com).

## Known deviations from the HTML app (told to Shazil on delivery)

- App label under the icon shows **na_traders** (not "N.A Traders").
- Barcode display uses **CODE128** (barcode_widget); the HTML draws Code39 labels.
  The PDF barcode label keeps Code39 to match the HTML exactly.
- Backup import maps the fullstack backup's `stockQty` to cartons/pieces
  (the HTML standalone drops it — importing the backup into the HTML app gives 0 stock;
  the Flutter app imports it correctly).
- Scanner beep is a native 2050 Hz / 0.22 s sine via AudioTrack
  (MainActivity MethodChannel `na_traders/beep`) instead of Web Audio.
- After saving a bill/invoice/quotation, a sheet offers "PDF print / share karo"
  instead of auto-opening the print dialog (same bill PDF, reachable any time
  from the Sales tab's Print button).
- Splash screen: the tall PNG is bundled as an asset but a native launch
  drawable was not wired in (the Flutter launch theme shows the default
  background briefly). The in-app header uses the chef logo.
- Print/PDF uses the system share/print sheet (printing package) instead of
  window.print, which does not exist in a native app.
