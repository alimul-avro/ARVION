# ARVION — Main PC Automated Test Report

Stage 4, Phase 6 automated test execution on Windows 11 Pro (`windows-x64`)
using Flutter `3.50.0` / Dart `3.14.0` with native SQLite3 (`sqlite3_flutter_libs`)
and bundled Noto / Noto Bengali fonts.

---

## 1. Summary

| Suite | File(s) | Executed | Passed | Failed | Skipped |
|---|---|---|---|---|---|
| Unit — Money | `test/unit/money_test.dart` | 9 | **9** | 0 | 0 |
| Unit — Invoice Calculator | `test/unit/invoice_calculator_test.dart` | 11 | **11** | 0 | 0 |
| Database — Schema & CRUD | `test/database/database_test.dart` | 7 | **7** | 0 | 0 |
| Database — Sales & Purchase Flows | `test/database/sales_flow_test.dart` | 5 | **5** | 0 | 0 |
| Database — Workflows C/D/E & Persistence | `test/database/workflows_test.dart` | 2 | **2** | 0 | 0 |
| PDF — Invoices & Bills (EN / BN / Multi-page) | `test/pdf/document_pdf_test.dart` | 5 | **5** | 0 | 0 |
| Widget — Branding, Theme Switch, Tables | `test/widget/branding_test.dart` | 5 | **5** | 0 | 0 |
| Widget — Full App Desktop/Mobile Smoke | `test/widget/app_smoke_test.dart` | 2 | **2** | 0 | 0 |
| Integration — 14-Step Acceptance Flow (Windows) | `integration_test/business_flow_test.dart` | 1 | **1** | 0 | 0 |
| **Total** | **9 test files** | **47** | **47** | **0** | **0** |

Zero tests were skipped (SQLite initialized natively for every database and
integration test).

---

## 2. Defects Discovered and Fixed at Their Source

Tests were never weakened or bypassed; every failure uncovered a genuine defect:

1. **Missing default product category seeds (`lib/core/database/schema.dart`):**
   * *Caught by:* `test/database/database_test.dart` (`creates every table and seeds master data`).
   * *Root cause:* `kSeedStatements` seeded `units`, `expense_categories`, and `document_sequences`, but omitted the 4 default `categories` documented in `docs/DATABASE_SCHEMA.md` §5 (`General`, `Grocery`, `Electronics`, `Stationery`).
   * *Fix:* Added the 4 `INSERT OR IGNORE INTO categories` statements to `kSeedStatements`.

2. **Walk-in return foreign key violation (`lib/features/sales/sales_repository.dart` & `lib/features/purchases/purchases_repository.dart`):**
   * *Caught by:* `test/database/sales_flow_test.dart` (`a partial return puts stock back`).
   * *Root cause:* `sale.intOf('customer_id')` coerced `NULL` (`customer_id` on walk-in sales) to `0`, triggering `SqliteException(787): FOREIGN KEY constraint failed`. Identical bug existed in `PurchasesRepository.createReturn` for `supplier_id`.
   * *Fix:* Changed both repositories to use `intOrNull('customer_id')` and `intOrNull('supplier_id')`.

3. **Unclosed SQLite session handle in integration tear-down (`integration_test/business_flow_test.dart`):**
   * *Caught by:* Windows integration run (`PathAccessException: errno = 32` when deleting temp directory).
   * *Root cause:* `backup.restore()` reopened `session.database` against a file in the temp folder, and `addTearDown` attempted `root.deleteSync(recursive: true)` before calling `await session.close()`.
   * *Fix:* Registered `addTearDown` after creating `session` and awaited `session.close()` prior to deleting the temporary folder.

4. **Mobile dashboard period-selector horizontal overflow (`lib/features/dashboard/dashboard_screen.dart`):**
   * *Caught by:* `test/widget/app_smoke_test.dart` (`ArvionApp renders mobile dashboard at 390x844 without overflows` — `RenderFlex overflowed by 57 pixels on the right`).
   * *Root cause:* `_PeriodSelector` placed three period chips inside a non-scrollable `Row` wider than a 390 px phone viewport.
   * *Fix:* Wrapped `_PeriodSelector`'s `Row` in a horizontal `SingleChildScrollView`.

5. **Mobile bottom navigation 5th tab routing (`lib/app/app_shell.dart`):**
   * *Caught during:* Mobile shell layout audit alongside `app_smoke_test.dart`.
   * *Root cause:* The 5th tab (`Icons.more_horiz_rounded`) routed to `/settings` instead of `/more`, making `MoreScreen` (Customers, Suppliers, Products, Purchases, Invoices, Payments, Expenses, Accounts, Backup) unreachable from Android bottom navigation.
   * *Fix:* Pointed tab 5 to `labelKey: 'app.more', path: '/more'` and updated `_index` to highlight tab 4 on secondary routes.

---

## 3. Coverage Matrix Against Stage 4 Phase 6 & Phase 13 Requirements

| Area | Verified By | Status |
|---|---|---|
| Customer / Supplier / Product CRUD & unique SKU | `database_test.dart`, `business_flow_test.dart` | **Passed** |
| Inventory movement ledger & oversell guard | `database_test.dart`, `sales_flow_test.dart` | **Passed** |
| Sale with line discount, tax, doc discount, partial payment, overpayment guard | `invoice_calculator_test.dart`, `sales_flow_test.dart`, `workflows_test.dart` | **Passed** |
| Sales return & purchase workflow | `sales_flow_test.dart`, `business_flow_test.dart` | **Passed** |
| Expense recording, account balances, transfer & insufficient-funds guard | `workflows_test.dart` | **Passed** |
| Transactions, FK enforcement, rollback atomicity | `database_test.dart` | **Passed** |
| Light / Dark / System theme persistence & live logo switching | `branding_test.dart`, `workflows_test.dart`, `app_smoke_test.dart` | **Passed** |
| Reports + PDF / CSV / XLSX exported value verification | `workflows_test.dart`, `document_pdf_test.dart` | **Passed** |
| Bengali PDF generation & visual inspection | `document_pdf_test.dart` + Stage 4 visual inspection | **Generated (shaping caveat documented in `docs/PDF_EXPORT.md` §5)** |
| Backup create, SHA-256 verification, safety copy & restore roundtrip | `integration_test/business_flow_test.dart` (Windows) | **Passed** |
| Responsive desktop (1440×900, 1280×800) & mobile (390×844, 360×800) UI | `branding_test.dart`, `app_smoke_test.dart` | **Passed** |

---

## 4. Commands Executed

```powershell
flutter test -r expanded
flutter test integration_test/business_flow_test.dart -d windows -r expanded
```
