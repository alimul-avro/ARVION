import 'package:drift/drift.dart' show Variable;

import '../../core/database/app_database.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/money.dart';
import 'report_models.dart';

/// Builds the report tables. Every report takes an explicit date range and the
/// exported file always matches the filtered result.
class ReportsRepository {
  ReportsRepository(this._db);

  final AppDatabase _db;

  String _money(int minor) => MoneyFormat.plain(minor, grouping: false);

  String _period(DateTime from, DateTime to, String Function(DateTime) fmt) =>
      '${fmt(from)} – ${fmt(to)}';

  Future<ReportTable> sales({
    required DateTime from,
    required DateTime to,
    String Function(DateTime)? dateFormat,
  }) async {
    final List<Map<String, Object?>> rows = await _db.selectRows(
      '''
      SELECT s.occurred_at, s.invoice_no, IFNULL(c.name, 'Walk-in') AS customer,
             s.total_minor, s.paid_minor, s.due_minor, s.status
      FROM sales s LEFT JOIN customers c ON c.id = s.customer_id
      WHERE s.occurred_at BETWEEN ? AND ?
      ORDER BY s.occurred_at, s.id
      ''',
      variables: <Variable<Object>>[
        Variable<int>(from.millisecondsSinceEpoch),
        Variable<int>(to.millisecondsSinceEpoch),
      ],
    );
    int total = 0;
    int paid = 0;
    int due = 0;
    final String Function(DateTime) fmt = dateFormat ?? DateFormats.date;
    final List<List<String>> body = <List<String>>[];
    for (final Map<String, Object?> row in rows) {
      final int rowTotal = row.intOf('total_minor');
      total += rowTotal;
      paid += row.intOf('paid_minor');
      due += row.intOf('due_minor');
      body.add(<String>[
        fmt(DateTime.fromMillisecondsSinceEpoch(row.intOf('occurred_at'))),
        row.stringOf('invoice_no'),
        row.stringOf('customer'),
        _money(rowTotal),
        _money(row.intOf('paid_minor')),
        _money(row.intOf('due_minor')),
        row.stringOf('status'),
      ]);
    }
    return ReportTable(
      title: 'Sales report',
      periodLabel: _period(from, to, fmt),
      columns: const <String>['Date', 'Invoice', 'Customer', 'Total', 'Paid', 'Due', 'Status'],
      rows: body,
      summary: <ReportSummary>[
        ReportSummary(label: 'Invoices', value: '${rows.length}'),
        ReportSummary(label: 'Total sales', value: _money(total), emphasize: true),
        ReportSummary(label: 'Paid', value: _money(paid)),
        ReportSummary(label: 'Due', value: _money(due)),
      ],
    );
  }

  Future<ReportTable> purchases({
    required DateTime from,
    required DateTime to,
    String Function(DateTime)? dateFormat,
  }) async {
    final List<Map<String, Object?>> rows = await _db.selectRows(
      '''
      SELECT p.occurred_at, p.bill_no, IFNULL(s.name, 'Supplier') AS supplier,
             p.total_minor, p.paid_minor, p.due_minor
      FROM purchases p LEFT JOIN suppliers s ON s.id = p.supplier_id
      WHERE p.occurred_at BETWEEN ? AND ?
      ORDER BY p.occurred_at, p.id
      ''',
      variables: <Variable<Object>>[
        Variable<int>(from.millisecondsSinceEpoch),
        Variable<int>(to.millisecondsSinceEpoch),
      ],
    );
    int total = 0;
    int due = 0;
    final String Function(DateTime) fmt = dateFormat ?? DateFormats.date;
    final List<List<String>> body = <List<String>>[];
    for (final Map<String, Object?> row in rows) {
      total += row.intOf('total_minor');
      due += row.intOf('due_minor');
      body.add(<String>[
        fmt(DateTime.fromMillisecondsSinceEpoch(row.intOf('occurred_at'))),
        row.stringOf('bill_no'),
        row.stringOf('supplier'),
        _money(row.intOf('total_minor')),
        _money(row.intOf('paid_minor')),
        _money(row.intOf('due_minor')),
      ]);
    }
    return ReportTable(
      title: 'Purchase report',
      periodLabel: _period(from, to, fmt),
      columns: const <String>['Date', 'Bill', 'Supplier', 'Total', 'Paid', 'Due'],
      rows: body,
      summary: <ReportSummary>[
        ReportSummary(label: 'Bills', value: '${rows.length}'),
        ReportSummary(label: 'Total purchases', value: _money(total), emphasize: true),
        ReportSummary(label: 'Due', value: _money(due)),
      ],
    );
  }

  Future<ReportTable> expenses({
    required DateTime from,
    required DateTime to,
    String Function(DateTime)? dateFormat,
  }) async {
    final List<Map<String, Object?>> rows = await _db.selectRows(
      '''
      SELECT e.occurred_at, IFNULL(c.name, 'Uncategorised') AS category,
             IFNULL(e.payee, '') AS payee, IFNULL(a.name, '') AS account,
             e.amount_minor
      FROM expenses e
      LEFT JOIN expense_categories c ON c.id = e.category_id
      LEFT JOIN accounts a ON a.id = e.account_id
      WHERE e.occurred_at BETWEEN ? AND ?
      ORDER BY e.occurred_at, e.id
      ''',
      variables: <Variable<Object>>[
        Variable<int>(from.millisecondsSinceEpoch),
        Variable<int>(to.millisecondsSinceEpoch),
      ],
    );
    int total = 0;
    final String Function(DateTime) fmt = dateFormat ?? DateFormats.date;
    final List<List<String>> body = <List<String>>[];
    for (final Map<String, Object?> row in rows) {
      total += row.intOf('amount_minor');
      body.add(<String>[
        fmt(DateTime.fromMillisecondsSinceEpoch(row.intOf('occurred_at'))),
        row.stringOf('category'),
        row.stringOf('payee'),
        row.stringOf('account'),
        _money(row.intOf('amount_minor')),
      ]);
    }
    final List<Map<String, Object?>> byCategory = await _db.selectRows(
      '''
      SELECT IFNULL(c.name, 'Uncategorised') AS name,
             COALESCE(SUM(e.amount_minor), 0) AS total_minor
      FROM expenses e LEFT JOIN expense_categories c ON c.id = e.category_id
      WHERE e.occurred_at BETWEEN ? AND ?
      GROUP BY c.name ORDER BY total_minor DESC
      ''',
      variables: <Variable<Object>>[
        Variable<int>(from.millisecondsSinceEpoch),
        Variable<int>(to.millisecondsSinceEpoch),
      ],
    );
    final String top = byCategory.isEmpty
        ? '—'
        : '${byCategory.first.stringOf('name')} (${_money(byCategory.first.intOf('total_minor'))})';
    return ReportTable(
      title: 'Expense report',
      periodLabel: _period(from, to, fmt),
      columns: const <String>['Date', 'Category', 'Paid to', 'Account', 'Amount'],
      rows: body,
      summary: <ReportSummary>[
        ReportSummary(label: 'Entries', value: '${rows.length}'),
        ReportSummary(label: 'Total expenses', value: _money(total), emphasize: true),
        ReportSummary(label: 'Largest category', value: top),
      ],
    );
  }

  Future<ReportTable> profit({
    required DateTime from,
    required DateTime to,
    String Function(DateTime)? dateFormat,
  }) async {
    final String Function(DateTime) fmt = dateFormat ?? DateFormats.date;
    final List<Map<String, Object?>> rows = await _db.selectRows(
      '''
      SELECT strftime('%Y-%m', occurred_at / 1000, 'unixepoch') AS bucket,
             COALESCE(SUM(subtotal_minor - discount_minor), 0) AS revenue,
             COALESCE(SUM(cost_minor), 0) AS cost
      FROM sales WHERE occurred_at BETWEEN ? AND ?
      GROUP BY bucket ORDER BY bucket
      ''',
      variables: <Variable<Object>>[
        Variable<int>(from.millisecondsSinceEpoch),
        Variable<int>(to.millisecondsSinceEpoch),
      ],
    );
    final List<Map<String, Object?>> expenseRows = await _db.selectRows(
      '''
      SELECT strftime('%Y-%m', occurred_at / 1000, 'unixepoch') AS bucket,
             COALESCE(SUM(amount_minor), 0) AS total
      FROM expenses WHERE occurred_at BETWEEN ? AND ?
      GROUP BY bucket ORDER BY bucket
      ''',
      variables: <Variable<Object>>[
        Variable<int>(from.millisecondsSinceEpoch),
        Variable<int>(to.millisecondsSinceEpoch),
      ],
    );
    final Map<String, int> expensesByBucket = <String, int>{
      for (final Map<String, Object?> row in expenseRows)
        row.stringOf('bucket'): row.intOf('total'),
    };
    int revenue = 0;
    int cost = 0;
    int expenseTotal = 0;
    final List<List<String>> body = <List<String>>[];
    for (final Map<String, Object?> row in rows) {
      final String bucket = row.stringOf('bucket');
      final int bucketRevenue = row.intOf('revenue');
      final int bucketCost = row.intOf('cost');
      final int bucketExpense = expensesByBucket[bucket] ?? 0;
      revenue += bucketRevenue;
      cost += bucketCost;
      expenseTotal += bucketExpense;
      body.add(<String>[
        bucket,
        _money(bucketRevenue),
        _money(bucketCost),
        _money(bucketRevenue - bucketCost),
        _money(bucketExpense),
        _money(bucketRevenue - bucketCost - bucketExpense),
      ]);
    }
    return ReportTable(
      title: 'Profit report',
      periodLabel: _period(from, to, fmt),
      columns: const <String>[
        'Month', 'Revenue', 'Cost of goods', 'Gross profit', 'Expenses', 'Net profit',
      ],
      rows: body,
      summary: <ReportSummary>[
        ReportSummary(label: 'Revenue', value: _money(revenue)),
        ReportSummary(label: 'Cost of goods', value: _money(cost)),
        ReportSummary(label: 'Gross profit', value: _money(revenue - cost), emphasize: true),
        ReportSummary(label: 'Expenses', value: _money(expenseTotal)),
        ReportSummary(
          label: 'Net profit',
          value: _money(revenue - cost - expenseTotal),
          emphasize: true,
        ),
      ],
    );
  }

  Future<ReportTable> dues({String Function(DateTime)? dateFormat}) async {
    final List<Map<String, Object?>> customers = await _db.selectRows(
      '''
      SELECT c.name,
        (c.opening_balance_minor
         + COALESCE((SELECT SUM(due_minor) FROM sales s WHERE s.customer_id = c.id), 0)
         - COALESCE((SELECT SUM(total_minor) FROM sales_returns r WHERE r.customer_id = c.id), 0)
         - COALESCE((SELECT SUM(amount_minor) FROM payments p
                     WHERE p.party_type = 'customer' AND p.party_id = c.id AND p.sale_id IS NULL), 0)
        ) AS balance
      FROM customers c ORDER BY balance DESC
      ''',
    );
    final List<Map<String, Object?>> suppliers = await _db.selectRows(
      '''
      SELECT s.name,
        (s.opening_balance_minor
         + COALESCE((SELECT SUM(due_minor) FROM purchases p WHERE p.supplier_id = s.id), 0)
         - COALESCE((SELECT SUM(total_minor) FROM purchase_returns r WHERE r.supplier_id = s.id), 0)
         - COALESCE((SELECT SUM(amount_minor) FROM payments p
                     WHERE p.party_type = 'supplier' AND p.party_id = s.id AND p.purchase_id IS NULL), 0)
        ) AS balance
      FROM suppliers s ORDER BY balance DESC
      ''',
    );
    int customerTotal = 0;
    int supplierTotal = 0;
    final List<List<String>> body = <List<String>>[];
    for (final Map<String, Object?> row in customers) {
      final int balance = row.intOf('balance');
      if (balance == 0) continue;
      customerTotal += balance;
      body.add(<String>['Customer', row.stringOf('name'), _money(balance)]);
    }
    for (final Map<String, Object?> row in suppliers) {
      final int balance = row.intOf('balance');
      if (balance == 0) continue;
      supplierTotal += balance;
      body.add(<String>['Supplier', row.stringOf('name'), _money(balance)]);
    }
    return ReportTable(
      title: 'Dues report',
      columns: const <String>['Type', 'Party', 'Balance'],
      rows: body,
      summary: <ReportSummary>[
        ReportSummary(label: 'Customer dues', value: _money(customerTotal), emphasize: true),
        ReportSummary(label: 'Supplier dues', value: _money(supplierTotal), emphasize: true),
        ReportSummary(
          label: 'Net position',
          value: _money(customerTotal - supplierTotal),
        ),
      ],
    );
  }

  Future<ReportTable> inventory() async {
    final List<Map<String, Object?>> rows = await _db.selectRows(
      '''
      SELECT p.name, IFNULL(p.sku, '') AS sku,
             COALESCE((SELECT SUM(quantity) FROM stock_movements m WHERE m.product_id = p.id), 0) AS stock,
             p.min_stock, p.purchase_price_minor,
             CAST(COALESCE((SELECT SUM(quantity) FROM stock_movements m WHERE m.product_id = p.id), 0)
                  * p.purchase_price_minor AS INTEGER) AS value,
             IFNULL(u.short_name, '') AS unit
      FROM products p LEFT JOIN units u ON u.id = p.unit_id
      WHERE p.is_service = 0 AND p.is_active = 1
      ORDER BY p.name COLLATE NOCASE
      ''',
    );
    int totalValue = 0;
    int lowCount = 0;
    final List<List<String>> body = <List<String>>[];
    for (final Map<String, Object?> row in rows) {
      final int value = row.intOf('value');
      totalValue += value;
      final double stock = row.doubleOf('stock');
      if (stock <= row.doubleOf('min_stock')) lowCount++;
      body.add(<String>[
        row.stringOf('name'),
        row.stringOf('sku'),
        stock.toStringAsFixed(stock % 1 == 0 ? 0 : 2),
        row.stringOf('unit'),
        _money(row.intOf('purchase_price_minor')),
        _money(value),
      ]);
    }
    return ReportTable(
      title: 'Inventory report',
      columns: const <String>['Product', 'SKU', 'Stock', 'Unit', 'Unit cost', 'Stock value'],
      rows: body,
      summary: <ReportSummary>[
        ReportSummary(label: 'Products', value: '${rows.length}'),
        ReportSummary(label: 'Low stock', value: '$lowCount'),
        ReportSummary(label: 'Stock valuation', value: _money(totalValue), emphasize: true),
      ],
    );
  }

  Future<ReportTable> payments({
    required DateTime from,
    required DateTime to,
    String Function(DateTime)? dateFormat,
  }) async {
    final List<Map<String, Object?>> rows = await _db.selectRows(
      '''
      SELECT p.occurred_at, p.party_type, IFNULL(p.reference, '') AS reference,
             IFNULL(a.name, '') AS account, p.amount_minor,
             COALESCE(
               (SELECT name FROM customers c WHERE p.party_type = 'customer' AND c.id = p.party_id),
               (SELECT name FROM suppliers s WHERE p.party_type = 'supplier' AND s.id = p.party_id),
               ''
             ) AS party
      FROM payments p LEFT JOIN accounts a ON a.id = p.account_id
      WHERE p.occurred_at BETWEEN ? AND ?
      ORDER BY p.occurred_at, p.id
      ''',
      variables: <Variable<Object>>[
        Variable<int>(from.millisecondsSinceEpoch),
        Variable<int>(to.millisecondsSinceEpoch),
      ],
    );
    int inflow = 0;
    int outflow = 0;
    final String Function(DateTime) fmt = dateFormat ?? DateFormats.date;
    final List<List<String>> body = <List<String>>[];
    for (final Map<String, Object?> row in rows) {
      final bool isIn = row.stringOf('party_type') == 'customer';
      if (isIn) {
        inflow += row.intOf('amount_minor');
      } else {
        outflow += row.intOf('amount_minor');
      }
      body.add(<String>[
        fmt(DateTime.fromMillisecondsSinceEpoch(row.intOf('occurred_at'))),
        isIn ? 'Received' : 'Paid',
        row.stringOf('party'),
        row.stringOf('account'),
        row.stringOf('reference'),
        _money(row.intOf('amount_minor')),
      ]);
    }
    return ReportTable(
      title: 'Payment report',
      periodLabel: _period(from, to, fmt),
      columns: const <String>['Date', 'Direction', 'Party', 'Account', 'Reference', 'Amount'],
      rows: body,
      summary: <ReportSummary>[
        ReportSummary(label: 'Received', value: _money(inflow), emphasize: true),
        ReportSummary(label: 'Paid out', value: _money(outflow), emphasize: true),
        ReportSummary(label: 'Net', value: _money(inflow - outflow)),
      ],
    );
  }

  Future<ReportTable> cashFlow({
    required DateTime from,
    required DateTime to,
    String Function(DateTime)? dateFormat,
  }) async {
    final String Function(DateTime) fmt = dateFormat ?? DateFormats.date;
    final List<Map<String, Object?>> rows = await _db.selectRows(
      '''
      SELECT strftime('%Y-%m', occurred_at / 1000, 'unixepoch') AS bucket,
        COALESCE(SUM(CASE WHEN party_type = 'customer' THEN amount_minor ELSE 0 END), 0) AS inflow,
        COALESCE(SUM(CASE WHEN party_type = 'supplier' THEN amount_minor ELSE 0 END), 0) AS outflow
      FROM payments WHERE occurred_at BETWEEN ? AND ?
      GROUP BY bucket ORDER BY bucket
      ''',
      variables: <Variable<Object>>[
        Variable<int>(from.millisecondsSinceEpoch),
        Variable<int>(to.millisecondsSinceEpoch),
      ],
    );
    final List<Map<String, Object?>> expenseRows = await _db.selectRows(
      '''
      SELECT strftime('%Y-%m', occurred_at / 1000, 'unixepoch') AS bucket,
             COALESCE(SUM(amount_minor), 0) AS total
      FROM expenses WHERE occurred_at BETWEEN ? AND ?
      GROUP BY bucket ORDER BY bucket
      ''',
      variables: <Variable<Object>>[
        Variable<int>(from.millisecondsSinceEpoch),
        Variable<int>(to.millisecondsSinceEpoch),
      ],
    );
    final Map<String, int> expenseByBucket = <String, int>{
      for (final Map<String, Object?> row in expenseRows)
        row.stringOf('bucket'): row.intOf('total'),
    };
    int inflow = 0;
    int outflow = 0;
    final List<List<String>> body = <List<String>>[];
    for (final Map<String, Object?> row in rows) {
      final String bucket = row.stringOf('bucket');
      final int inAmount = row.intOf('inflow');
      final int payOut = row.intOf('outflow');
      final int expenses = expenseByBucket[bucket] ?? 0;
      inflow += inAmount;
      outflow += payOut + expenses;
      body.add(<String>[
        bucket,
        _money(inAmount),
        _money(payOut),
        _money(expenses),
        _money(inAmount - payOut - expenses),
      ]);
    }
    return ReportTable(
      title: 'Cash flow',
      periodLabel: _period(from, to, fmt),
      columns: const <String>['Month', 'Money in', 'Supplier payments', 'Expenses', 'Net'],
      rows: body,
      summary: <ReportSummary>[
        ReportSummary(label: 'Money in', value: _money(inflow), emphasize: true),
        ReportSummary(label: 'Money out', value: _money(outflow), emphasize: true),
        ReportSummary(
          label: 'Net cash flow',
          value: _money(inflow - outflow),
          emphasize: true,
        ),
      ],
    );
  }

  Future<ReportTable> productPerformance({
    required DateTime from,
    required DateTime to,
    String Function(DateTime)? dateFormat,
  }) async {
    final List<Map<String, Object?>> rows = await _db.selectRows(
      '''
      SELECT si.description,
             COALESCE(SUM(si.quantity), 0) AS qty,
             COALESCE(SUM(si.line_total_minor), 0) AS revenue,
             CAST(COALESCE(SUM(si.quantity * si.unit_cost_minor), 0) AS INTEGER) AS cost
      FROM sale_items si
      JOIN sales s ON s.id = si.sale_id
      WHERE s.occurred_at BETWEEN ? AND ?
      GROUP BY si.description
      ORDER BY revenue DESC
      LIMIT 100
      ''',
      variables: <Variable<Object>>[
        Variable<int>(from.millisecondsSinceEpoch),
        Variable<int>(to.millisecondsSinceEpoch),
      ],
    );
    int revenue = 0;
    int cost = 0;
    final String Function(DateTime) fmt = dateFormat ?? DateFormats.date;
    final List<List<String>> body = <List<String>>[];
    for (final Map<String, Object?> row in rows) {
      final int rowRevenue = row.intOf('revenue');
      final int rowCost = row.intOf('cost');
      revenue += rowRevenue;
      cost += rowCost;
      final double margin = rowRevenue == 0
          ? 0.0
          : ((rowRevenue - rowCost) / rowRevenue) * 100;
      body.add(<String>[
        row.stringOf('description'),
        row.doubleOf('qty').toStringAsFixed(2),
        _money(rowRevenue),
        _money(rowCost),
        _money(rowRevenue - rowCost),
        '${margin.toStringAsFixed(1)}%',
      ]);
    }
    return ReportTable(
      title: 'Product performance',
      periodLabel: _period(from, to, fmt),
      columns: const <String>['Item', 'Qty sold', 'Revenue', 'Cost', 'Profit', 'Margin'],
      rows: body,
      summary: <ReportSummary>[
        ReportSummary(label: 'Items sold', value: '${body.length}'),
        ReportSummary(label: 'Revenue', value: _money(revenue), emphasize: true),
        ReportSummary(label: 'Profit', value: _money(revenue - cost), emphasize: true),
      ],
    );
  }
}
