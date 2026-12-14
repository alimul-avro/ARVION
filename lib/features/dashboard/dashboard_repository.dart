import 'package:drift/drift.dart' show Variable;
import 'package:flutter/foundation.dart';

import '../../core/database/app_database.dart';
import '../../core/utils/formatters.dart';
import '../accounts/account.dart';
import '../accounts/account_repository.dart';
import '../expenses/expenses_repository.dart';
import '../inventory/inventory_repository.dart';
import '../products/product.dart';
import '../sales/sales_repository.dart';

@immutable
class RecentActivity {
  const RecentActivity({
    required this.date,
    required this.title,
    required this.subtitle,
    required this.amountMinor,
    required this.inflow,
    required this.kind,
  });

  final DateTime date;
  final String title;
  final String subtitle;
  final int amountMinor;
  final bool inflow;
  final String kind;
}

@immutable
class DashboardData {
  const DashboardData({
    required this.from,
    required this.to,
    required this.salesMinor,
    required this.purchasesMinor,
    required this.expensesMinor,
    required this.grossProfitMinor,
    required this.netProfitMinor,
    required this.customerDuesMinor,
    required this.supplierDuesMinor,
    required this.cashMinor,
    required this.bankMinor,
    required this.trend,
    required this.recent,
    required this.lowStock,
    required this.lowStockCount,
    required this.salesCount,
  });

  final DateTime from;
  final DateTime to;
  final int salesMinor;
  final int purchasesMinor;
  final int expensesMinor;
  final int grossProfitMinor;
  final int netProfitMinor;
  final int customerDuesMinor;
  final int supplierDuesMinor;
  final int cashMinor;
  final int bankMinor;
  final List<MapEntry<DateTime, int>> trend;
  final List<RecentActivity> recent;
  final List<Product> lowStock;
  final int lowStockCount;
  final int salesCount;
}

/// Aggregates everything the dashboard shows. All figures come from the same
/// tables the reports use, so the numbers always agree.
class DashboardRepository {
  DashboardRepository({
    required AppDatabase db,
    required SalesRepository sales,
    required ExpensesRepository expenses,
    required InventoryRepository inventory,
    required AccountRepository accounts,
  })  : _db = db,
        _sales = sales,
        _expenses = expenses,
        _inventory = inventory,
        _accounts = accounts;

  final AppDatabase _db;
  final SalesRepository _sales;
  final ExpensesRepository _expenses;
  final InventoryRepository _inventory;
  final AccountRepository _accounts;

  Future<DashboardData> load({DateTime? from, DateTime? to}) async {
    final DateTime now = DateTime.now();
    final DateTime start = from ?? DateFormats.startOfMonth(now);
    final DateTime end = to ?? DateFormats.endOfDay(now);
    final int fromMs = start.millisecondsSinceEpoch;
    final int toMs = end.millisecondsSinceEpoch;

    final Map<String, Object?>? salesRow = await _db.selectOne(
      '''
      SELECT COALESCE(SUM(total_minor), 0) AS total,
             COALESCE(SUM(subtotal_minor - discount_minor - cost_minor), 0) AS gross_profit,
             COUNT(*) AS count
      FROM sales WHERE occurred_at BETWEEN ? AND ?
      ''',
      variables: <Variable<int>>[
        Variable<int>(fromMs),
        Variable<int>(toMs),
      ],
    );

    final int purchasesMinor = await _db.scalarInt(
      'SELECT COALESCE(SUM(total_minor), 0) AS value FROM purchases WHERE occurred_at BETWEEN ? AND ?',
      variables: <Variable<Object>>[
        Variable<int>(fromMs),
        Variable<int>(toMs),
      ],
    );
    final int expensesMinor = await _expenses.total(start, end);
    final int grossProfit = salesRow?.intOf('gross_profit') ?? 0;

    final int customerDues = await _db.scalarInt(
      '''
      SELECT
        (SELECT COALESCE(SUM(opening_balance_minor), 0) FROM customers)
        + (SELECT COALESCE(SUM(due_minor), 0) FROM sales)
        - (SELECT COALESCE(SUM(total_minor), 0) FROM sales_returns)
        - (SELECT COALESCE(SUM(amount_minor), 0) FROM payments
             WHERE party_type = 'customer' AND sale_id IS NULL)
      AS value
      ''',
    );
    final int supplierDues = await _db.scalarInt(
      '''
      SELECT
        (SELECT COALESCE(SUM(opening_balance_minor), 0) FROM suppliers)
        + (SELECT COALESCE(SUM(due_minor), 0) FROM purchases)
        - (SELECT COALESCE(SUM(total_minor), 0) FROM purchase_returns)
        - (SELECT COALESCE(SUM(amount_minor), 0) FROM payments
             WHERE party_type = 'supplier' AND purchase_id IS NULL)
      AS value
      ''',
    );

    final List<Account> accountList = await _accounts.all();
    final int cash = accountList
        .where((Account a) => a.type == AccountType.cash)
        .fold<int>(0, (int sum, Account a) => sum + a.balanceMinor);
    final int bank = accountList
        .where((Account a) => a.type != AccountType.cash)
        .fold<int>(0, (int sum, Account a) => sum + a.balanceMinor);

    final List<MapEntry<DateTime, int>> trend =
        await _sales.dailyTotals(from: start, to: end);
    final List<Product> lowStockList = await _inventory.lowStock();

    return DashboardData(
      from: start,
      to: end,
      salesMinor: salesRow?.intOf('total') ?? 0,
      purchasesMinor: purchasesMinor,
      expensesMinor: expensesMinor,
      grossProfitMinor: grossProfit,
      netProfitMinor: grossProfit - expensesMinor,
      customerDuesMinor: customerDues < 0 ? 0 : customerDues,
      supplierDuesMinor: supplierDues < 0 ? 0 : supplierDues,
      cashMinor: cash,
      bankMinor: bank,
      trend: trend,
      recent: await _recent(),
      lowStock: lowStockList.take(4).toList(growable: false),
      lowStockCount: lowStockList.length,
      salesCount: salesRow?.intOf('count') ?? 0,
    );
  }

  Future<List<RecentActivity>> _recent({int limit = 6}) async {
    final List<Map<String, Object?>> sales = await _db.selectRows(
      '''
      SELECT s.occurred_at, s.invoice_no AS ref, s.total_minor AS amount,
             IFNULL(c.name, 'Walk-in customer') AS party
      FROM sales s LEFT JOIN customers c ON c.id = s.customer_id
      ORDER BY s.occurred_at DESC, s.id DESC LIMIT 4
      ''',
    );
    final List<Map<String, Object?>> purchases = await _db.selectRows(
      '''
      SELECT p.occurred_at, p.bill_no AS ref, p.total_minor AS amount,
             IFNULL(s.name, 'Supplier') AS party
      FROM purchases p LEFT JOIN suppliers s ON s.id = p.supplier_id
      ORDER BY p.occurred_at DESC, p.id DESC LIMIT 3
      ''',
    );
    final List<Map<String, Object?>> payments = await _db.selectRows(
      '''
      SELECT occurred_at, IFNULL(reference, '') AS ref, amount_minor AS amount,
             party_type AS party
      FROM payments ORDER BY occurred_at DESC, id DESC LIMIT 4
      ''',
    );

    final List<RecentActivity> items = <RecentActivity>[
      for (final Map<String, Object?> row in sales)
        RecentActivity(
          date: DateTime.fromMillisecondsSinceEpoch(row.intOf('occurred_at')),
          title: row.stringOf('party'),
          subtitle: 'Sale · ${row.stringOf('ref')}',
          amountMinor: row.intOf('amount'),
          inflow: true,
          kind: 'sale',
        ),
      for (final Map<String, Object?> row in purchases)
        RecentActivity(
          date: DateTime.fromMillisecondsSinceEpoch(row.intOf('occurred_at')),
          title: row.stringOf('party'),
          subtitle: 'Purchase · ${row.stringOf('ref')}',
          amountMinor: row.intOf('amount'),
          inflow: false,
          kind: 'purchase',
        ),
      for (final Map<String, Object?> row in payments)
        RecentActivity(
          date: DateTime.fromMillisecondsSinceEpoch(row.intOf('occurred_at')),
          title: row.stringOf('party') == 'customer'
              ? 'Payment received'
              : 'Payment made',
          subtitle: row.stringOf('ref').isEmpty
              ? 'Payment'
              : 'Payment · ${row.stringOf('ref')}',
          amountMinor: row.intOf('amount'),
          inflow: row.stringOf('party') == 'customer',
          kind: 'payment',
        ),
    ];
    items.sort((RecentActivity a, RecentActivity b) => b.date.compareTo(a.date));
    return items.take(limit).toList(growable: false);
  }
}
