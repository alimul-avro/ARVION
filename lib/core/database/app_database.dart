import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import 'schema.dart';

/// Thin, typed access layer over SQLite.
///
/// Drift supplies the connection, the migration runner, transactions and
/// parameter binding; the SQL itself is authored in `schema.dart` and in the
/// feature repositories. Every repository call goes through these helpers so
/// that statements are always parameterised (never string-interpolated with
/// user data).
class AppDatabase extends GeneratedDatabase {
  AppDatabase(super.executor);

  @override
  int get schemaVersion => kSchemaVersion;

  /// No generated table classes: queries are written explicitly.
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      const <TableInfo<Table, Object?>>[];

  @override
  List<DatabaseSchemaEntity> get allSchemaEntities =>
      const <DatabaseSchemaEntity>[];

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          for (final String statement in kSchemaStatements) {
            await customStatement(statement);
          }
          for (final String seed in kSeedStatements) {
            await customStatement(seed);
          }
        },
        onUpgrade: (Migrator m, int from, int to) async {
          for (int version = from + 1; version <= to; version++) {
            final List<String>? steps = kMigrations[version];
            if (steps == null) continue;
            for (final String statement in steps) {
              await customStatement(statement);
            }
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
          await customStatement('PRAGMA journal_mode = WAL');
          await customStatement('PRAGMA synchronous = NORMAL');
        },
      );

  // ---------------------------------------------------------------------------
  // Query helpers
  // ---------------------------------------------------------------------------

  /// Runs a SELECT and returns plain maps (column name -> value).
  Future<List<Map<String, Object?>>> selectRows(
    String sql, {
    List<Variable<Object>> variables = const <Variable<Object>>[],
  }) async {
    final List<QueryRow> rows =
        await customSelect(sql, variables: variables).get();
    return rows.map((QueryRow row) => row.data).toList(growable: false);
  }

  /// Runs a SELECT and returns the first row, or null.
  Future<Map<String, Object?>?> selectOne(
    String sql, {
    List<Variable<Object>> variables = const <Variable<Object>>[],
  }) async {
    final QueryRow? row =
        await customSelect(sql, variables: variables).getSingleOrNull();
    return row?.data;
  }

  /// Runs an INSERT and returns the new rowid.
  Future<int> insert(
    String sql, {
    List<Variable<Object>> variables = const <Variable<Object>>[],
  }) {
    return customInsert(sql, variables: variables);
  }

  /// Runs UPDATE/DELETE and returns the number of affected rows.
  Future<int> write(
    String sql, {
    List<Variable<Object>> variables = const <Variable<Object>>[],
  }) {
    return customUpdate(sql, variables: variables);
  }

  /// Convenience for scalar aggregates (`SELECT COUNT(*) ...`).
  Future<int> scalarInt(
    String sql, {
    List<Variable<Object>> variables = const <Variable<Object>>[],
    String column = 'value',
  }) async {
    final Map<String, Object?>? row =
        await selectOne(sql, variables: variables);
    if (row == null) return 0;
    final Object? value = row[column];
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  /// Writes an audit-trail row. Used by every mutating service.
  Future<void> log({
    required String entityType,
    int? entityId,
    required String action,
    String? details,
  }) async {
    await insert(
      'INSERT INTO audit_logs (entity_type, entity_id, action, details, created_at) '
      'VALUES (?, ?, ?, ?, ?)',
      variables: <Variable<Object>>[
        Variable<String>(entityType),
        Variable<int>(entityId),
        Variable<String>(action),
        Variable<String>(details),
        Variable<int>(DateTime.now().millisecondsSinceEpoch),
      ],
    );
  }

  /// Reads a key/value application setting.
  Future<String?> readSetting(String key) async {
    final Map<String, Object?>? row = await selectOne(
      'SELECT value FROM app_settings WHERE key = ?',
      variables: <Variable<Object>>[Variable<String>(key)],
    );
    return row?['value'] as String?;
  }

  Future<void> writeSetting(String key, String? value) async {
    if (value == null) {
      await write(
        'DELETE FROM app_settings WHERE key = ?',
        variables: <Variable<Object>>[Variable<String>(key)],
      );
      return;
    }
    await write(
      'INSERT INTO app_settings (key, value) VALUES (?, ?) '
      'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
      variables: <Variable<Object>>[
        Variable<String>(key),
        Variable<String>(value),
      ],
    );
  }

  /// Creates a database backed by a file on disk. Work happens on a background
  /// isolate so the UI stays responsive on large ledgers.
  static AppDatabase open(File file) {
    final QueryExecutor executor = NativeDatabase.createInBackground(
      file,
      setup: (rawDb) {
        rawDb.execute('PRAGMA foreign_keys = ON');
      },
    );
    return AppDatabase(executor);
  }

  /// In-memory database, used by automated tests.
  static AppDatabase memory() => AppDatabase(NativeDatabase.memory());
}
