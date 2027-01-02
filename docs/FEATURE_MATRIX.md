# ARVION — Feature Matrix

Status legend: **Implemented** = code exists and is wired to the UI/DB ·
**Partial** = some of the briefed behaviour is missing · **Not implemented** =
explicitly out of scope for this stage (tracked for later) ·
**Unverified** = implemented but not executed on this machine (no Flutter SDK
here — see `docs/TESTING.md`).

| # | Feature | Status | Where |
|---|---|---|---|
| 1 | Onboarding: business name, contact, currency, language, theme, opening accounts | Implemented, unverified | `features/onboarding/` |
| 2 | Business logo upload during onboarding | Not implemented (no image picker) | — |
| 3 | Dashboard KPIs from real records | Implemented, unverified | `features/dashboard/` |
| 4 | Sales trend chart (custom painter) | Implemented, unverified | `dashboard/widgets/sales_trend_chart.dart` |
| 5 | Recent transactions + low-stock alerts | Implemented, unverified | dashboard screen |
| 6 | Dashboard date filters | Partial (period chips on reports; dashboard uses fixed today/month windows) | dashboard + reports |
| 7 | Customers: create/edit/list/search | Implemented, unverified | `features/parties/`, `customers/` |
| 8 | Customer detail: balances, purchase history, payments, statement PDF | Implemented, unverified | `party_detail_screen.dart` |
| 9 | Suppliers: same set | Implemented, unverified | `suppliers/`, `party_detail_screen.dart` |
| 10 | Products: SKU, barcode, category, unit, prices, opening/min stock, service flag | Implemented, unverified | `features/products/` |
| 11 | Product images | Partial (DB field + model only; no picker) | `product.dart` |
| 12 | Categories & units management | Implemented (add/rename/delete in a master-data dialog) | `products/master_data_dialog.dart` |
| 13 | Inventory ledger (all movement types) | Implemented, unverified | `features/inventory/` |
| 14 | Manual stock in/out/adjustment with reason | Implemented (signed quantity) | `stock_adjust_dialog.dart` |
| 15 | Low-stock list and valuation | Implemented | inventory screen |
| 16 | Sales: invoice, customer, items, discount, tax, full/partial payment | Implemented, unverified | `features/sales/` |
| 17 | Sales returns (partial quantities, stock back, optional refund account) | Implemented | `sales_repository.createReturn` + detail screen |
| 18 | Sales history, search, status | Implemented | `sales_screen.dart` |
| 19 | Purchases: bill, supplier, items, discount, tax, payment | Implemented, unverified | `features/purchases/` |
| 20 | Purchase returns | Implemented | `purchases_repository.createReturn` + detail |
| 21 | Invoices register with print/PDF per row | Implemented | `features/invoices/` |
| 22 | Quotations | Not implemented | — |
| 23 | Receipts (standalone) | Partial (payment rows print via PDF service; no separate receipt screen) | `document_pdf_service.dart` |
| 24 | Customer/supplier statements | Implemented (PDF + on-screen ledger) | `party_repository`, PDF service |
| 25 | Expenses: category, account, payee, note, attachment, edit, delete | Implemented, unverified | `features/expenses/` |
| 26 | Payments: customer/supplier, partial, advance (on-account), allocation, delete with rewind | Implemented, unverified | `features/payments/` |
| 27 | Payment receipts as documents | Partial (no dedicated receipt PDF layout per payment) | — |
| 28 | Accounts: cash/bank/MFS/other, opening balance, balances | Implemented | `features/accounts/` |
| 29 | Account transfers | Implemented | `account_repository.transfer` + dialog |
| 30 | Account ledger / cash flow | Implemented (ledger dialog; cash-flow report) | accounts + reports |
| 31 | Reports: sales, purchases, expenses, profit, dues, inventory, payments, cash flow, product performance | Implemented, unverified | `features/reports/` |
| 32 | Report export PDF / CSV / XLSX of the filtered rows | Implemented | `ExportService` |
| 33 | Print preview / printing | Implemented via `printing` plugin (desktop + Android print dialog) | `DocumentActions` |
| 34 | Backup: portable ZIP + manifest + checksum, user-chosen location | Implemented, unverified | `BackupService` |
| 35 | Restore: validation, preview, safety copy, verification | Implemented, unverified | `BackupService`, backup screen |
| 36 | Master-data CSV export (products, customers) | Implemented | `BackupService.exportMasterData` |
| 37 | Guided CSV/XLSX import with column mapping, duplicate detection, transactional save | Not implemented (reader helper exists only) | `ExportService.pickTabularFile` |
| 38 | Settings: profile, appearance, language, currency, decimals, numbering, footer/terms | Implemented | `features/settings/` |
| 39 | Theme light/dark/system, persisted, instant | Implemented, unverified | `providers.dart`, `app_theme.dart` |
| 40 | Automatic logo switching | Implemented, unverified | `brand_logo.dart` |
| 41 | English + Bangla UI (525 keys, parity checked) | Implemented, unverified | `localization/` |
| 42 | Bangla PDF output | Implemented, unverified (shaping not visually checked) | `document_pdf_service.dart` |
| 43 | App lock (PIN, SHA-256 + salt) | Implemented, unverified; documented as *not* encryption | `lock_screen.dart`, `ProfileController` |
| 44 | Audit trail on financial mutations | Implemented | `AppDatabase.log` + repositories |
| 45 | Role/permission architecture | Not implemented (single local user; documented) | — |
| 46 | Multi-device sync | Implemented on the local network, encrypted, off by default. No cloud by design | `lib/core/local_sync/`, `lib/core/database/arvion_sync.dart` |
| 47 | Android launcher icon from the approved tile | Partial (PNG assets extracted; no icon-generation config committed) | `assets/icons/` |
| 48 | Automated tests | Written (unit, database, widget, PDF, integration); **not executed here** | `test/`, `integration_test/` |

## What "unverified" means

This machine has no Flutter or Dart SDK, so nothing in this project has been
compiled, analyzed or executed. "Implemented, unverified" means the source is
complete and wired, but `flutter analyze`/`flutter test` have not run. The first
run on the destination PC must be `scripts\Analyze-Project.ps1` followed by
`scripts\Run-Tests.ps1`; see `docs/TESTING.md`.
