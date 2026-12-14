# ARVION

Offline-first business management for **Windows desktop** and **Android**, built
with Flutter. Sales, purchases, inventory, payments, expenses, accounts, reports,
documents and portable backups — in English and Bangla — with all data stored
locally in SQLite.

> **Status:** Stage 3 source delivery. The complete application is written, but it
> has **not been compiled or tested** — the authoring PC has no Flutter SDK. The
> first run on your machine should be `scripts\Analyze-Project.ps1`; see
> `DESTINATION_PC_SETUP.md` and `docs/TESTING.md` for exactly what is verified and
> what is not.

## What it does

| Area | Highlights |
|---|---|
| Dashboard | sales/purchase/profit/dues KPIs, 30-day trend, recent transactions, low stock |
| Customers & suppliers | profiles, opening balances, derived outstanding, statements, payment history |
| Products | SKU/barcode, category, unit, purchase & sale price, opening/min stock, services |
| Inventory | append-only movement ledger, signed adjustments, low-stock alerts, valuation |
| Sales | invoices with discounts/tax, partial payments, returns that restore stock |
| Purchases | supplier bills, partial payments, returns that send stock back |
| Payments | customer/supplier, allocated to a document or on-account, delete rewinds the document |
| Expenses | categories, paying account, payee, attachment path |
| Accounts | cash/bank/MFS, transfers, per-account ledger |
| Reports | nine reports with period filters, export to PDF/CSV/XLSX of exactly the visible rows |
| Documents | A4 invoice, purchase bill, statements, paginated reports; print or save |
| Backup | portable `.arvionbackup` (ZIP + `VACUUM INTO` snapshot + SHA-256), validated restore with safety copy |
| Settings | business profile, theme (light/dark/system), language (EN/BN), currency, numbering, invoice footer/terms, PIN lock |

Money is **integer minor units** everywhere; documents, stock movements,
payments and audit rows are written in single SQLite transactions.

## Quick start

```powershell
# from this folder
.\scripts\Check-Environment.ps1
.\scripts\Setup-Project.ps1      # generates windows\ and android\, runs pub get
.\scripts\Analyze-Project.ps1
.\scripts\Run-Tests.ps1
flutter run -d windows
```

No code generation step is required (`build_runner` is not used).

## Project layout

```
lib/app/        router, shell, lock screen
lib/core/       database, theme, branding, localization, services, utils
lib/features/   one folder per module (screens + repository)
lib/shared/     reusable widgets and responsive layout
assets/         brand PNGs, bundled fonts
docs/           design, architecture, schema, testing, build, PDF, backup, i18n, troubleshooting
scripts/        8 PowerShell scripts (env check, setup, deps, analyze, test, verify, build win/apk)
test/           unit, database, widget, pdf
integration_test/  14-step acceptance flow
```

## Documentation

| Document | Contents |
|---|---|
| `docs/ASSET_AUDIT.md` | supplied assets, what was extracted, what is missing |
| `docs/DESIGN_IMPLEMENTATION_MAP.md` | approved design → Flutter location |
| `docs/TECHNICAL_BLUEPRINT.md` | the plan, stack choices and trade-offs |
| `docs/ARCHITECTURE.md` | layers, providers, routing, responsive rules |
| `docs/DATABASE_SCHEMA.md` | every table, relationship, derived value, integrity rule |
| `docs/FEATURE_MATRIX.md` | implemented / partial / not implemented, per feature |
| `docs/IMPLEMENTATION_ROADMAP.md` | phases and the ordered task list for your PC |
| `docs/DESIGN_FIDELITY_REPORT.md` | element-by-element fidelity, known differences |
| `docs/TESTING.md` | what the tests cover and what has actually run |
| `docs/BUILD_GUIDE.md` | Windows/Android build, signing, icons |
| `docs/BACKUP_RESTORE.md` | backup format, validation, recovery |
| `docs/PDF_EXPORT.md` | documents, fonts, export, Bengali caveat |
| `docs/LOCALIZATION.md` | key system, adding strings/languages |
| `docs/TROUBLESHOOTING.md` | build, runtime and data problems |
| `docs/DEVELOPMENT_PROGRESS.md` | phase-by-phase state and known issues |
| `DESTINATION_PC_SETUP.md` | copy → install → build, step by step |

## Brand

The logo files in `assets/branding/shared/` are the approved Stage 1 artwork,
recovered from the supplied identity sheet (not redrawn). The wordmark is typeset
in the bundled font because no vector wordmark was supplied — the one documented
difference.

## Licence and fonts

Application code: as agreed for the ARVION project. Bundled fonts are Noto Sans
and Noto Sans Bengali under the SIL Open Font License 1.1 (see `assets/fonts/`).
