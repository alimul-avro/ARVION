# ARVION — Troubleshooting

## Build and toolchain

| Symptom | Cause | Fix |
|---|---|---|
| `flutter` is not recognised | Flutter not on PATH | Add `<flutter>\bin` to PATH, reopen the terminal, run `flutter doctor` |
| `Unable to find suitable Visual Studio toolchain` | VS C++ workload missing | Visual Studio Installer → Desktop development with C++ (MSVC v143 + Windows SDK) |
| `cmdline-tools component is missing` | Android SDK incomplete | Install "Android SDK Command-line Tools" via SDK Manager, accept licences |
| `Android license status unknown` | licences not accepted | `flutter doctor --android-licenses` |
| `Execution failed for task ':app:...'` after copying the project | stale `build\` or `.gradle\` from another machine | delete `build\`, `android\.gradle\`, run `flutter clean`, then `flutter pub get` |
| `windows\` missing | platforms not generated | `.\scripts\Setup-Project.ps1` |
| Gradle/JDK version mismatch | wrong JDK | Use JDK 17 (bundled with recent Android Studio) and set `org.gradle.java.home` or `JAVA_HOME` |
| Build works but the exe does nothing | only `arvion.exe` was copied | copy the whole `Release` folder |
| `dart` CLI fails with `git is not recognized` | `git.exe` not on `PATH` (needed by Flutter's `update_engine_version.ps1`) | Add Git (or Visual Studio's bundled `Team Explorer/Git/cmd`) to User `PATH` |
| `flutter doctor` warns of multiple `adb` binaries | Two `platform-tools` folders on system / `PATH` mismatch with `ANDROID_HOME` | Point User `PATH` to `<ANDROID_SDK>/platform-tools` matching `ANDROID_HOME` |
| `A parameter with the name 'Debug' was defined multiple times` in build scripts | `[CmdletBinding()]` reserves `-Debug` in PowerShell | Fixed in Stage 4: use `-DebugBuild` on `Build-Windows.ps1` / `Build-Android.ps1` |
| `:file_picker:checkReleaseAarMetadata` fails requiring `compileSdk 36` | `file_picker` 8.x targets `compileSdk 34` while Flutter's lifecycle plugin requires 36 | Fixed in Stage 4: `android/build.gradle.kts` aligns plugin subprojects with `compileSdk < 36` to `36` |
| `PathAccessException` deleting temp folder on Windows in integration test | Open SQLite handle not closed before `deleteSync` | Fixed in Stage 4: `addTearDown` calls `await session.close()` before deleting temp dir |

## Runtime

| Symptom | Cause | Fix |
|---|---|---|
| App opens on the onboarding screen every time | settings save failed | check the console for a database error; verify the profile row exists (`SELECT * FROM business_profile`) |
| `sessionProvider must be overridden` | app started without the override (e.g. a test pumping `ArvionApp` directly) | wrap in `ProviderScope(overrides: [sessionProvider.overrideWithValue(session)])` |
| Blank window with a spinner | profile load threw | run with `flutter run -d windows` and read the console |
| Logo does not change with the theme | theme mode pinned to a fixed value in Settings | set Appearance → System |
| Bangla text shows boxes | font not bundled | confirm `assets/fonts/NotoSansBengali-*.ttf` exist and are listed in `pubspec.yaml` |
| Dates show English month names in Bangla | profile locale not `bn` | Settings → Language → বাংলা |

## Data and money

| Symptom | Cause | Fix |
|---|---|---|
| "Not enough stock" when stock looks available | stock is the sum of *all* movements for that product; a previous sale/return already consumed it | open Inventory → ledger and filter by the product |
| Customer balance looks doubled | a payment allocated to an invoice *and* counted as an on-account payment | allocation is by `sale_id`; on-account payments have `sale_id IS NULL`. Check the payments list for duplicates |
| Account balance negative | expenses/transfers exceed inflows | allowed by design (overdraft-ish); review the ledger dialog |
| Cannot delete a product | it appears on a sale or purchase | deactivate it instead (`is_active`); deletion is refused by design |
| Cannot delete a customer | they have documents (`ON DELETE RESTRICT`) | keep the record; use deactivation |
| Invoice number jumps | numbers are reserved inside transactions | a rolled-back transaction may consume a number; this is expected |

## Backup and restore

| Symptom | Cause | Fix |
|---|---|---|
| "Invalid backup" on restore | wrong file type, corrupt ZIP, checksum mismatch, or a backup from a newer schema | use a file created by ARVION; update the app if the schema is newer |
| Restore appears to do nothing | the screen was not refreshed | the app bumps `databaseRevisionProvider`; if you restored from a script, restart the app |
| Data missing after restore | the backup was older than expected | restore `backups/safety-before-restore.sqlite` (see BACKUP_RESTORE.md §6) |
| Cannot find the data folder | resolved at runtime | `path_provider` application-support directory; search for `arvion.sqlite` |

## PDF and printing

| Symptom | Cause | Fix |
|---|---|---|
| Bengali conjuncts look wrong | `pdf` package lacks full shaping | see PDF_EXPORT.md §5; do not claim support until inspected |
| Print dialog does not open | printing plugin unavailable in that environment | the app falls back to the save dialog |
| PDF has no logo | asset not found at runtime | confirm `assets/branding/shared/symbol_light.png` is declared in `pubspec.yaml` |

## Tests

| Symptom | Cause | Fix |
|---|---|---|
| Database tests are skipped | host has no sqlite3 library | run on the destination PC; skips are not passes (see TESTING.md) |
| PDF tests fail loading fonts | assets missing or not declared | `flutter pub get`, confirm the `assets:` section |
| Widget test fails on text | localization delegate missing | wrap the widget under test in a `MaterialApp` with `AppLocalizations.delegate` |

## When all else fails

1. `flutter clean`
2. delete `.dart_tool\` and `build\`
3. `flutter pub get`
4. `flutter doctor -v` and read the first red line
5. `.\scripts\Analyze-Project.ps1` and fix the first analyzer error (later ones
   are often caused by it)
