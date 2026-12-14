import 'package:drift/drift.dart' show Variable;

import '../../core/database/app_database.dart';
import '../../core/errors/app_exception.dart';
import 'expense.dart';

class ExpensesRepository {
  ExpensesRepository(this._db);

  final AppDatabase _db;

  Future<List<Expense>> list({
    DateTime? from,
    DateTime? to,
    String query = '',
    int limit = 500,
  }) async {
    final int fromMs = (from ?? DateTime(2000)).millisecondsSinceEpoch;
    final int toMs = (to ?? DateTime(2100)).millisecondsSinceEpoch;
    final List<Map<String, Object?>> rows = await _db.selectRows(
      '''
      SELECT e.*, c.name AS category_name, a.name AS account_name
      FROM expenses e
      LEFT JOIN expense_categories c ON c.id = e.category_id
      LEFT JOIN accounts a ON a.id = e.account_id
      WHERE e.occurred_at BETWEEN ? AND ?
        AND (? = '' OR IFNULL(e.payee, '') LIKE ? OR IFNULL(e.note, '') LIKE ?)
      ORDER BY e.occurred_at DESC, e.id DESC
      LIMIT ?
      ''',
      variables: <Variable<Object>>[
        Variable<int>(fromMs),
        Variable<int>(toMs),
        Variable<String>(query.trim()),
        Variable<String>('%${query.trim()}%'),
        Variable<String>('%${query.trim()}%'),
        Variable<int>(limit),
      ],
    );
    return rows.map(Expense.fromMap).toList(growable: false);
  }

  Future<int> save(Expense expense) async {
    if (expense.amountMinor <= 0) {
      throw const AppException(ErrorCodes.positive);
    }
    final int now = DateTime.now().millisecondsSinceEpoch;
    if (expense.id == null) {
      final int id = await _db.insert(
        'INSERT INTO expenses (category_id, account_id, amount_minor, occurred_at, '
        'payee, note, attachment_path, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
        variables: <Variable<Object>>[
          Variable<int>(expense.categoryId),
          Variable<int>(expense.accountId),
          Variable<int>(expense.amountMinor),
          Variable<int>(expense.date.millisecondsSinceEpoch),
          Variable<String>(expense.payee.trim()),
          Variable<String>(expense.note.trim()),
          Variable<String>(expense.attachmentPath),
          Variable<int>(now),
        ],
      );
      await _db.log(
        entityType: 'expense',
        entityId: id,
        action: 'create',
        details: '${expense.amountMinor}',
      );
      return id;
    }
    await _db.write(
      'UPDATE expenses SET category_id = ?, account_id = ?, amount_minor = ?, '
      'occurred_at = ?, payee = ?, note = ?, attachment_path = ? WHERE id = ?',
      variables: <Variable<Object>>[
        Variable<int>(expense.categoryId),
        Variable<int>(expense.accountId),
        Variable<int>(expense.amountMinor),
        Variable<int>(expense.date.millisecondsSinceEpoch),
        Variable<String>(expense.payee.trim()),
        Variable<String>(expense.note.trim()),
        Variable<String>(expense.attachmentPath),
        Variable<int>(expense.id!),
      ],
    );
    await _db.log(
      entityType: 'expense',
      entityId: expense.id,
      action: 'update',
    );
    return expense.id!;
  }

  Future<void> delete(int id) async {
    await _db.write(
      'DELETE FROM expenses WHERE id = ?',
      variables: <Variable<Object>>[Variable<int>(id)],
    );
    await _db.log(entityType: 'expense', entityId: id, action: 'delete');
  }

  Future<List<ExpenseCategory>> categories() async {
    final List<Map<String, Object?>> rows = await _db
        .selectRows('SELECT * FROM expense_categories ORDER BY name COLLATE NOCASE');
    return rows.map(ExpenseCategory.fromMap).toList(growable: false);
  }

  Future<int> addCategory(String name) async {
    if (name.trim().isEmpty) throw const AppException(ErrorCodes.required);
    return _db.insert(
      'INSERT OR IGNORE INTO expense_categories (name, created_at) VALUES (?, ?)',
      variables: <Variable<Object>>[
        Variable<String>(name.trim()),
        Variable<int>(DateTime.now().millisecondsSinceEpoch),
      ],
    );
  }

  Future<int> total(DateTime from, DateTime to) async {
    return _db.scalarInt(
      'SELECT COALESCE(SUM(amount_minor), 0) AS value FROM expenses '
      'WHERE occurred_at BETWEEN ? AND ?',
      variables: <Variable<Object>>[
        Variable<int>(from.millisecondsSinceEpoch),
        Variable<int>(to.millisecondsSinceEpoch),
      ],
    );
  }

  Future<List<Map<String, Object?>>> byCategory(
    DateTime from,
    DateTime to,
  ) async {
    return _db.selectRows(
      '''
      SELECT IFNULL(c.name, 'Uncategorised') AS name,
             COALESCE(SUM(e.amount_minor), 0) AS total_minor,
             COUNT(e.id) AS entries
      FROM expenses e
      LEFT JOIN expense_categories c ON c.id = e.category_id
      WHERE e.occurred_at BETWEEN ? AND ?
      GROUP BY c.name
      ORDER BY total_minor DESC
      ''',
      variables: <Variable<Object>>[
        Variable<int>(from.millisecondsSinceEpoch),
        Variable<int>(to.millisecondsSinceEpoch),
      ],
    );
  }
}
