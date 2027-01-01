# ARVION — Architecture

## 1. Shape

Feature-first, layered:

```
UI (screens, dialogs, widgets)
      │  reads providers, never SQL
State (Riverpod providers, controllers)
      │
Repositories (one per feature)     ── services (export, backup, PDF, session)
      │                                   │
Database helper (AppDatabase)  ◄──────────┘
      │
SQLite (drift + sqlite3_flutter_libs)
```

Rules enforced in the codebase:

* **No screen executes SQL.** Screens call repositories through providers. The
  single exception is read-only display queries for a document's payment list,
  which still use parameterised statements.
* **No widget hardcodes a colour or a string.** Colours come from
  `context.palette`; text comes from `AppLocalizations`.
* **Business rules live in repositories or `InvoiceCalculator`**, never in a
  widget.
* **Money is integer minor units** everywhere above the database.

## 2. Folder structure (actual)

```
lib/
  main.dart                     entry: opens the session, overrides sessionProvider
  app/
    app.dart                    MaterialApp.router, theme/locale/lock wiring
    router.dart                 GoRouter, onboarding redirect, shell routes
    app_shell.dart              sidebar/top bar/mobile nav, global search, quick actions
    lock_screen.dart            PIN gate
  core/
    branding/brand_logo.dart    BrandAssets, BrandMark, BrandLogo
    database/                   schema.dart (DDL + seeds), app_database.dart (executor)
    errors/app_exception.dart   error codes + describeError()
    finance/invoice_calculator.dart
    localization/               app_localizations.dart, translations_en/bn.dart
    models/business_profile.dart
    providers.dart              every provider in one place
    services/                   session, profile_repository, export, backup, document_actions
    theme/                      app_palette, app_tokens, app_theme
    utils/                      money.dart, formatters.dart
  features/
    accounts/ dashboard/ expenses/ inventory/ invoices/ onboarding/
    parties/ payments/ products/ purchases/ reports/ sales/ settings/
    backup_restore/ customers/ suppliers/
      each: models, <feature>_repository.dart, *_screen.dart, dialogs
  shared/
    layout/responsive.dart      breakpoints + ResponsiveGrid
    widgets/                    ArvionCard, StatTile, DataTableView, fields, dialogs, states
assets/  branding/ fonts/ icons/ images/
docs/    this documentation
scripts/ 8 PowerShell scripts
test/    unit/ database/ widget/ pdf/
integration_test/
tools/   asset extraction + translation key checker
```

Largest files are screens (300–550 lines); no file mixes UI and persistence.

## 3. State management

* Riverpod 2 (`flutter_riverpod`) with plain `Provider` for repositories and
  `AsyncNotifierProvider` for the business profile.
* `databaseRevisionProvider` is a counter bumped after a restore; every
  repository provider watches it, so all data providers rebuild against the new
  database file without restarting the app.
* Screens keep local `Future` state for list loading (`FutureBuilder`), which
  keeps the widget tree simple and makes refresh explicit.
* Screen-level filters (search text, period, tabs) are widget state.

## 4. Navigation

`GoRouter` with a single `ShellRoute`:

* `/onboarding` (outside the shell)
* Inside the shell: `/dashboard`, `/sales`, `/sales/new`, `/sales/:id`,
  `/purchases`, `/purchases/new`, `/purchases/:id`, `/invoices`, `/payments`,
  `/expenses`, `/accounts`, `/products`, `/customers`, `/customers/:id`,
  `/suppliers`, `/suppliers/:id`, `/inventory`, `/reports`, `/settings`,
  `/backup`, `/more`.
* A `redirect` sends an unfinished setup to `/onboarding` and a completed setup
  away from it. The router is refreshed by a `ValueNotifier` that listens to the
  profile, so the redirect re-evaluates without recreating the router.

## 5. Responsive strategy

| Range | Behaviour |
|---|---|
| < 600 px | bottom navigation, card lists, stacked form fields |
| 600–899 px | bottom navigation, card lists, two-column fields |
| 900–1279 px | permanent icon rail, data tables, two-column page bodies |
| ≥ 1280 px | full sidebar (collapsible), data tables, dashboard 4-column KPI row |

Breakpoints live in `AppSizes`; `context.useCompactTables` (900 px) is the single
switch used by tables.

## 6. Database access

`AppDatabase extends GeneratedDatabase` over a `NativeDatabase`, so Drift
provides connection management, transactions, migrations and parameter binding
while the SQL stays explicit. Helpers: `select`, `selectOne`, `insert`, `write`,
`scalarInt`, `log`, `readSetting`, `writeSetting`. Every parameter is a
`Variable<T>`; no user value is concatenated into SQL.

Transactions: `SalesRepository.create` is a single transaction covering the
document, items, stock movements, payment and audit row — the pattern used by
purchases, returns, transfers, adjustments and payments.

## 7. Services

| Service | Responsibility |
|---|---|
| `AppSession` | Resolves the application-support directory, opens the DB, owns the attachment/backup directories, replaces the DB file for a restore (with a safety copy) |
| `ProfileRepository` | Profile row + document number sequences |
| `ExportService` | `ReportTable` → PDF/CSV/XLSX, save-with-picker, tabular import |
| `BackupService` | ZIP backup with manifest + SHA-256, inspection, restore, master-data CSV |
| `DocumentPdfService` | Invoices, bills, statements, paginated reports |
| `DocumentActions` | Print/share through the `printing` plugin |

## 8. Error handling

Repositories throw `AppException(code, details)`. `describeError(context, error)`
maps codes (`insufficientStock`, `duplicateSku`, `amount`, `quantity`,
`hasTransactions`, `invalidBackup`, `required`, `notFound`, database errors…) to
translated messages. Screens catch at the action boundary and show an inline
snackbar; list loads show `ErrorState` with retry. Database exceptions never
reach the user as raw SQL text.

## 9. Security posture

* No accounts and no server. The updater and local sync are the only code that uses a network. Each has its own switch and is off until the person turns it on.
* PIN gate is a UI lock (SHA-256 with a random salt); the database file itself is
  **not encrypted** — stated in Settings and in BACKUP_RESTORE.md.
* All SQL is parameterised; table names come from enums, never user input.
* Destructive actions require confirmation; restores write a safety copy first.
* `audit_logs` records create/update/delete/adjustment/payment actions.

## 10. Portability

* No absolute paths: the data directory comes from `path_provider` at runtime.
* Parity between Windows and Android is achieved through the same SQLite file
  format and the same backup format (a ZIP containing a `VACUUM INTO` snapshot).
* `scripts/Verify-Source.ps1` fails the build if a drive letter, user path or
  generated folder appears in the source tree.
