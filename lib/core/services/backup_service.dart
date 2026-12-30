import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:csv/csv.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../app_version.dart';
import '../database/app_database.dart';
import '../database/schema.dart';
import '../errors/app_exception.dart';
import '../utils/formatters.dart';
import 'session.dart';

/// Backup metadata stored inside every `.arvionbackup` file.
@immutable
class BackupManifest {
  const BackupManifest({
    required this.schemaVersion,
    required this.appVersion,
    required this.createdAt,
    required this.checksum,
    required this.sizeBytes,
    required this.counts,
    required this.businessName,
  });

  final int schemaVersion;
  final String appVersion;
  final DateTime createdAt;
  final String checksum;
  final int sizeBytes;
  final Map<String, int> counts;
  final String businessName;

  Map<String, Object?> toJson() => <String, Object?>{
        'format': 'arvion-backup',
        'formatVersion': 1,
        'schemaVersion': schemaVersion,
        'appVersion': appVersion,
        'createdAt': createdAt.toIso8601String(),
        'checksum': checksum,
        'sizeBytes': sizeBytes,
        'counts': counts,
        'businessName': businessName,
      };

  factory BackupManifest.fromJson(Map<String, Object?> json) {
    final Object? counts = json['counts'];
    return BackupManifest(
      schemaVersion: (json['schemaVersion'] as num?)?.toInt() ?? 0,
      appVersion: (json['appVersion'] as String?) ?? 'unknown',
      createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      checksum: (json['checksum'] as String?) ?? '',
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      counts: counts is Map
          ? counts.map<String, int>(
              (dynamic key, dynamic value) =>
                  MapEntry<String, int>('$key', (value as num?)?.toInt() ?? 0),
            )
          : <String, int>{},
      businessName: (json['businessName'] as String?) ?? '',
    );
  }
}

/// Creates and restores portable backups.
///
/// A backup is a ZIP archive:
///   manifest.json   metadata + SHA-256 of the database snapshot
///   database.sqlite a consistent snapshot produced by `VACUUM INTO`
/// `VACUUM INTO` is used instead of copying the file so a live WAL database is
/// always captured in a consistent state.
class BackupService {
  BackupService(this._session);

  final AppSession _session;

  static const String _manifestName = 'manifest.json';
  static const String _databaseName = 'database.sqlite';
  static const String appVersion = kAppVersion;

  Future<Map<String, int>> _counts(AppDatabase db) async {
    Future<int> count(String table) =>
        db.scalarInt('SELECT COUNT(*) AS value FROM $table');
    return <String, int>{
      'customers': await count('customers'),
      'suppliers': await count('suppliers'),
      'products': await count('products'),
      'sales': await count('sales'),
      'purchases': await count('purchases'),
      'payments': await count('payments'),
      'expenses': await count('expenses'),
      'accounts': await count('accounts'),
    };
  }

  Future<Uint8List> createBackupBytes() async {
    final AppDatabase db = _session.database;
    final Directory temp = Directory(
      p.join(Directory.systemTemp.path, 'arvion-backup-${DateTime.now().microsecondsSinceEpoch}'),
    )..createSync(recursive: true);
    final File snapshot = File(p.join(temp.path, _databaseName));
    try {
      await db.customStatement("VACUUM INTO '${snapshot.path.replaceAll("'", "''")}'");
      final Uint8List bytes = await snapshot.readAsBytes();
      final String checksum = sha256.convert(bytes).toString();
      final Map<String, Object?> profile = await db.selectOne(
            'SELECT name FROM business_profile WHERE id = 1',
          ) ??
          <String, Object?>{};
      final BackupManifest manifest = BackupManifest(
        schemaVersion: kSchemaVersion,
        appVersion: appVersion,
        createdAt: DateTime.now(),
        checksum: checksum,
        sizeBytes: bytes.length,
        counts: await _counts(db),
        businessName: (profile['name'] as String?) ?? '',
      );
      final Archive archive = Archive();
      final List<int> manifestBytes =
          utf8.encode(const JsonEncoder.withIndent('  ').convert(manifest.toJson()));
      archive.addFile(ArchiveFile(_manifestName, manifestBytes.length, manifestBytes));
      archive.addFile(ArchiveFile(_databaseName, bytes.length, bytes));
      final List<int>? zipped = ZipEncoder().encode(archive);
      if (zipped == null) throw const AppException(ErrorCodes.database);
      return Uint8List.fromList(zipped);
    } finally {
      if (temp.existsSync()) temp.deleteSync(recursive: true);
    }
  }

  String fileNameFor(BackupManifest manifest) {
    final String base = manifest.businessName.trim().isEmpty
        ? 'arvion'
        : manifest.businessName
            .toLowerCase()
            .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
            .replaceAll(RegExp(r'^-+|-+$'), '');
    return '$base-${DateFormats.stamp(manifest.createdAt)}.arvionbackup';
  }

  Future<Uint8List> createBackupToFile() async {
    final Uint8List bytes = await createBackupBytes();
    final String? path = await FilePicker.platform.saveFile(
      dialogTitle: 'Save ARVION backup',
      fileName: 'arvion-${DateFormats.stamp(DateTime.now())}.arvionbackup',
      type: FileType.custom,
      allowedExtensions: <String>['arvionbackup'],
      bytes: bytes,
    );
    if (path != null && !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      await File(path).writeAsBytes(bytes, flush: true);
    }
    await _session.database.write(
      'UPDATE business_profile SET last_backup_at = ? WHERE id = 1',
      variables: <Variable<Object>>[
        Variable<int>(DateTime.now().millisecondsSinceEpoch),
      ],
    );
    return bytes;
  }

  /// Opens and validates a backup without touching live data.
  Future<BackupInspection> inspect(Uint8List archiveBytes) async {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(archiveBytes);
    } catch (_) {
      throw const AppException(ErrorCodes.invalidBackup);
    }
    final ArchiveFile? manifestFile = archive.findFile(_manifestName);
    final ArchiveFile? databaseFile = archive.findFile(_databaseName);
    if (manifestFile == null || databaseFile == null) {
      throw const AppException(ErrorCodes.invalidBackup);
    }
    final Map<String, Object?> json;
    try {
      json = jsonDecode(utf8.decode(manifestFile.content as List<int>))
          as Map<String, Object?>;
    } catch (_) {
      throw const AppException(ErrorCodes.invalidBackup);
    }
    final BackupManifest manifest = BackupManifest.fromJson(json);
    final Uint8List databaseBytes =
        Uint8List.fromList(databaseFile.content as List<int>);
    final String checksum = sha256.convert(databaseBytes).toString();
    if (manifest.checksum.isNotEmpty && checksum != manifest.checksum) {
      throw const AppException(ErrorCodes.invalidBackup);
    }
    if (manifest.schemaVersion > kSchemaVersion) {
      // A newer app wrote this file; refuse rather than corrupt data.
      throw const AppException(ErrorCodes.invalidBackup);
    }
    final bool isSqlite = _hasSqliteHeader(databaseBytes);
    if (!isSqlite) throw const AppException(ErrorCodes.invalidBackup);
    return BackupInspection(
      manifest: manifest,
      databaseBytes: databaseBytes,
      checksumVerified: true,
    );
  }

  bool _hasSqliteHeader(Uint8List bytes) {
    if (bytes.length < 16) return false;
    const List<int> header = <int>[83, 81, 76, 105, 116, 101, 32, 102, 111, 114, 109, 97, 116, 32, 51, 0];
    for (int i = 0; i < header.length; i++) {
      if (bytes[i] != header[i]) return false;
    }
    return true;
  }

  /// Restores [inspection]. The live database is replaced only after the new
  /// snapshot has been extracted and validated, and a safety copy of the
  /// current file is always written first.
  Future<File> restore(BackupInspection inspection) async {
    final Directory temp = Directory(
      p.join(Directory.systemTemp.path, 'arvion-restore-${DateTime.now().microsecondsSinceEpoch}'),
    )..createSync(recursive: true);
    final File candidate = File(p.join(temp.path, _databaseName));
    await candidate.writeAsBytes(inspection.databaseBytes, flush: true);
    try {
      return await _session.replaceDatabase(candidate);
    } on AppException {
      rethrow;
    } catch (error) {
      throw AppException(ErrorCodes.database, details: '$error');
    } finally {
      if (temp.existsSync()) temp.deleteSync(recursive: true);
    }
  }

  /// Picks a `.arvionbackup` file from disk.
  Future<Uint8List?> pickBackupFile() async {
    final FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: <String>['arvionbackup', 'zip'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return null;
    final PlatformFile file = result.files.first;
    if (file.bytes != null) return file.bytes;
    if (file.path == null) return null;
    return File(file.path!).readAsBytes();
  }

  // ---------------------------------------------------------------------------
  // Import / export of master data
  // ---------------------------------------------------------------------------
  Future<Uint8List> exportMasterData(String kind) async {
    final List<Map<String, Object?>> rows = kind == 'products'
        ? await _session.database.selectRows(
            'SELECT name, sku, barcode, purchase_price_minor, sale_price_minor, '
            'opening_stock, min_stock FROM products ORDER BY name',
          )
        : await _session.database.selectRows(
            'SELECT name, phone, email, address, opening_balance_minor FROM customers ORDER BY name',
          );
    final List<String> headers = rows.isEmpty
        ? (kind == 'products'
            ? <String>['name', 'sku', 'barcode', 'purchase_price', 'sale_price', 'opening_stock', 'min_stock']
            : <String>['name', 'phone', 'email', 'address', 'opening_balance'])
        : rows.first.keys.toList(growable: false);
    final List<List<String>> table = <List<String>>[
      headers,
      for (final Map<String, Object?> row in rows)
        headers.map((String key) => '${row[key] ?? ''}').toList(growable: false),
    ];
    return Uint8List.fromList(utf8.encode(const ListToCsvConverter().convert(table)));
  }
}

@immutable
class BackupInspection {
  const BackupInspection({
    required this.manifest,
    required this.databaseBytes,
    required this.checksumVerified,
  });

  final BackupManifest manifest;
  final Uint8List databaseBytes;
  final bool checksumVerified;
}
