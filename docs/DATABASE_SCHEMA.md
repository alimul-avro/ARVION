# ARVION — Database Schema

SQLite, accessed through Drift. The DDL is hand-written in
`lib/core/database/schema.dart` (no generated table classes, no build step) and
executed by `AppDatabase` (`lib/core/database/app_database.dart`).

* Schema version: `kSchemaVersion = 1`
* All monetary columns are `INTEGER` **minor units** (paisa/cents)
* All timestamps are `INTEGER` milliseconds since epoch (UTC)
* `REAL` is used only for quantities, where fractions are legitimate (1.5 kg)
* Foreign keys are enabled on every connection (`PRAGMA foreign_keys = ON`)

## 1. Tables

### business_profile (single row)

| Column | Type | Notes |
|---|---|---|
| id | INTEGER PK | `CHECK (id = 1)` |
| name, owner_name, address, phone, email, website, tax_id | TEXT | identity |
| logo_path | TEXT | optional local image |
| currency_code, currency_symbol, currency_decimals | TEXT/TEXT/INTEGER | default `BDT`, `৳`, 2 |
| locale, theme_mode | TEXT | `en`/`bn`, `light`/`dark`/`system` |
| invoice_prefix, purchase_prefix, payment_prefix, expense_prefix | TEXT | document numbering |
| invoice_footer, invoice_terms | TEXT | printed on documents |
| setup_complete | INTEGER | 0/1, drives the onboarding redirect |
| pin_hash, pin_salt | TEXT | SHA-256 app-lock gate (not encryption) |
| last_backup_at | INTEGER | shown on the backup screen |
| created_at, updated_at | INTEGER | |

### Parties

`customers` and `suppliers` have the same shape: `id`, `name`, `phone`,
`email`, `address`, `note`, `opening_balance_minor`, `is_active`,
`created_at`, `updated_at`.

### Master data

| Table | Columns |
|---|---|
| categories | id, name UNIQUE, created_at |
| units | id, name UNIQUE, short_name, created_at |
| products | id, name, sku, barcode, category_id → categories, unit_id → units, description, purchase_price_minor, sale_price_minor, opening_stock REAL, min_stock REAL, is_service, image_path, is_active, created_at, updated_at |
| expense_categories | id, name UNIQUE, created_at |

Unique partial index on `products(sku)` where SKU is non-empty.

### Inventory

`stock_movements`: id, product_id → products (CASCADE), quantity REAL (signed),
unit_cost_minor, movement_type (`opening`, `purchase`, `sale`, `adjustment`,
`purchase_return`, `sale_return`), reference_type, reference_id, note,
occurred_at, created_at.

**Current stock is never stored.** It is always
`SUM(stock_movements.quantity)` for the product.

### Sales

`sales`: id, invoice_no UNIQUE, customer_id → customers (RESTRICT),
occurred_at, subtotal_minor, discount_minor, tax_minor, total_minor,
paid_minor, due_minor, cost_minor, status (`unpaid`/`partial`/`paid`), note,
created_at, updated_at.

`sale_items`: id, sale_id → sales (CASCADE), product_id → products (SET NULL),
description, quantity, unit_price_minor, discount_minor, tax_rate_bps,
line_total_minor, unit_cost_minor.

`sales_returns`: id, return_no UNIQUE, sale_id → sales (CASCADE),
customer_id (SET NULL), account_id → accounts (SET NULL), occurred_at,
total_minor, cost_minor, note, created_at.

`sale_return_items`: id, return_id → sales_returns (CASCADE), product_id,
description, quantity, unit_price_minor, unit_cost_minor, line_total_minor.

### Purchases

`purchases`: id, bill_no UNIQUE, supplier_id → suppliers (RESTRICT),
occurred_at, subtotal_minor, discount_minor, tax_minor, total_minor,
paid_minor, due_minor, status, note, created_at, updated_at.

`purchase_items`: id, purchase_id (CASCADE), product_id (SET NULL), description,
quantity, unit_price_minor, discount_minor, tax_rate_bps, line_total_minor.

`purchase_returns`: id, return_no UNIQUE, purchase_id (CASCADE), supplier_id,
account_id, occurred_at, total_minor, note, created_at.

`purchase_return_items`: id, return_id (CASCADE), product_id, description,
quantity, unit_price_minor, line_total_minor.

### Money movement

| Table | Columns |
|---|---|
| accounts | id, name, type (`cash`/`bank`/`mfs`/`other`), account_number, opening_balance_minor, note, is_active, created_at |
| payments | id, party_type CHECK IN ('customer','supplier'), party_id, sale_id (SET NULL), purchase_id (SET NULL), account_id → accounts (RESTRICT), amount_minor, occurred_at, method, reference, note, created_at |
| expenses | id, category_id (SET NULL), account_id (RESTRICT), amount_minor, occurred_at, payee, note, attachment_path, created_at |
| account_transfers | id, from_account_id (RESTRICT), to_account_id (RESTRICT), amount_minor, occurred_at, note, created_at |

### Infrastructure

| Table | Columns |
|---|---|
| document_sequences | doc_type PK, prefix, next_number |
| audit_logs | id, entity_type, entity_id, action, details, created_at |
| app_settings | key PK, value |

## 2. Relationships

```
customers 1─n sales 1─n sale_items
suppliers 1─n purchases 1─n purchase_items
products  1─n stock_movements
sales     1─n sales_returns 1─n sale_return_items
purchases 1─n purchase_returns 1─n purchase_return_items
accounts  1─n payments / expenses / transfers
sales     1─n payments (optional allocation)
purchases 1─n payments (optional allocation)
```

Delete behaviour is deliberate: party rows referenced by a sale/purchase use
`ON DELETE RESTRICT` (a customer with invoices cannot be deleted), child items
cascade with their document, and `product_id` becomes NULL so historical
documents keep their description and price.

## 3. Derived values (never stored twice)

| Value | Expression |
|---|---|
| Product stock | `SUM(stock_movements.quantity)` |
| Party balance | `opening_balance + SUM(documents.due_minor) − SUM(returns.total_minor) − SUM(unallocated payments)` |
| Account balance | `opening + customer payments + purchase returns + transfers in − supplier payments − expenses − sales returns − transfers out` |
| Profit | `(subtotal − discount) − cost_minor` per sale |
| Stock valuation | `Σ stock × purchase_price_minor` |
| Invoice status | `paid = 0 → unpaid`, `paid ≥ total → paid`, else `partial` |

## 4. Indexes

`idx_products_category`, `idx_products_name`, unique `idx_products_sku`,
`idx_stock_product(product_id, occurred_at)`,
`idx_stock_reference(reference_type, reference_id)`,
`idx_sales_customer`, purchase/payment/expense date and party indexes (see
`schema.dart`).

## 5. Seeds

`kSeedStatements` inserts default units (pcs, kg, ltr, box, dozen), default
categories (General, Grocery, Electronics, Stationery), default document
sequences (`INV-`, `PUR-`, `PAY-`, `EXP-`, plus return sequences) and the
`app_settings` defaults.

## 6. Migrations

`kMigrations` is a `Map<int, List<String>>`; `AppDatabase` runs every step
between `from + 1` and `to` inside the migration hook. Version 1 is the initial
schema. Additive steps only for future versions; financial rows are never
rewritten or deleted by a migration.

## 7. Financial integrity rules

1. Money is integer minor units end to end; the only `double` is quantity.
2. Document creation, stock posting, payment posting and audit logging happen in
   one SQLite transaction (Drift `transaction`), so a failure rolls back all of
   them (`test/database/database_test.dart` asserts this).
3. Finalized documents are not hard-deleted silently — the UI requires an
   explicit confirmation and the repository reverses stock and payments in a
   transaction, writing an audit row.
4. A payment cannot exceed the document's outstanding amount
   (`SalesRepository.addPayment`, `PurchasesRepository.addPayment`).
5. Stock cannot go negative through a sale or a manual adjustment.
6. Returned quantities cannot exceed the invoiced quantity.
7. Document numbers are reserved inside the same transaction that creates the
   document, so numbers are unique and gap-free.
