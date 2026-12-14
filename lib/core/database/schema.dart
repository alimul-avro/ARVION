/// The complete ARVION SQLite schema.
///
/// The schema is authored explicitly (instead of generated) so that it can be
/// reviewed, diffed and migrated by hand, and so the project has **no code
/// generation step** - a clean `flutter pub get` + `flutter run` is enough.
/// Drift is used as the typed executor, connection manager and transaction
/// manager on top of this schema.
///
/// Conventions:
///  * all money columns are `*_minor` INTEGER columns (minor units);
///  * all timestamps are INTEGER epoch milliseconds (UTC);
///  * quantities are REAL to allow fractional units (kg, litre);
///  * booleans are INTEGER 0/1;
///  * deleted financial records are never hard-deleted by the UI; transactions
///    are reversed instead (see docs/DATABASE_SCHEMA.md).
library;

/// Bump together with [_migrations] when the schema changes.
const int kSchemaVersion = 1;

const List<String> kSchemaStatements = <String>[
  '''
  CREATE TABLE IF NOT EXISTS business_profile (
    id INTEGER NOT NULL PRIMARY KEY CHECK (id = 1),
    name TEXT NOT NULL,
    owner_name TEXT,
    address TEXT,
    phone TEXT,
    email TEXT,
    website TEXT,
    tax_id TEXT,
    logo_path TEXT,
    currency_code TEXT NOT NULL DEFAULT 'BDT',
    currency_symbol TEXT NOT NULL DEFAULT '৳',
    currency_decimals INTEGER NOT NULL DEFAULT 2,
    locale TEXT NOT NULL DEFAULT 'en',
    theme_mode TEXT NOT NULL DEFAULT 'system',
    invoice_prefix TEXT NOT NULL DEFAULT 'INV-',
    purchase_prefix TEXT NOT NULL DEFAULT 'PUR-',
    payment_prefix TEXT NOT NULL DEFAULT 'PAY-',
    expense_prefix TEXT NOT NULL DEFAULT 'EXP-',
    invoice_footer TEXT,
    invoice_terms TEXT,
    setup_complete INTEGER NOT NULL DEFAULT 0,
    pin_hash TEXT,
    pin_salt TEXT,
    last_backup_at INTEGER,
    created_at INTEGER NOT NULL,
    updated_at INTEGER NOT NULL
  )
  ''',
  '''
  CREATE TABLE IF NOT EXISTS app_settings (
    key TEXT NOT NULL PRIMARY KEY,
    value TEXT NOT NULL
  )
  ''',
  '''
  CREATE TABLE IF NOT EXISTS document_sequences (
    doc_type TEXT NOT NULL PRIMARY KEY,
    prefix TEXT NOT NULL,
    next_number INTEGER NOT NULL DEFAULT 1
  )
  ''',
  '''
  CREATE TABLE IF NOT EXISTS accounts (
    id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL,
    type TEXT NOT NULL DEFAULT 'cash',
    account_number TEXT,
    opening_balance_minor INTEGER NOT NULL DEFAULT 0,
    note TEXT,
    is_active INTEGER NOT NULL DEFAULT 1,
    created_at INTEGER NOT NULL
  )
  ''',
  '''
  CREATE TABLE IF NOT EXISTS customers (
    id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL,
    phone TEXT,
    email TEXT,
    address TEXT,
    note TEXT,
    opening_balance_minor INTEGER NOT NULL DEFAULT 0,
    is_active INTEGER NOT NULL DEFAULT 1,
    created_at INTEGER NOT NULL,
    updated_at INTEGER NOT NULL
  )
  ''',
  '''
  CREATE TABLE IF NOT EXISTS suppliers (
    id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL,
    phone TEXT,
    email TEXT,
    address TEXT,
    note TEXT,
    opening_balance_minor INTEGER NOT NULL DEFAULT 0,
    is_active INTEGER NOT NULL DEFAULT 1,
    created_at INTEGER NOT NULL,
    updated_at INTEGER NOT NULL
  )
  ''',
  '''
  CREATE TABLE IF NOT EXISTS categories (
    id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL UNIQUE,
    created_at INTEGER NOT NULL
  )
  ''',
  '''
  CREATE TABLE IF NOT EXISTS units (
    id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL UNIQUE,
    short_name TEXT NOT NULL,
    created_at INTEGER NOT NULL
  )
  ''',
  '''
  CREATE TABLE IF NOT EXISTS products (
    id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL,
    sku TEXT,
    barcode TEXT,
    category_id INTEGER REFERENCES categories(id) ON DELETE SET NULL,
    unit_id INTEGER REFERENCES units(id) ON DELETE SET NULL,
    description TEXT,
    purchase_price_minor INTEGER NOT NULL DEFAULT 0,
    sale_price_minor INTEGER NOT NULL DEFAULT 0,
    opening_stock REAL NOT NULL DEFAULT 0,
    min_stock REAL NOT NULL DEFAULT 0,
    is_service INTEGER NOT NULL DEFAULT 0,
    image_path TEXT,
    is_active INTEGER NOT NULL DEFAULT 1,
    created_at INTEGER NOT NULL,
    updated_at INTEGER NOT NULL
  )
  ''',
  '''
  CREATE TABLE IF NOT EXISTS stock_movements (
    id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    product_id INTEGER NOT NULL REFERENCES products(id) ON DELETE CASCADE,
    quantity REAL NOT NULL,
    unit_cost_minor INTEGER NOT NULL DEFAULT 0,
    movement_type TEXT NOT NULL,
    reference_type TEXT,
    reference_id INTEGER,
    note TEXT,
    occurred_at INTEGER NOT NULL,
    created_at INTEGER NOT NULL
  )
  ''',
  '''
  CREATE TABLE IF NOT EXISTS sales (
    id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    invoice_no TEXT NOT NULL UNIQUE,
    customer_id INTEGER REFERENCES customers(id) ON DELETE RESTRICT,
    occurred_at INTEGER NOT NULL,
    subtotal_minor INTEGER NOT NULL DEFAULT 0,
    discount_minor INTEGER NOT NULL DEFAULT 0,
    tax_minor INTEGER NOT NULL DEFAULT 0,
    total_minor INTEGER NOT NULL DEFAULT 0,
    paid_minor INTEGER NOT NULL DEFAULT 0,
    due_minor INTEGER NOT NULL DEFAULT 0,
    cost_minor INTEGER NOT NULL DEFAULT 0,
    status TEXT NOT NULL DEFAULT 'unpaid',
    note TEXT,
    created_at INTEGER NOT NULL,
    updated_at INTEGER NOT NULL
  )
  ''',
  '''
  CREATE TABLE IF NOT EXISTS sale_items (
    id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    sale_id INTEGER NOT NULL REFERENCES sales(id) ON DELETE CASCADE,
    product_id INTEGER REFERENCES products(id) ON DELETE SET NULL,
    description TEXT NOT NULL,
    quantity REAL NOT NULL,
    unit_price_minor INTEGER NOT NULL DEFAULT 0,
    discount_minor INTEGER NOT NULL DEFAULT 0,
    tax_rate_bps INTEGER NOT NULL DEFAULT 0,
    line_total_minor INTEGER NOT NULL DEFAULT 0,
    unit_cost_minor INTEGER NOT NULL DEFAULT 0
  )
  ''',
  '''
  CREATE TABLE IF NOT EXISTS purchases (
    id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    bill_no TEXT NOT NULL UNIQUE,
    supplier_id INTEGER REFERENCES suppliers(id) ON DELETE RESTRICT,
    occurred_at INTEGER NOT NULL,
    subtotal_minor INTEGER NOT NULL DEFAULT 0,
    discount_minor INTEGER NOT NULL DEFAULT 0,
    tax_minor INTEGER NOT NULL DEFAULT 0,
    total_minor INTEGER NOT NULL DEFAULT 0,
    paid_minor INTEGER NOT NULL DEFAULT 0,
    due_minor INTEGER NOT NULL DEFAULT 0,
    status TEXT NOT NULL DEFAULT 'unpaid',
    note TEXT,
    created_at INTEGER NOT NULL,
    updated_at INTEGER NOT NULL
  )
  ''',
  '''
  CREATE TABLE IF NOT EXISTS purchase_items (
    id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    purchase_id INTEGER NOT NULL REFERENCES purchases(id) ON DELETE CASCADE,
    product_id INTEGER REFERENCES products(id) ON DELETE SET NULL,
    description TEXT NOT NULL,
    quantity REAL NOT NULL,
    unit_price_minor INTEGER NOT NULL DEFAULT 0,
    discount_minor INTEGER NOT NULL DEFAULT 0,
    tax_rate_bps INTEGER NOT NULL DEFAULT 0,
    line_total_minor INTEGER NOT NULL DEFAULT 0
  )
  ''',
  '''
  CREATE TABLE IF NOT EXISTS payments (
    id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    party_type TEXT NOT NULL CHECK (party_type IN ('customer', 'supplier')),
    party_id INTEGER NOT NULL,
    sale_id INTEGER REFERENCES sales(id) ON DELETE SET NULL,
    purchase_id INTEGER REFERENCES purchases(id) ON DELETE SET NULL,
    account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE RESTRICT,
    amount_minor INTEGER NOT NULL,
    occurred_at INTEGER NOT NULL,
    method TEXT,
    reference TEXT,
    note TEXT,
    created_at INTEGER NOT NULL
  )
  ''',
  '''
  CREATE TABLE IF NOT EXISTS sales_returns (
    id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    return_no TEXT NOT NULL UNIQUE,
    sale_id INTEGER NOT NULL REFERENCES sales(id) ON DELETE CASCADE,
    customer_id INTEGER REFERENCES customers(id) ON DELETE SET NULL,
    account_id INTEGER REFERENCES accounts(id) ON DELETE SET NULL,
    occurred_at INTEGER NOT NULL,
    total_minor INTEGER NOT NULL DEFAULT 0,
    cost_minor INTEGER NOT NULL DEFAULT 0,
    note TEXT,
    created_at INTEGER NOT NULL
  )
  ''',
  '''
  CREATE TABLE IF NOT EXISTS sale_return_items (
    id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    return_id INTEGER NOT NULL REFERENCES sales_returns(id) ON DELETE CASCADE,
    product_id INTEGER REFERENCES products(id) ON DELETE SET NULL,
    description TEXT NOT NULL,
    quantity REAL NOT NULL,
    unit_price_minor INTEGER NOT NULL DEFAULT 0,
    unit_cost_minor INTEGER NOT NULL DEFAULT 0,
    line_total_minor INTEGER NOT NULL DEFAULT 0
  )
  ''',
  '''
  CREATE TABLE IF NOT EXISTS purchase_returns (
    id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    return_no TEXT NOT NULL UNIQUE,
    purchase_id INTEGER NOT NULL REFERENCES purchases(id) ON DELETE CASCADE,
    supplier_id INTEGER REFERENCES suppliers(id) ON DELETE SET NULL,
    account_id INTEGER REFERENCES accounts(id) ON DELETE SET NULL,
    occurred_at INTEGER NOT NULL,
    total_minor INTEGER NOT NULL DEFAULT 0,
    note TEXT,
    created_at INTEGER NOT NULL
  )
  ''',
  '''
  CREATE TABLE IF NOT EXISTS purchase_return_items (
    id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    return_id INTEGER NOT NULL REFERENCES purchase_returns(id) ON DELETE CASCADE,
    product_id INTEGER REFERENCES products(id) ON DELETE SET NULL,
    description TEXT NOT NULL,
    quantity REAL NOT NULL,
    unit_price_minor INTEGER NOT NULL DEFAULT 0,
    line_total_minor INTEGER NOT NULL DEFAULT 0
  )
  ''',
  '''
  CREATE TABLE IF NOT EXISTS expense_categories (
    id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL UNIQUE,
    created_at INTEGER NOT NULL
  )
  ''',
  '''
  CREATE TABLE IF NOT EXISTS expenses (
    id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    category_id INTEGER REFERENCES expense_categories(id) ON DELETE SET NULL,
    account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE RESTRICT,
    amount_minor INTEGER NOT NULL,
    occurred_at INTEGER NOT NULL,
    payee TEXT,
    note TEXT,
    attachment_path TEXT,
    created_at INTEGER NOT NULL
  )
  ''',
  '''
  CREATE TABLE IF NOT EXISTS account_transfers (
    id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    from_account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE RESTRICT,
    to_account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE RESTRICT,
    amount_minor INTEGER NOT NULL,
    occurred_at INTEGER NOT NULL,
    note TEXT,
    created_at INTEGER NOT NULL
  )
  ''',
  '''
  CREATE TABLE IF NOT EXISTS audit_logs (
    id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    entity_type TEXT NOT NULL,
    entity_id INTEGER,
    action TEXT NOT NULL,
    details TEXT,
    created_at INTEGER NOT NULL
  )
  ''',

  // Indexes (foreign keys and hot lookups)
  'CREATE INDEX IF NOT EXISTS idx_products_category ON products(category_id)',
  'CREATE INDEX IF NOT EXISTS idx_products_name ON products(name)',
  'CREATE UNIQUE INDEX IF NOT EXISTS idx_products_sku ON products(sku) WHERE sku IS NOT NULL AND sku <> \'\'',
  'CREATE INDEX IF NOT EXISTS idx_stock_product ON stock_movements(product_id, occurred_at)',
  'CREATE INDEX IF NOT EXISTS idx_stock_reference ON stock_movements(reference_type, reference_id)',
  'CREATE INDEX IF NOT EXISTS idx_sales_customer ON sales(customer_id)',
  'CREATE INDEX IF NOT EXISTS idx_sales_date ON sales(occurred_at)',
  'CREATE INDEX IF NOT EXISTS idx_sale_items_sale ON sale_items(sale_id)',
  'CREATE INDEX IF NOT EXISTS idx_sale_items_product ON sale_items(product_id)',
  'CREATE INDEX IF NOT EXISTS idx_purchases_supplier ON purchases(supplier_id)',
  'CREATE INDEX IF NOT EXISTS idx_purchases_date ON purchases(occurred_at)',
  'CREATE INDEX IF NOT EXISTS idx_purchase_items_purchase ON purchase_items(purchase_id)',
  'CREATE INDEX IF NOT EXISTS idx_payments_party ON payments(party_type, party_id)',
  'CREATE INDEX IF NOT EXISTS idx_payments_date ON payments(occurred_at)',
  'CREATE INDEX IF NOT EXISTS idx_payments_account ON payments(account_id)',
  'CREATE INDEX IF NOT EXISTS idx_payments_sale ON payments(sale_id)',
  'CREATE INDEX IF NOT EXISTS idx_payments_purchase ON payments(purchase_id)',
  'CREATE INDEX IF NOT EXISTS idx_expenses_date ON expenses(occurred_at)',
  'CREATE INDEX IF NOT EXISTS idx_expenses_account ON expenses(account_id)',
  'CREATE INDEX IF NOT EXISTS idx_sale_returns_sale ON sales_returns(sale_id)',
  'CREATE INDEX IF NOT EXISTS idx_purchase_returns_purchase ON purchase_returns(purchase_id)',
  'CREATE INDEX IF NOT EXISTS idx_transfers_date ON account_transfers(occurred_at)',
  'CREATE INDEX IF NOT EXISTS idx_audit_entity ON audit_logs(entity_type, entity_id)',
];

/// Forward migrations, applied when `PRAGMA user_version` is behind
/// [kSchemaVersion]. Key = the version being migrated *to*.
///
/// v1 is created directly from [kSchemaStatements]; the map is empty because no
/// previous released version exists yet.
const Map<int, List<String>> kMigrations = <int, List<String>>{};

/// Master data inserted for a brand-new database. Business-specific records
/// (accounts, profile) are created by the onboarding flow.
const List<String> kSeedStatements = <String>[
  "INSERT OR IGNORE INTO units (name, short_name, created_at) VALUES ('Piece', 'pcs', 0)",
  "INSERT OR IGNORE INTO units (name, short_name, created_at) VALUES ('Kilogram', 'kg', 0)",
  "INSERT OR IGNORE INTO units (name, short_name, created_at) VALUES ('Litre', 'L', 0)",
  "INSERT OR IGNORE INTO units (name, short_name, created_at) VALUES ('Box', 'box', 0)",
  "INSERT OR IGNORE INTO units (name, short_name, created_at) VALUES ('Dozen', 'dz', 0)",
  "INSERT OR IGNORE INTO units (name, short_name, created_at) VALUES ('Hour', 'hr', 0)",
  "INSERT OR IGNORE INTO categories (name, created_at) VALUES ('General', 0)",
  "INSERT OR IGNORE INTO categories (name, created_at) VALUES ('Grocery', 0)",
  "INSERT OR IGNORE INTO categories (name, created_at) VALUES ('Electronics', 0)",
  "INSERT OR IGNORE INTO categories (name, created_at) VALUES ('Stationery', 0)",
  "INSERT OR IGNORE INTO expense_categories (name, created_at) VALUES ('Rent', 0)",
  "INSERT OR IGNORE INTO expense_categories (name, created_at) VALUES ('Utilities', 0)",
  "INSERT OR IGNORE INTO expense_categories (name, created_at) VALUES ('Salaries', 0)",
  "INSERT OR IGNORE INTO expense_categories (name, created_at) VALUES ('Transport', 0)",
  "INSERT OR IGNORE INTO expense_categories (name, created_at) VALUES ('Marketing', 0)",
  "INSERT OR IGNORE INTO expense_categories (name, created_at) VALUES ('Office supplies', 0)",
  "INSERT OR IGNORE INTO document_sequences (doc_type, prefix, next_number) VALUES ('invoice', 'INV-', 1)",
  "INSERT OR IGNORE INTO document_sequences (doc_type, prefix, next_number) VALUES ('purchase', 'PUR-', 1)",
  "INSERT OR IGNORE INTO document_sequences (doc_type, prefix, next_number) VALUES ('payment', 'PAY-', 1)",
  "INSERT OR IGNORE INTO document_sequences (doc_type, prefix, next_number) VALUES ('expense', 'EXP-', 1)",
  "INSERT OR IGNORE INTO document_sequences (doc_type, prefix, next_number) VALUES ('sale_return', 'SR-', 1)",
  "INSERT OR IGNORE INTO document_sequences (doc_type, prefix, next_number) VALUES ('purchase_return', 'PR-', 1)",
];
