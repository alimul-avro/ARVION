import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../database/app_database.dart';

/// Owns the open database and the on-disk layout.
///
/// Everything is resolved at runtime (application support directory), so no
/// drive letter, username or absolute path is ever stored in the project.
class AppSession {
  AppSession._(this.database, this.databaseFile, this.rootDirectory);

  AppDatabase database;

  /// `.../ARVION/arvion.sqlite`
  final File databaseFile;

  /// Per-user application directory (`.../ARVION`).
  final Directory rootDirectory;

  Directory get backupDirectory => Directory(
        p.join(rootDirectory.path, 'backups'),
      )..createSync(recursive: true);

  Directory get attachmentDirectory => Directory(
        p.join(rootDirectory.path, 'attachments'),
      )..createSync(recursive: true);

  /// Test-only session: an in-memory database plus a temporary root directory,
  /// so widget and integration tests never touch real user data.
  static AppSession forTesting({Directory? root}) {
    final Directory directory = root ??
        (Directory(
          p.join(
            Directory.systemTemp.path,
            'arvion-test-${DateTime.now().microsecondsSinceEpoch}',
          ),
        )..createSync(recursive: true));
    final File file = File(p.join(directory.path, 'arvion.sqlite'));
    return AppSession._(AppDatabase.memory(), file, directory);
  }

  static Future<AppSession> create() async {
    final Directory support = await getApplicationSupportDirectory();
    final Directory root = Directory(p.join(support.path, 'ARVION'));
    if (!root.existsSync()) root.createSync(recursive: true);
    final File file = File(p.join(root.path, 'arvion.sqlite'));
    final AppDatabase db = AppDatabase.open(file);
    return AppSession._(db, file, root);
  }

  /// Replaces the live database file with [replacement], keeping a safety copy
  /// of the previous file first. The caller re-reads providers afterwards.
  Future<File> replaceDatabase(File replacement) async {
    final File safety = File(
      p.join(backupDirectory.path, 'safety-before-restore.sqlite'),
    );
    await database.close();
    if (await databaseFile.exists()) {
      await databaseFile.copy(safety.path);
    }
    await replacement.copy(databaseFile.path);
    // Stale WAL/SHM files from the previous database must not be reused.
    for (final String suffix in <String>['-wal', '-shm']) {
      final File sidecar = File('${databaseFile.path}$suffix');
      if (await sidecar.exists()) await sidecar.delete();
    }
    database = AppDatabase.open(databaseFile);
    return safety;
  }

  Future<void> close() => database.close();
}
