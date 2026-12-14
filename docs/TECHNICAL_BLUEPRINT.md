# ARVION — Technical Blueprint

This is the plan the code follows. Where the implementation differs, the
difference is stated.

## 1. Product overview

ARVION is an offline-first business management application for small
businesses: sales, purchases, inventory, payments, expenses, accounts, reports,
documents and backups, in English and Bangla, on Windows desktop and Android.

## 2. Functional scope

* **Core MVP:** onboarding, dashboard, customers, suppliers, products/services,
  inventory ledger and adjustments, sales (invoice, partial payment, return),
  purchases (bill, partial payment, return), payments (allocated and on-account),
  expenses, accounts & transfers, nine reports, PDF/CSV/XLSX export, backup &
  restore, settings, theme/language, app lock.
* **Secondary:** invoice register, statements per party, master-data CSV export,
  low-stock alerts, stock valuation, audit log.
* **Advanced (implemented, narrower than the brief's wishlist):** column-mapped
  import with preview/validation is limited to master-data export plus a
  tabular reader; there is no guided import wizard UI.
* **Future:** quotation documents, attachment thumbnails, multi-user roles,
  sync. These are explicitly *not* implemented.

## 3. Architecture

Feature-first, layered (see `docs/ARCHITECTURE.md`): screens → providers →
repositories → `AppDatabase` → SQLite. No SQL in widgets, no colours in widgets,
no business logic in widgets.

## 4. Technology stack

| Concern | Choice | Why |
|---|---|---|
| Framework | Flutter (stable) | one codebase for Windows + Android |
| State | `flutter_riverpod ^2.5.1` | compile-safe DI, testable overrides |
| Database | SQLite (`sqlite3_flutter_libs`) | offline, portable, transactional |
| DB toolkit | `drift ^2.20.2` | transactions, migrations, parameter binding — used **without** codegen |
| Navigation | `go_router ^14.2.7` | declarative routes, shell layout, redirects |
| PDF | `pdf ^3.11.1` + `printing ^5.13.1` | vector output, printing on both platforms |
| Spreadsheet | `excel ^4.0.6` | XLSX read/write |
| CSV | `csv ^6.0.0` | RFC-4180 output |
| Files | `file_picker ^8.1.2` | native save/open dialogs |
| Archive | `archive ^3.6.1` | ZIP backup container |
| Hash | `crypto` | SHA-256 checksums |
| IDs | `uuid` | row-level ids where needed |
| Paths | `path`, `path_provider` | runtime paths only |
| Localization | hand-written `AppLocalizations` | no ARB codegen, no `intl` |
| Charts | `CustomPainter` | no chart dependency |

Deliberate omissions: `intl` (hand-rolled `DateFormats`), `fl_chart`
(hand-drawn), `build_runner`/`drift_dev` (explicit SQL DDL + hand-written
`GeneratedDatabase` subclass), Firebase/any cloud SDK.

**Trade-off:** using Drift without generated tables means losing typed query
builders. In exchange the project needs no code generation step, builds with a
plain `flutter pub get`, and the SQL is auditable in one file. Verified against
the drift API: `GeneratedDatabase(QueryExecutor)`, `allTables`,
`allSchemaEntities`, `Variable<T>`.

## 5. Module breakdown

| Module | Screens | Repository |
|---|---|---|
| Onboarding | 3-step setup | `ProfileRepository`, `AccountRepository` |
| Dashboard | KPIs, trend chart, recent, low stock | `DashboardRepository` |
| Parties | list, form, detail, statements | `PartyRepository` |
| Products | list, form, categories, units | `ProductRepository` |
| Inventory | ledger, adjustments, valuation | `InventoryRepository` |
| Sales | list, editor, detail, returns | `SalesRepository` |
| Purchases | list, editor, detail, returns | `PurchasesRepository` |
| Payments | list, record dialog | `PaymentsRepository` |
| Expenses | list, form, attachments | `ExpensesRepository` |
| Accounts | list, transfers, ledger | `AccountRepository` |
| Reports | 9 reports + export | `ReportsRepository` |
| Settings | profile, theme, language, numbering, PIN | `ProfileController` |
| Backup | create/restore/export | `BackupService` |

## 6. Folder structure

See `docs/ARCHITECTURE.md` §2.

## 7. Database design

17 business tables plus infrastructure tables; full column list in
`docs/DATABASE_SCHEMA.md`. Money `INTEGER` minor units, quantities `REAL`,
foreign keys on, stock derived from a movement ledger, balances derived in SQL.

## 8. Entity relationships

Customers → sales → sale items; suppliers → purchases → purchase items;
products → stock movements; documents → returns → return items; accounts →
payments/expenses/transfers (see diagram in DATABASE_SCHEMA.md §2).

## 9. Data flow

1. Screen collects input into a draft object (`SaleDraft`, `PurchaseDraft`,
   `Expense`…).
2. Repository validates, computes totals with `InvoiceCalculator`, and writes
   everything in one transaction.
3. Providers are invalidated/refreshed; the screen reloads its list.
4. Document printing reads the saved row (never the unsaved draft), so a
   printed invoice always matches the database.

## 10. State management

Repositories as `Provider`, profile as `AsyncNotifier`, database revision as a
counter provider. See ARCHITECTURE.md §3.

## 11. Navigation architecture

Single `ShellRoute` with a redirect for onboarding; detail screens are
path-parameterised (`/sales/12`). See ARCHITECTURE.md §4.

## 12. Responsive layout strategy

Four breakpoints, card layout below 900 px, collapsible sidebar on desktop,
`ResponsiveGrid` for KPI tiles. See ARCHITECTURE.md §5.

## 13. Theme architecture

`AppPalette` (light/dark) → `ThemeData` in `AppTheme` → `context.palette`.
Colours used by widgets are always palette tokens. Theme mode is persisted in
`business_profile.theme_mode` and read by `themeModeProvider`; `ThemeMode.system`
follows the OS.

## 14. Branding and logo switching

`BrandMark`/`BrandLogo` choose `symbol_light.png` or `symbol_dark.png` from
`Theme.of(context).brightness`. Because the widget rebuilds on theme change,
switching light/dark/system swaps the mark immediately. Aspect ratio is
preserved (`BoxFit.contain`, explicit height).

## 15. Localization

`AppLocalizations` with two hand-maintained maps (`kEnglish`, `kBangla`, 525
keys each, verified in parity). `t('key')` falls back EN → key. Month/weekday
names and short month lists come from the same class. Locale is persisted and
applied by `MaterialApp.locale`; the PDF builder creates its own
`AppLocalizations` from the profile so documents follow the chosen language.

## 16. Financial calculation architecture

`InvoiceCalculator` is the single implementation used by both the editor UI and
the repositories:

* line: `gross = round(qty × price)`, `net = gross − discount`,
  `tax = round(net × bps / 10000)`, `total = net + tax`, `cost = round(qty × unitCost)`
* document: sums lines, applies document discount **after** tax, clamps at zero
* `dueMinor`, `statusFor`
* integer half-up rounding

## 17. Inventory architecture

`stock_movements` is append-only: opening stock, purchase, sale, adjustment,
purchase return, sale return. Stock is `SUM(quantity)`. Sale and adjustment
paths check availability inside the transaction. Valuation uses
`Σ stock × purchase_price_minor`.

## 18. PDF generation

`DocumentPdfService` builds invoices, purchase bills, party statements and
paginated reports with `pdf`'s `MultiPage`: repeating table headers, page
numbers ("Page x of y"), header/footer, wrapped long descriptions, currency
formatting, bundled Latin/Bengali fonts, light-mode symbol in the header.
Bengali shaping is **not yet visually verified** — see `docs/PDF_EXPORT.md`.

## 19. Import/export

Export: any `ReportTable` to PDF/CSV/XLSX; master-data CSV for products and
customers; the exported rows are the same rows shown on screen. Import: a
tabular reader (`ExportService.pickTabularFile`) exists and is used for
master-data workflows; the guided column-mapping wizard described in the brief
is **not** implemented and is listed as a future extension.

## 20. Backup and restore

ZIP with `manifest.json` (format version, schema version, app version, created
at, SHA-256, size, row counts, business name) and `database.sqlite` produced by
`VACUUM INTO`. Restore validates the ZIP, checksum, schema version and SQLite
header before touching live data, writes a safety copy, then swaps the file and
bumps `databaseRevisionProvider`. See `docs/BACKUP_RESTORE.md`.

## 21. Error handling

`AppException` + `describeError`. See ARCHITECTURE.md §8.

## 22. Security

Local PIN gate (SHA-256 + salt), parameterised SQL, no secrets in source, no
network. **Not** database encryption. See ARCHITECTURE.md §9 and
`docs/BACKUP_RESTORE.md` §7.

## 23. Testing strategy

Unit (money, calculator, date formats), database (schema, CRUD, constraints,
rollback, stock/dues flows), widget (logo switching, table responsive layout),
PDF (valid header, multi-page, both languages), integration (the 14-step flow
including backup/restore). Details and current execution status:
`docs/TESTING.md`.

## 24. Portability

No absolute paths, no machine configuration, lockfile committed, platform
folders generated on the destination machine, build caches ignored. Verified by
`scripts/Verify-Source.ps1`.

## 25. Implementation roadmap

The phased plan and its real status are in `docs/IMPLEMENTATION_ROADMAP.md` and
`docs/DEVELOPMENT_PROGRESS.md`.
