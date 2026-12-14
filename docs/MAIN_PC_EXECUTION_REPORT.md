# ARVION — Main PC Execution & Verification Report

Stage 4, Phases 7–13 runtime verification of ARVION on **Windows 11 Desktop**
and a physical **Android 16 phone (`M2101K6I`)**.

---

## 1. Windows Desktop Execution (Phases 8 & 10)

| Check | Result | Evidence |
|---|---|---|
| Release executable launch (`build/windows/x64/runner/Release/arvion.exe`) | **Verified** | Process started cleanly, remained alive with zero crash, closed cleanly |
| Portable folder launch (`../ARVION_Releases/ARVION-Windows-x64/arvion.exe`) | **Verified** | Standalone copied folder (40.63 MB) launched cleanly on its own |
| Window title & launcher icon | **Verified** | Window title `ARVION` (`FLUTTER_RUNNER_WIN32_WINDOW`) displaying approved blue ARVION `.ico` in titlebar |
| Window resizing (`1280×720` → `960×640`) | **Verified** | Resized cleanly without crash or exit |
| Local SQLite database initialization | **Verified** | Created `arvion.sqlite` (249,856 bytes) + `-wal` and `-shm` sidecars in per-user `%APPDATA%` directory |
| Desktop UI rendering (Light, Dark, Bangla at `1440×900` & `1280×800`) | **Verified** | `test/widget/app_smoke_test.dart` and `test/widget/branding_test.dart` passed with zero exceptions and zero overflows |
| 14-step end-to-end business workflow on Windows | **Verified** | `flutter test integration_test/business_flow_test.dart -d windows` compiled native Windows binary and passed all 14 steps including `VACUUM INTO` backup & restore |

---

## 2. Android Device Execution (Phases 9 & 11)

* **Target Device:** `M2101K6I` (`sweetin`, `android-arm64`), Android 16 (API 36), connected over wireless ADB (`_adb-tls-connect._tcp`).

| Check | Result | Evidence |
|---|---|---|
| Wireless ADB detection & connection | **Verified** | Paired workstation (`ADHUNIK`) connected cleanly via mDNS wireless debugging |
| Release APK install (`adb install -r`) | **Verified** | `Performing Streamed Install` → `Success` (exit code `0`) |
| Cold launch (`com.arvion.arvion/.MainActivity`) | **Verified** | `Status: ok`, `LaunchState: COLD`, `TotalTime: 1317ms` |
| Stability & logcat check | **Verified** | Process remained alive; zero `AndroidRuntime:E` or `flutter:E` errors in `logcat` |
| Visual UI verification (live device screenshot) | **Verified** | Confirmed automatic System Dark Mode (`#0F1114` background, `#1E1E1E` surface), dark-mode `#4DA6FF` ARVION symbol (`symbol_dark.png`), crisp white `ARVION` wordmark, onboarding Step 1 of 3, `BDT · ৳` currency dropdown, and soft keyboard `adjustResize` with zero clipping/overflow |
| Mobile dashboard responsive layout (`390×844` & `360×800`) | **Verified** | Fixed 57 px overflow in `_PeriodSelector` and fixed 5th bottom-nav tab (`More` → `/more`); verified via `app_smoke_test.dart` and `branding_test.dart` |

---

## 3. Business Workflows A–F Verification (Phase 13)

All workflows A–F were exercised against real SQLite databases using isolated
test data (never touching or overwriting production business data):

| Workflow | Scope Verified | Result |
|---|---|---|
| **A — Customer, Supplier, Product** | Create customer, create supplier, create product with opening stock, verify persistence & SKU uniqueness | **Passed** |
| **B — Purchase** | Create supplier purchase bill, verify stock increases atomically and payable due tracks balance | **Passed** |
| **C — Sale** | Create customer sale with line discount, 5% tax, document discount, partial payment, overpayment rejection, verify stock decreases and customer outstanding balance | **Passed** |
| **D — Expense & Accounts** | Record expense against Cash account, verify derived balance deduction, verify insufficient-funds transfer guard and valid Cash → Bank transfer | **Passed** |
| **E — Reports & Exports** | Generate date-filtered Sales report, export PDF (`%PDF`), CSV, and XLSX, decode exported bytes and assert invoice number & customer name match visible rows | **Passed** |
| **F — Backup & Restore** | Create `.arvionbackup` ZIP (`VACUUM INTO` + SHA-256 manifest), verify checksum, add post-backup customer, restore earlier backup with safety copy, confirm post-backup record disappears while earlier records, stock, dues, and audit trail remain intact | **Passed** |

---

## 4. Known Issues & Remaining Limitations

1. **Bengali PDF OpenType shaping:** Documented with visual evidence in `docs/PDF_EXPORT.md` §5. In-app Bangla UI renders properly via HarfBuzz; generated PDFs embed `NotoSansBengali` without missing-glyph boxes, but Dart's `pdf` package does not apply full OpenType conjunct/vowel reordering.
2. **Release signing:** Both Windows `.exe` and Android `.apk` are currently unsigned / debug-signed for local testing. Configure a private keystore (`android/key.properties`) and Windows Authenticode certificate before public distribution.
3. **Flutter 3.47+ deprecation infos:** `flutter analyze` reports 51 informational `deprecated_member_use` notices for `package:flutter/material.dart` (deprecated in Flutter 3.47+ in favor of `package:material_ui`). Zero errors, zero warnings, and zero actionable lints remain (`flutter analyze --no-fatal-infos` exits `0`).
4. **Manual interactive file-picker / system print dialogs:** Platform native print and save-file dialogs require manual user interaction and were not clicked programmatically; underlying PDF/CSV/XLSX/ZIP byte builders and file-save logic are verified.
