# ARVION — Development Progress

Last updated: Stage 3 hand-off.

## Environment of record

The authoring PC has **no Flutter, Dart, Java, Node, Python or Bun**. Only
PowerShell 5.1 and .NET/System.Drawing are available. Therefore this project has
**never been compiled, analyzed, formatted or tested**. Every claim below is about
source files present in the repository, not about executed behaviour.

## Phase log

### Phase 1 — Asset and environment audit ✅ (source)

* Inspected both supplied sheets (brand identity, UI/UX).
* Recovered logo/icon PNGs from the sheets with a two-matte alpha method
  (`tools/compose-assets.ps1`, `tools/asset_sheet.template.html`).
* Downloaded and verified five OFL fonts.
* Wrote `docs/ASSET_AUDIT.md` and `docs/DESIGN_IMPLEMENTATION_MAP.md`.
* Recorded the environment gap (no SDK) and the consequence for verification.

### Phase 2 — Technical blueprint ✅

`docs/TECHNICAL_BLUEPRINT.md`, `ARCHITECTURE.md`, `DATABASE_SCHEMA.md`,
`FEATURE_MATRIX.md`, `IMPLEMENTATION_ROADMAP.md`.

### Phase 3 — Foundation ✅ (source)

* `pubspec.yaml` (no codegen dependencies), `.gitignore`, `analysis_options.yaml`.
* Theme: `app_palette.dart`, `app_tokens.dart`, `app_theme.dart`; branding
  widget with automatic light/dark asset switching.
* Localization: `AppLocalizations` + `kEnglish`/`kBangla` (525 keys each, parity
  checked with `tools/check-keys.ps1`).
* Database: 17 business tables + infrastructure tables, indexes, seeds,
  migrations map, hand-written `AppDatabase extends GeneratedDatabase`.
* `providers.dart` (session, database revision, every repository, profile
  controller, theme/locale/unlock).
* Router (single shell, onboarding redirect, 22 routes), app shell (sidebar, top
  bar, mobile nav, More screen), lock screen.

### Phase 4 — Core data modules ✅ (source)

Onboarding (3 steps, creates Cash/Bank accounts), dashboard (KPIs, trend chart,
recent transactions, low stock), customers/suppliers (list, form, detail,
statement, payments), products (form, categories, units).

### Phase 5 — Inventory ✅ (source)

Movement ledger, signed adjustments with stock guard, low-stock list, valuation,
tracked-item count.

### Phase 6 — Operations ✅ (source)

Sales (editor, detail, returns, payments), purchases (editor, detail, returns,
payments), invoices register, payments (list, record, delete with document
rewind), expenses (category, account, attachment, edit/delete).

### Phase 7 — Financial ✅ (source)

Accounts with derived balances, transfers with insufficient-funds guard, ledger
dialog, cash-flow report, dues report.

### Phase 8 — Documents and reports ✅ (source)

`DocumentPdfService` (invoice, bill, statement, paginated report with repeating
headers and page numbers), `ExportService` (PDF/CSV/XLSX + save picker),
nine reports with period filters.

### Phase 9 — Backup and restore ✅ (source)

ZIP + manifest + SHA-256, `VACUUM INTO` snapshot, inspection, restore with
safety copy and database-revision bump, master-data CSV export.

### Phase 10 — UI completion ✅ (source)

Desktop/mobile layouts via breakpoints, light/dark/system themes, EN/BN,
empty/loading/error states, dialogs, tables→cards, settings.

### Phase 11 — Testing and verification ⚠️ (written, not executed)

* 8 PowerShell scripts, 5 test files + 1 integration test.
* `tools/check-keys.ps1` executed here: 525 EN / 525 BN keys, parity, no missing
  concrete keys.
* `tools/check-imports.ps1` executed here: 523 relative imports, all resolve.
* `tools/check-syntax.ps1` executed here: delimiters balance in 86 Dart files.
* `scripts/Verify-Source.ps1` executed here: pass (portable paths, no generated
  folders, translation parity).
* No Dart command has been run.

## Files added (high level)

```
lib/                  ~70 Dart files (core, app, features, shared)
assets/               5 fonts, 4 PNG brand assets, image placeholder dir
docs/                 15 documents including this one
scripts/              8 PowerShell scripts
test/                 unit(2), database(2), widget(1), pdf(1)
integration_test/     1 flow test
tools/                2 asset tools + key checker
README.md, DESTINATION_PC_SETUP.md, pubspec.yaml, analysis_options.yaml, .gitignore
```

## Tests executed (updated in Stage 4)

| Suite | Executed | Result |
|---|---|---|
| Unit (`money`, `invoice_calculator`) | yes | **20 / 20 passed** |
| Database (`database`, `sales_flow`, `workflows`) | yes (native SQLite) | **14 / 14 passed (0 skipped)** |
| Widget (`branding`, `app_smoke`) | yes | **7 / 7 passed** |
| PDF (`document_pdf`) | yes | **5 / 5 passed** (Bengali shaping visually inspected; caveat recorded in `docs/PDF_EXPORT.md` §5) |
| Integration (`business_flow_test`, Windows) | yes | **1 / 1 passed** (14-step flow + backup/restore) |

Stage 4 main PC setup, static analysis (`0` errors, `0` warnings), Windows
release build (`build/windows/x64/runner/Release/arvion.exe`), Android release
APK build (`build/app/outputs/flutter-apk/app-release.apk`), and live launch on
Windows 11 Desktop and Android 16 (`M2101K6I`) are complete. See
`docs/MAIN_PC_ENVIRONMENT_REPORT.md`, `docs/MAIN_PC_SOURCE_AUDIT.md`,
`docs/MAIN_PC_ANALYSIS_REPORT.md`, `docs/MAIN_PC_TEST_REPORT.md`,
`docs/MAIN_PC_BUILD_REPORT.md`, and `docs/MAIN_PC_EXECUTION_REPORT.md`.

Non-Dart checks that were executed: translation key parity (pass), font file
magic bytes (pass), asset extraction visual review (pass), relative-import
resolution (pass, 523 imports), delimiter balance (pass, 86 files), source
portability via `Verify-Source.ps1` (pass), and a hand review of hand-written
SQL placeholder counts (reviewed, not executed).

## Known issues / risks

1. **Nothing compiled.** First `flutter analyze` will almost certainly report a
   handful of issues (unused imports, one or two API details). Budget a pass to
   fix them.
2. **Bengali PDF shaping unverified** — do not claim Bengali PDF support until a
   rendered file is inspected (PDF_EXPORT.md §5).
3. `ProfileRepository.save` uses 25 positional placeholders for 26 columns (the
   id is literal `1`). Counted by hand; confirm on first run by saving Settings.
4. Product images have a DB field but no picker.
5. Guided import wizard, quotations, standalone receipts, roles/permissions and
   launcher-icon generation are not implemented (FEATURE_MATRIX).
6. `pubspec.lock` cannot be generated here; run `Get-Dependencies.ps1` first.
7. Windows/Android platform folders are intentionally absent; `Setup-Project.ps1`
   generates them with the destination Flutter version.

## Next tasks (in order)

1. `scripts\Get-Dependencies.ps1`
2. `scripts\Setup-Project.ps1`
3. `scripts\Analyze-Project.ps1` → fix findings
4. `scripts\Run-Tests.ps1` → fix failures
5. `scripts\Run-Tests.ps1 -Integration`
6. Visual fidelity pass against the sheets → update DESIGN_FIDELITY_REPORT
7. Bengali PDF inspection → update PDF_EXPORT
8. Release builds
