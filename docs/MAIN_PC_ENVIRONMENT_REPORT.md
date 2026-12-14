# ARVION — Main PC Environment Report

Stage 4, Phase 1–2 inspection of the Windows build and execution workstation.
Machine-specific drive letters and personal directory names are written with
symbolic placeholders (`<FLUTTER_SDK>`, `<ANDROID_SDK>`, `<JAVA_HOME>`,
`<VS_2022>`) so this report preserves repository portability and passes
`scripts/Verify-Source.ps1`.

---

## 1. Host System Summary

| Property | Detected Value |
|---|---|
| Operating System | Microsoft Windows 11 Pro (64-bit) |
| Windows Version / Build | 10.0.26300 (26H2, Build 26300) |
| Architecture | 64-bit (`windows-x64`) |
| Total / Free RAM | 15.84 GB total / 7.79 GB free at inspection |
| Disk Space | System volume ~16.23 GB free; project/SDK volume ~57.26 GB free; secondary volumes 163.91 GB and 45.08 GB free |
| PowerShell | Windows PowerShell 5.1.26100.10068 |

---

## 2. Installed Tools and Versions

| Tool | Status | Version | Symbolic Location |
|---|---|---|---|
| Flutter SDK | Installed (compatible) | `3.50.0` (channel `stable`, rev `ab2912035e`) | `<FLUTTER_SDK>/bin` |
| Dart SDK | Installed (bundled with Flutter) | `3.14.0` (stable) | `<FLUTTER_SDK>/bin` |
| DevTools | Installed | `2.61.0` | Bundled with Flutter |
| Java / JDK | Installed (`JAVA_HOME` set) | Eclipse Temurin OpenJDK `17.0.21+9` (64-bit) | `<JAVA_HOME>` |
| Android SDK | Installed (`ANDROID_HOME` & `ANDROID_SDK_ROOT` set) | Platforms `android-34`, `android-35`, `android-36`; Build-Tools `34.0.0`–`36.1.0`; `cmdline-tools/latest`; CMake `3.22.1`; NDK `27.0.12077973`, `28.2.13676358` | `<ANDROID_SDK>` |
| Android Licenses | Accepted | All Android SDK licenses accepted (`flutter doctor -v` green) | `<ANDROID_SDK>/licenses` |
| ADB (`platform-tools`) | Installed | Android Debug Bridge `1.0.41` (Version `37.0.1-15733141`) | `<ANDROID_SDK>/platform-tools` |
| Visual Studio | Installed | Visual Studio Community 2022 (`17.14.45`, build `17.14.37906.3`) | `<VS_2022>` |
| Windows C++ Toolchain | Installed | Desktop development with C++ (`VC.Tools.x86.x64`), MSVC compiler, CMake, Ninja, Windows 10 SDK `10.0.26100.0` | Bundled in `<VS_2022>` |
| Git | Installed via VS 2022 (added to User `PATH`) | `2.56.1.windows.1` | `<VS_2022>/.../Team Explorer/Git/cmd` |
| Android Studio | Not installed (not required) | — | Command-line SDK tools and JDK 17 satisfy all Android build requirements |

---

## 3. Compatibility with Project Constraints

From `pubspec.yaml`:

* Dart SDK constraint: `>=3.4.0 <4.0.0` → installed `3.14.0` (**compatible**).
* Flutter SDK constraint: `>=3.22.0` → installed `3.50.0` (**compatible**).
* Windows Desktop support: enabled (`enable-windows-desktop` active; `Windows (desktop)` detected by `flutter devices`).
* Android support: enabled (`enable-android` active; API 34, 35, and 36 platforms + build tools present).

No SDK downgrade or reinstallation was required.

---

## 4. Connected Target Devices

| Target | Device Identifier | Platform / ABI | OS Version |
|---|---|---|---|
| Windows Desktop | `windows` | `windows-x64` | Windows 11 (`10.0.26300.10075`) |
| Android Phone (Wireless ADB) | `M2101K6I` (`sweetin`, wireless TLS mDNS) | `android-arm64` | Android 16 (API 36) |

The Android device was already paired with this workstation (`ADHUNIK`) over Wi-Fi wireless debugging and detected automatically by `adb` and `flutter devices`.

---

## 5. Issues Identified and Corrections Applied (Phase 2)

1. **Git missing from `PATH` (blocked direct `dart` CLI invocation):**
   * **Symptom:** Running `dart --version` or `dart format` triggered an error in Flutter's `update_engine_version.ps1` because `git` was not on `PATH`.
   * **Root Cause:** Git `2.56.1.windows.1` was already installed inside Visual Studio 2022 (`Team Explorer/Git/cmd`), just not exposed on User `PATH`.
   * **Fix:** Added the existing Visual Studio Git `cmd` directory to the User `PATH` environment variable. Re-verified `git --version`, `dart --version`, and `scripts/Check-Environment.ps1` — all now report `[ok]`.

2. **Duplicate `adb.exe` entry in User `PATH`:**
   * **Symptom:** `flutter doctor -v` warned that two `adb.exe` binaries existed (one under `<USER_HOME>/AppData/Local/Android/Sdk/platform-tools` on User `PATH`, and one under `<ANDROID_SDK>/platform-tools` pointed to by `ANDROID_HOME`). Invoking `adb` from `PATH` restarted the daemon against a different binary than Flutter used.
   * **Fix:** Updated the User `PATH` entry to point to `<ANDROID_SDK>/platform-tools` so `adb` and `flutter` always use the same binary and daemon. No existing files were deleted from disk.

---

## 6. Post-Configuration Verification

* `scripts/Check-Environment.ps1` → exit code `0` (`Flutter`, `Dart`, `Java`, `Git`, `ANDROID_HOME`, and `Visual Studio Community 2022` all `[ok]`).
* `flutter doctor -v` → Flutter, Windows Version, Android toolchain, Visual Studio 2022, Connected devices, and Network resources all green (`[√]`).
