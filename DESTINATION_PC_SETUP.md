# ARVION — Destination PC Setup

Copy this folder to your main PC and follow the steps in order. Nothing here
requires an internet connection except the one-time tool installs and
`flutter pub get`.

---

## 1. Copy the project folder

Copy the whole `ARVION` folder (the one containing `pubspec.yaml`) to any location
on the new PC — drive letter and folder name do not matter.

Do **not** copy:

* `.dart_tool\`
* `build\`
* `android\.gradle\`
* `windows\flutter\ephemeral\`

They are machine-specific and are recreated. If you copy them by accident, delete
them before step 7.

`windows\` and `android\` will be generated on this PC in step 2 (they were
deliberately not generated on the authoring machine, which had no Flutter SDK).

---

## 2. Install Flutter

1. Download the Flutter SDK (stable channel) and extract it to a short path with
   no spaces.
2. Add `flutter\bin` to your user `PATH`.
3. Open a **new** terminal and run:

```powershell
flutter --version
flutter doctor
```

4. Generate the platform folders and dependencies:

```powershell
cd <the ARVION folder>
.\scripts\Setup-Project.ps1
```

This runs `flutter create --platforms=windows,android --project-name arvion --org com.arvion .`
and then `flutter pub get`. It will not overwrite folders that already exist.

5. Commit the generated `windows\` and `android\` folders plus `pubspec.lock`
   once the app builds.

---

## 3. Configure the Android SDK

1. Install Android Studio (or the command-line tools).
2. In SDK Manager install: Android SDK Platform 34, Android SDK Build-Tools,
   Android SDK Command-line Tools, Android SDK Platform-Tools.
3. Set `ANDROID_HOME` (or `ANDROID_SDK_ROOT`) to the SDK folder.
4. Accept licences:

```powershell
flutter doctor --android-licenses
```

5. Make sure `JAVA_HOME` points to JDK 17.
6. Verify: `flutter doctor -v` — the Android toolchain line must be green.

---

## 4. Enable Windows desktop support

1. Install **Visual Studio 2022** with the **Desktop development with C++**
   workload (MSVC v143, Windows 10/11 SDK).
2. Enable desktop support and check devices:

```powershell
flutter config --enable-windows-desktop
flutter devices
```

3. `Windows (desktop)` must appear in the device list.

---

## 5. Open the project

Open the folder (not a parent folder) in your IDE:

* VS Code: **File → Open Folder**, choose the ARVION folder.
* Android Studio: **Open**, choose the folder containing `pubspec.yaml`.

Select the Flutter SDK when prompted. Do not open `windows\` or `android\` as
separate projects.

---

## 6. Retrieve dependencies

```powershell
.\scripts\Get-Dependencies.ps1
```

or `flutter pub get`. This creates `pubspec.lock` — **commit it** so every machine
resolves identical versions.

If you changed `pubspec.yaml`, run it again.

---

## 7. Run code generation (not required)

**Skip this step.** The project has no code generation:

* database SQL is hand-written (`lib/core/database/schema.dart`),
* localization uses hand-written maps,
* there are no ARB, freezed, json_serializable or drift table files.

If someone later adds `build_runner`, the command would be
`dart run build_runner build --delete-conflicting-outputs` — but it is not part of
this project.

---

## 8. Run static analysis

```powershell
.\scripts\Analyze-Project.ps1
```

This runs `dart format --set-exit-if-changed` and `flutter analyze`. Expect a
small number of findings on the very first run (the code has never been analyzed);
fix them and re-run until clean. Use `-Fix` to apply formatting.

---

## 9. Run the tests

```powershell
.\scripts\Run-Tests.ps1
.\scripts\Run-Tests.ps1 -Integration
```

Expected suites: unit (money, invoice calculator), database (schema, CRUD,
constraints, rollback, stock/dues), widget (logo switching, responsive tables),
PDF (English/Bengali invoice, multi-page), integration (14-step flow including
backup/restore).

Notes:

* If SQLite is unavailable the database tests report **skipped**, not passed.
* PDF tests need the bundled fonts and will fail loudly if assets are missing.
* The integration test creates its own temporary database and deletes it.

---

## 10. Run on Windows

```powershell
flutter run -d windows
```

First launch shows onboarding (business name, currency, language, theme) and
creates Cash and Bank accounts. Then check:

* dashboard numbers match the data you enter,
* theme Light → Dark → System switches the logo instantly,
* a sale → invoice PDF → payment → due reaches zero,
* a backup saves and restores.

---

## 11. Run on Android

```powershell
flutter devices
flutter run -d <device-id>
```

Use a real device or an emulator with API 34. Verify bottom navigation, card
lists, the date picker and the file save dialog for a backup.

---

## 12. Build the Windows release

```powershell
.\scripts\Build-Windows.ps1
```

Output: `build\windows\x64\runner\Release\`. Distribute the **whole folder**.
The app stores data in the per-user application-support directory.

---

## 13. Build the Android APK

```powershell
.\scripts\Build-Android.ps1
# or: .\scripts\Build-Android.ps1 -Split
# or: .\scripts\Build-Android.ps1 -AppBundle
```

Output: `build\app\outputs\flutter-apk\app-release.apk`.

The release is unsigned until you configure your own keystore
(`android/key.properties`, referenced from `android/app/build.gradle`). Never
commit the keystore or its passwords.

---

## 14. Troubleshooting common problems

| Problem | Fix |
|---|---|
| `flutter` not recognised | Add `flutter\bin` to PATH, open a new terminal |
| `windows\` missing | `.\scripts\Setup-Project.ps1` |
| Visual Studio toolchain error | Install the C++ desktop workload |
| Android licences | `flutter doctor --android-licenses` |
| Gradle/JDK errors after copying | Delete `build\`, `android\.gradle\`, run `flutter clean`, `flutter pub get` |
| "A file with this name already exists" from `flutter create` | The platform folders already exist — that is fine, skip step 2's create |
| Bengali PDF looks wrong | See `docs/PDF_EXPORT.md` §5; this is an open item, not a build error |
| Backup restore says invalid | Use a file produced by ARVION; newer-schema backups are refused by design |

Full lists: `docs/TROUBLESHOOTING.md`.

---

## After the first successful build

1. Update `docs/DESIGN_FIDELITY_REPORT.md` with what you actually see.
2. Inspect a Bengali invoice and update `docs/PDF_EXPORT.md` §5.
3. Run `.\scripts\Verify-Source.ps1` before archiving or sharing the project.
4. Update `docs/DEVELOPMENT_PROGRESS.md` (tests now executed, results).
