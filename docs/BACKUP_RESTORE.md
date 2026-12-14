# ARVION — Backup and Restore

## 1. Format

A backup is a ZIP file with the extension `.arvionbackup`:

```
manifest.json      metadata + SHA-256 of the database snapshot
database.sqlite    consistent snapshot of the SQLite database
```

`manifest.json`:

```json
{
  "format": "arvion-backup",
  "formatVersion": 1,
  "schemaVersion": 1,
  "appVersion": "1.0.0",
  "createdAt": "2026-03-05T10:15:00.000",
  "checksum": "<sha256 of database.sqlite>",
  "sizeBytes": 123456,
  "counts": {"customers": 12, "suppliers": 4, "products": 88, "sales": 240,
             "purchases": 31, "payments": 190, "expenses": 22, "accounts": 3},
  "businessName": "Example Traders"
}
```

The snapshot is produced with `VACUUM INTO`, not by copying the file, so a live
WAL database is always captured as a consistent database.

## 2. Creating a backup

`BackupService.createBackupToFile()`:

1. `VACUUM INTO` a temporary file.
2. SHA-256 the snapshot.
3. Collect row counts and the business name.
4. Zip manifest + database.
5. Open the platform save dialog with a suggested name
   `<business>-YYYYMMDD-HHmm.arvionbackup`.
6. On desktop, write the bytes to the chosen path; on Android the picker writes
   them.
7. Record `business_profile.last_backup_at`.

The file is self-contained: no attachments are referenced by it, and no absolute
path is stored, so it restores on any Windows or Android installation of ARVION
with the same or newer schema.

**Attachments:** expense attachments live in the app's `attachments` folder and
are *not* inside the backup (the database stores their path). This is a known
limitation, documented in FEATURE_MATRIX; keep the attachments folder alongside
your backups if you rely on them.

## 3. Restoring

`BackupService.inspect()` validates **before** anything is touched:

| Check | Failure |
|---|---|
| File is a readable ZIP | `invalidBackup` |
| `manifest.json` and `database.sqlite` present | `invalidBackup` |
| Manifest parses | `invalidBackup` |
| SHA-256 of the snapshot matches the manifest | `invalidBackup` |
| `schemaVersion` ≤ current app schema | `invalidBackup` (a newer app wrote it) |
| Snapshot starts with the SQLite header | `invalidBackup` |

The UI then shows a preview (business name, creation time, schema version,
checksum OK, row counts) and asks for confirmation.

`BackupService.restore()`:

1. Extract the snapshot to a temp file.
2. Close the live database.
3. Copy the current database to `backups/safety-before-restore.sqlite`.
4. Copy the snapshot over the live database file.
5. Delete stale `-wal` / `-shm` sidecars.
6. Reopen the database.
7. The UI bumps `databaseRevisionProvider`, so every provider rebuilds.

If any step before (4) fails, the live database is untouched. After a successful
restore the old data is still available in the safety copy.

## 4. Portability between Windows and Android

* Both platforms use the same SQLite format and the same ZIP layout.
* Paths inside the backup are relative (`manifest.json`, `database.sqlite`).
* Timestamps are epoch milliseconds; formatting is applied only for display.
* Restore is refused when the backup's schema is newer than the installed app —
  update the app first, then restore.

## 5. Master-data export

`BackupService.exportMasterData('products'|'customers')` writes CSV with a header
row (name, sku, barcode, purchase_price… / name, phone, email, address,
opening_balance). The guided *import* wizard is not implemented; the CSV is for
spreadsheet use and for a future import path.

## 6. Failure recovery

| Situation | What to do |
|---|---|
| Backup file corrupt / checksum fails | Restore refuses; use another backup. The live database is untouched. |
| App crashes during restore | Reopen the app; if the database will not open, copy `backups/safety-before-restore.sqlite` over `arvion.sqlite` in the app data folder |
| Restore succeeded but data looks wrong | Restore the safety copy with the same restore flow (it is a plain SQLite file — zip it with a manifest, or copy it manually while the app is closed) |
| Backup from a newer app version | Refused by design; update ARVION first |

The application-support folder is resolved at runtime (`path_provider`), typically
`%APPDATA%\<org>\<app>\ARVION\` on Windows and the app's files directory on
Android.

## 7. Security

The backup contains the **entire database, unencrypted**. It includes customer
and supplier contact details and all financial records. Treat backup files like
paper ledgers:

* keep them somewhere access-controlled,
* do not email them,
* remember that the app PIN does not protect the file (it only gates the UI).

Database encryption is not implemented in this stage. If you need it, add
SQLCipher (`sqlcipher_flutter_libs`) and document key management before claiming
encryption.
