# ARVION — Testing

## 1. Status on the authoring PC

The PC where this project was written has **no Flutter or Dart SDK**
(`flutter`, `dart`, `java` are all absent; only PowerShell 5.1 is available).
Consequences, stated plainly:

* `flutter analyze` — **not run**
* `dart format` — **not run**
* `flutter test` (unit, database, widget, PDF) — **not run**
* `flutter test integration_test` — **not run**
* `flutter build windows` / `flutter build apk` — **not run**
* `pubspec.lock` — **not generated**

No result in this document should be read as a pass. The tests below are written
and ready to run; §7 lists what has been checked *without* a Dart toolchain
(file presence, translation key parity, asset validity, SQL/placeholders review).

## 2. Test inventory

| File | Type | Covers |
|---|---|---|
| `test/unit/money_test.dart` | unit | parsing, grouping, rounding to minor units, negatives, round-trip |
| `test/unit/invoice_calculator_test.dart` | unit | line gross/net/tax, fractional qty, line and document discounts, zero-clamp, cost/profit, due, status |
| `test/database/database_test.dart` | database | table creation, seeds, profile upsert, FK enforcement, unique SKU, transaction rollback, CRUD, stock ledger |
| `test/database/sales_flow_test.dart` | database | sale reduces stock + payment + due, oversell rejected atomically, partial return restores stock, purchase increases stock and payable, on-account payment reduces balance |
| `test/widget/branding_test.dart` | widget | light/dark logo asset selection, live switching, table card layout at 360 px, table header at 1280 px |
| `test/pdf/document_pdf_test.dart` | PDF | English invoice, Bengali invoice, long description, multi-page (40 lines), purchase bill, valid `%PDF` header |
| `integration_test/business_flow_test.dart` | integration | the 14-step acceptance flow, including backup create/inspect/restore and post-restore verification |

Database and PDF tests need SQLite and the bundled fonts. Database tests check
SQLite availability in `setUpAll` and call `markTestSkipped` when the host has no
`sqlite3` library, so a "skipped" result is never a pass.

## 3. How to run

```powershell
cd <project folder>
.\scripts\Check-Environment.ps1
.\scripts\Get-Dependencies.ps1
.\scripts\Analyze-Project.ps1
.\scripts\Run-Tests.ps1
.\scripts\Run-Tests.ps1 -Integration
.\scripts\Run-Tests.ps1 -File test/unit/money_test.dart   # single file
.\scripts\Run-Tests.ps1 -Coverage
```

## 4. Manual acceptance checklist (14 steps from the brief)

Run the app on Windows after the first successful build:

1. Complete onboarding (business name, currency, language, theme) — two
   accounts are created.
2. Create a customer. 3. Create a supplier. 4. Create a product with opening
stock.
5. Record a purchase — stock increases by the purchased quantity.
6. Create a sale — stock decreases.
7. Record a partial payment on the invoice — due drops, status becomes
   *partial*, then *paid*.
8. Check the customer's outstanding balance and statement.
9. Print/export the invoice PDF (English, then Bangla).
10. Open Reports → Sales for this month; export CSV and XLSX and compare rows
    with the screen.
11. Create a backup to a chosen folder.
12. Add a record, then restore the backup — the added record disappears and the
    earlier data is intact.
13. Switch theme Light → Dark → System; confirm the logo swaps instantly and the
    choice survives a restart.
14. Switch language to Bangla; confirm navigation, tables, dialogs and a
    generated invoice are in Bangla.

## 5. Financial cases that must be verified on first run

| Case | Expected |
|---|---|
| Sale with line discount + tax | tax on the discounted line base |
| Sale with document discount | applied after tax, total never negative |
| Payment larger than the due | rejected with a translated error |
| Sale of more stock than available | rejected, no sale row, no stock movement |
| Return of more than invoiced | rejected |
| Adjustment that would make stock negative | rejected |
| Transfer larger than the account balance | rejected (`insufficientFunds`) |
| Deleting a payment allocated to an invoice | invoice paid/due/status rewind |
| Deleting a product used on a document | rejected (`hasTransactions`) |

## 6. What cannot be automated here

* Bengali glyph shaping in PDF (needs a rendered PDF and human eyes).
* Windows/Android print dialogs.
* File-picker save/open behaviour.
* Visual fidelity to the sheets.

## 7. Checks actually performed on this PC (no Dart toolchain)

| Check | Method | Result |
|---|---|---|
| Brand assets exist and are valid PNG | file inspection + visual review of extracted assets | pass |
| Font files are valid TrueType | magic bytes `00 01 00 00` | pass |
| Translation keys used in code exist in both EN and BN | `tools/check-keys.ps1` | pass: 525 keys each, parity, only dynamic template keys unresolved |
| No drive letters / user paths / generated folders in source or docs | `scripts/Verify-Source.ps1` | **pass** (exit 0) |
| Every relative import resolves to a file | `tools/check-imports.ps1` | **pass**: 523 imports checked |
| Braces/parens/brackets balance in every Dart file (string- and comment-aware) | `tools/check-syntax.ps1` | **pass**: 86 files scanned |
| Placeholder/variable counts in hand-written SQL | manual review of the repositories | reviewed by hand, not executed |

These PowerShell checks cannot detect type errors, missing members or wrong
argument names — only `flutter analyze` can. Treat them as a smoke test, not as
a substitute for compilation.

Everything else in this document is a plan, not a result.
