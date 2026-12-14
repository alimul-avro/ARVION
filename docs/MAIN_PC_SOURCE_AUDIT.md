# ARVION — Main PC Source Audit

Stage 4, Phase 3 audit of the transferred portable ARVION source project prior
to running platform setup, static analysis, tests, or builds.

---

## 1. Project Identification & Backup

* **Project confirmed:** `pubspec.yaml` declares `name: arvion`, `version: 1.0.0+1`, matching the approved offline-first Windows & Android business management application.
* **Backup taken before modification:** Full unmodified copy of all 141 files (3.34 MB) saved outside the repository before any Stage 4 changes.

---

## 2. Directory & File Integrity Check

Compared against `DESTINATION_PC_SETUP.md` and `docs/DEVELOPMENT_PROGRESS.md`:

| Item | Expected at Stage 3 Hand-off | Actual Status |
|---|---|---|
| `pubspec.yaml` | Present | Present (72 lines, valid YAML, no codegen deps) |
| `pubspec.lock` | Absent (generated on main PC) | Absent (expected — created in Phase 4) |
| `analysis_options.yaml` | Present | Present (`flutter_lints`, `strict-casts`, `strict-raw-types`) |
| `.gitignore` | Present | Present (excludes `.dart_tool/`, `build/`, `.gradle/`, `key.properties`, `*.jks`, etc.) |
| `lib/` | ~70+ Dart files | Present — 79 Dart files (`app/`, `core/`, `features/`, `shared/`, `main.dart`) |
| `test/` | 6 test files (unit, db, widget, pdf) | Present — 6 Dart files |
| `integration_test/` | 1 acceptance flow test | Present — `business_flow_test.dart` |
| `windows/` | Absent (generated via `Setup-Project.ps1`) | Absent (expected — generated in Phase 4) |
| `android/` | Absent (generated via `Setup-Project.ps1`) | Absent (expected — generated in Phase 4) |
| `assets/` | 4 brand PNGs, 5 OFL TTF fonts, `images/` | Present — all 4 PNGs verified (`89 50 4E 47`), all 5 TTFs verified (`00 01 00 00`) |
| `scripts/` | 8 PowerShell scripts | Present — all 8 scripts intact |
| `tools/` | Asset & static check scripts | Present — 7 files (note: `tools/asset_sheet.html` is present and gitignored) |
| `docs/` | 15 documentation files | Present — all 15 files intact |
| `README.md`, `DESTINATION_PC_SETUP.md` | Present | Present |

---

## 3. Dependency & Code Generation Review

* **Dependencies declared in `pubspec.yaml`:**
  * Runtime: `flutter_riverpod ^2.5.1`, `go_router ^14.2.7`, `drift ^2.20.2`, `sqlite3_flutter_libs ^0.5.24`, `path_provider ^2.1.4`, `path ^1.9.0`, `pdf ^3.11.1`, `printing ^5.13.1`, `excel ^4.0.6`, `csv ^6.0.0`, `file_picker ^8.1.2`, `archive ^3.6.1`, `crypto ^3.0.3`, `uuid ^4.4.2`.
  * Dev: `flutter_test`, `integration_test`, `flutter_lints ^4.0.0`.
* **Code generation:** None required (`build_runner`, `drift_dev`, `freezed`, `json_serializable` are not used; database schema in `lib/core/database/schema.dart` and localization maps in `lib/core/localization/` are hand-written).

---

## 4. Asset & Portability Verification

* **Brand assets verified:**
  * `assets/branding/shared/symbol_light.png` (94,182 bytes, valid PNG)
  * `assets/branding/shared/symbol_dark.png` (62,946 bytes, valid PNG)
  * `assets/icons/arvion_icon.png` (17,427 bytes, valid PNG)
  * `assets/icons/arvion_icon_dark.png` (20,088 bytes, valid PNG)
* **Font assets verified:**
  * `NotoSans-Regular.ttf`, `NotoSans-SemiBold.ttf`, `NotoSans-Bold.ttf`
  * `NotoSansBengali-Regular.ttf`, `NotoSansBengali-Bold.ttf`
  * All 5 confirmed valid TrueType binaries (`00 01 00 00`).
* **Portability script (`scripts/Verify-Source.ps1`):** Passed (exit code `0`) — no hardcoded drive paths, no personal user paths, no committed generated/cache folders, and 525/525 EN/BN translation key parity confirmed.

---

## 5. Audit Findings & Notes Before Phase 4

1. **Non-source authoring metadata folders present:** `.cloud-attachments/` (containing the two approved Stage 1/Stage 2 `.webp` design reference sheets) and `.freebuff/` are present in the root directory. They are harmless and left untouched; the `.webp` sheets serve as visual references during Phase 7 design fidelity verification.
2. **Untested codebase status:** As explicitly noted in `README.md` and `docs/DEVELOPMENT_PROGRESS.md`, Stage 3 was authored without a Flutter/Dart SDK, so compilation errors, analyzer findings, and runtime/test issues are expected during Phases 5–6 and must be fixed cleanly at their source.
3. **Platform folder generation required:** `windows/` and `android/` must be generated using the project's `scripts/Setup-Project.ps1` before analysis, test execution, and builds.
4. **Font family name note:** `pubspec.yaml` declares `ArvionSans` and `ArvionBengali`, whereas `docs/ASSET_AUDIT.md` mentions `ArvionSansBengali` in prose. Actual Dart code font family references will be checked during Phase 5 static analysis and Phase 7 visual verification.
