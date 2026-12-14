# ARVION — Main PC Build Report

Stage 4, Phases 10–12 release build and distribution verification for **Windows
Desktop (x64)** and **Android (Universal APK)**.

---

## 1. Build Environment & Tool Versions

* **Flutter:** `3.50.0` (stable)
* **Dart:** `3.14.0` (stable)
* **Windows Toolchain:** Visual Studio Community 2022 (`17.14.45`), MSVC C++ x64, CMake, Windows 10 SDK `10.0.26100.0`
* **Android Toolchain:** Android SDK API `34`/`35`/`36`, Build-Tools `36.1.0`, AGP `9.3.1`, Kotlin `2.4.20`, Eclipse Temurin JDK `17.0.21+9`

---

## 2. Platform Branding & Build Configuration Updates

1. **Application Title & Metadata:**
   * `android/app/src/main/AndroidManifest.xml` → `android:label="ARVION"`.
   * `windows/runner/main.cpp` → window title `L"ARVION"`.
   * `windows/runner/Runner.rc` → `ProductName = "ARVION"`, `FileDescription = "ARVION Business Management"`, `CompanyName = "ARVION"`.
2. **Approved Launcher Icons Generated from `assets/icons/arvion_icon.png`:**
   * Windows: `windows/runner/resources/app_icon.ico` (multi-size 16, 32, 48, 64, 128, 256 px PNG-in-ICO, 64 KB).
   * Android: `android/app/src/main/res/mipmap-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/ic_launcher.png` (48, 72, 96, 144, 192 px).
3. **Build Script Parameter Fix:**
   * Renamed `-Debug` switch to `-DebugBuild` in `scripts/Build-Windows.ps1` and `scripts/Build-Android.ps1` so `[CmdletBinding()]` no longer collides with PowerShell's built-in `-Debug` common parameter.
   * Fixed `scripts/Build-Windows.ps1` output locator to match the active `Release` (or `Debug`) directory rather than always printing `Debug` first.
4. **Android Plugin SDK Alignment (`android/build.gradle.kts`):**
   * `file_picker` `8.3.7` targets `compileSdk 34`, whereas Flutter `3.50.0`'s `flutter_plugin_android_lifecycle` requires `compileSdk 36`.
   * Added a safe `subprojects` `afterEvaluate` alignment in `android/build.gradle.kts` that bumps Android library plugins with `compileSdk < 36` to `36`, resolving `:file_picker:checkReleaseAarMetadata` without upgrading or altering `pubspec.yaml` / `pubspec.lock`.

---

## 3. Windows Release Build

* **Command:** `.\scripts\Build-Windows.ps1` (`flutter build windows --release`)
* **Build Output Directory:** `build/windows/x64/runner/Release/`
* **Standalone Portable Release Folder:** `../ARVION_Releases/ARVION-Windows-x64/` (outside source tree so deleting `build/` never removes the deliverable)
* **Total Portable Folder Size:** `40.63 MB`

### Required Files Verified Present

| File / Folder | Size | Purpose |
|---|---|---|
| `arvion.exe` | 121.9 KB | Main Windows x64 runner executable (embedded ARVION icon) |
| `flutter_windows.dll` | 21.3 MB | Flutter Windows engine |
| `pdfium.dll` | 4.75 MB | Native PDF rendering library (`printing`) |
| `sqlite3.dll` | 1.73 MB | Native SQLite3 engine (`sqlite3_flutter_libs`) |
| `printing_plugin.dll` | 139.3 KB | Flutter printing plugin |
| `sqlite3_flutter_libs_plugin.dll` | 9.7 KB | SQLite plugin bootstrap |
| `dartjni.dll` | 62.0 KB | Native JNI/FFI support |
| `native_assets.json` | 184 B | Native assets manifest |
| `data/` | ~12.5 MB | `app.so`, `icudtl.dat`, `flutter_assets/` (all 4 ARVION brand PNGs + all 5 Noto/Bengali TTF fonts) |

### Windows Runtime & Signing Notes

* **Distribution rule:** Always distribute the **entire** `ARVION-Windows-x64` folder (`arvion.exe` + all DLLs + `data/`). Running `arvion.exe` alone without its sibling DLLs and `data/` will fail.
* **Runtime requirement:** Standard Windows 10/11 64-bit with Microsoft Visual C++ 2015–2022 Redistributable (x64) installed (already present on most modern Windows 10/11 machines).
* **Code signing:** Not configured (unsigned executable; Windows SmartScreen may show an unknown publisher warning until signed with a real Authenticode certificate).
* **Data storage:** Stored per-user in `%APPDATA%\ARVION\ARVION\ARVION\arvion.sqlite` (resolved at runtime via `path_provider`).

---

## 4. Android Release Build

* **Command:** `.\scripts\Build-Android.ps1` (`flutter build apk --release`)
* **Build Output Location:** `build/app/outputs/flutter-apk/app-release.apk`
* **Standalone Release Copy:** `../ARVION_Releases/ARVION-Android-Release.apk`
* **Package ID (`applicationId`):** `com.arvion.arvion`
* **Version:** `1.0.0+1`
* **Universal APK Size:** `68.0 MB` (contains `armeabi-v7a`, `arm64-v8a`, `x86_64` ABIs; split-per-ABI builds can be produced with `.\scripts\Build-Android.ps1 -Split` if smaller per-architecture APKs are desired).

### Android Signing Configuration (Phase 12)

* Inspecting `android/app/build.gradle.kts` confirms the release build currently uses Flutter's default `debug` signing config (`signingConfigs.getByName("debug")`) so local release APKs install and launch cleanly for testing.
* **No fake production keystore or credentials were generated.**
* For production Play Store / public release signing:
  1. Generate a private release keystore outside the repository using `keytool`.
  2. Store passwords in `android/key.properties` (already excluded by `.gitignore`).
  3. Reference `key.properties` from `android/app/build.gradle.kts` `signingConfigs.create("release")`.
  4. Never commit `*.jks`, `*.keystore`, or `android/key.properties`.

---

## 5. Two-PC Portable Workflow (Coding PC ↔ Main Build PC)

To keep the repository portable when copying back and forth between a coding PC
and this main build PC without breaking builds:

### Always Copy (Source & Portable Config)

* `lib/`, `test/`, `integration_test/`, `assets/`, `docs/`, `scripts/`, `tools/`
* `pubspec.yaml`, `pubspec.lock`, `analysis_options.yaml`, `.gitignore`, `README.md`, `DESTINATION_PC_SETUP.md`
* `windows/` (excluding `windows/flutter/ephemeral/`)
* `android/` (excluding `android/.gradle/` and `android/local.properties`)

### Never Copy Between Machines (Delete Before Archiving/Copying)

* `.dart_tool/`
* `build/`
* `android/.gradle/`
* `android/local.properties` (contains machine-specific SDK path; regenerated automatically by Flutter)
* `windows/flutter/ephemeral/`
* `.idea/`, `*.iml`, `.flutter-plugins*`

### Recommended Round-Trip Flow

1. **Before sending to the coding PC:** Delete the generated folders listed above (keep `pubspec.lock`, `windows/`, `android/` source files), run `.\scripts\Verify-Source.ps1` to confirm exit code `0`, and copy the folder.
2. **On the coding PC:** Edit Dart code, assets, or docs (never add hardcoded drive paths).
3. **After copying back to the main build PC:**
   ```powershell
   flutter pub get
   flutter analyze --no-fatal-infos
   flutter test
   .\scripts\Build-Windows.ps1
   .\scripts\Build-Android.ps1
   ```
   If Gradle or CMake reports stale cache errors after a copy, run `flutter clean` then `flutter pub get` before rebuilding.
