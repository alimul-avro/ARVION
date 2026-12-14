import 'package:drift/drift.dart' show Variable;

import '../database/app_database.dart';
import '../models/business_profile.dart';

/// Reads and writes the single business-profile row plus document sequences.
class ProfileRepository {
  ProfileRepository(this._db);

  final AppDatabase _db;

  Future<BusinessProfile> load() async {
    final Map<String, Object?>? row = await _db.selectOne(
      'SELECT * FROM business_profile WHERE id = 1',
    );
    if (row != null) return BusinessProfile.fromMap(row);
    return const BusinessProfile();
  }

  /// Creates the row if missing, then applies [profile].
  Future<void> save(BusinessProfile profile) async {
    final int now = DateTime.now().millisecondsSinceEpoch;
    await _db.write(
      '''
      INSERT INTO business_profile (
        id, name, owner_name, address, phone, email, website, tax_id, logo_path,
        currency_code, currency_symbol, currency_decimals, locale, theme_mode,
        invoice_prefix, purchase_prefix, payment_prefix, expense_prefix,
        invoice_footer, invoice_terms, setup_complete, pin_hash, pin_salt,
        last_backup_at, created_at, updated_at
      ) VALUES (1, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        name = excluded.name,
        owner_name = excluded.owner_name,
        address = excluded.address,
        phone = excluded.phone,
        email = excluded.email,
        website = excluded.website,
        tax_id = excluded.tax_id,
        logo_path = excluded.logo_path,
        currency_code = excluded.currency_code,
        currency_symbol = excluded.currency_symbol,
        currency_decimals = excluded.currency_decimals,
        locale = excluded.locale,
        theme_mode = excluded.theme_mode,
        invoice_prefix = excluded.invoice_prefix,
        purchase_prefix = excluded.purchase_prefix,
        payment_prefix = excluded.payment_prefix,
        expense_prefix = excluded.expense_prefix,
        invoice_footer = excluded.invoice_footer,
        invoice_terms = excluded.invoice_terms,
        setup_complete = excluded.setup_complete,
        pin_hash = excluded.pin_hash,
        pin_salt = excluded.pin_salt,
        last_backup_at = excluded.last_backup_at,
        updated_at = excluded.updated_at
      ''',
      variables: <Variable<Object>>[
        Variable<String>(profile.name),
        Variable<String>(profile.ownerName),
        Variable<String>(profile.address),
        Variable<String>(profile.phone),
        Variable<String>(profile.email),
        Variable<String>(profile.website),
        Variable<String>(profile.taxId),
        Variable<String>(profile.logoPath),
        Variable<String>(profile.currencyCode),
        Variable<String>(profile.currencySymbol),
        Variable<int>(profile.currencyDecimals),
        Variable<String>(profile.localeCode),
        Variable<String>(BusinessProfile.themeModeName(profile.themeMode)),
        Variable<String>(profile.invoicePrefix),
        Variable<String>(profile.purchasePrefix),
        Variable<String>(profile.paymentPrefix),
        Variable<String>(profile.expensePrefix),
        Variable<String>(profile.invoiceFooter),
        Variable<String>(profile.invoiceTerms),
        Variable<int>(profile.setupComplete ? 1 : 0),
        Variable<String>(profile.pinHash),
        Variable<String>(profile.pinSalt),
        Variable<int>(profile.lastBackupAt?.millisecondsSinceEpoch),
        Variable<int>(now),
        Variable<int>(now),
      ],
    );
    await _syncSequences(profile);
  }

  /// Prefixes are stored on both the profile and the sequence rows; keep the
  /// sequence rows in step with the profile.
  Future<void> _syncSequences(BusinessProfile profile) async {
    const Map<String, String> map = <String, String>{
      'invoice': 'invoicePrefix',
      'purchase': 'purchasePrefix',
      'payment': 'paymentPrefix',
      'expense': 'expensePrefix',
    };
    final Map<String, String> prefixes = <String, String>{
      'invoice': profile.invoicePrefix,
      'purchase': profile.purchasePrefix,
      'payment': profile.paymentPrefix,
      'expense': profile.expensePrefix,
    };
    for (final String type in map.keys) {
      await _db.write(
        'UPDATE document_sequences SET prefix = ? WHERE doc_type = ?',
        variables: <Variable<Object>>[
          Variable<String>(prefixes[type] ?? ''),
          Variable<String>(type),
        ],
      );
    }
  }

  /// Atomically reserves the next document number for [docType].
  /// Must be called inside an open transaction.
  Future<String> nextNumber(String docType) async {
    final Map<String, Object?>? row = await _db.selectOne(
      'SELECT prefix, next_number FROM document_sequences WHERE doc_type = ?',
      variables: <Variable<Object>>[Variable<String>(docType)],
    );
    final String prefix = (row?['prefix'] as String?) ?? '';
    final int next = (row?['next_number'] as int?) ?? 1;
    await _db.write(
      'UPDATE document_sequences SET next_number = ? WHERE doc_type = ?',
      variables: <Variable<Object>>[
        Variable<int>(next + 1),
        Variable<String>(docType),
      ],
    );
    final String padded = next.toString().padLeft(5, '0');
    return '$prefix$padded';
  }

  Future<Map<String, int>> sequenceNumbers() async {
    final List<Map<String, Object?>> rows = await _db.selectRows(
      'SELECT doc_type, next_number FROM document_sequences',
    );
    return <String, int>{
      for (final Map<String, Object?> row in rows)
        (row['doc_type'] as String): (row['next_number'] as int),
    };
  }

  Future<void> markBackupAt(DateTime at) async {
    await _db.write(
      'UPDATE business_profile SET last_backup_at = ?, updated_at = ? WHERE id = 1',
      variables: <Variable<Object>>[
        Variable<int>(at.millisecondsSinceEpoch),
        Variable<int>(DateTime.now().millisecondsSinceEpoch),
      ],
    );
  }
}
