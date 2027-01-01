import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/accounts/account_repository.dart';
import '../features/dashboard/dashboard_repository.dart';
import '../features/expenses/expenses_repository.dart';
import '../features/inventory/inventory_repository.dart';
import '../features/parties/party.dart';
import '../features/parties/party_repository.dart';
import '../features/payments/payments_repository.dart';
import '../features/products/product_repository.dart';
import '../features/purchases/purchases_repository.dart';
import '../features/reports/reports_repository.dart';
import '../features/sales/sales_repository.dart';
import 'database/app_database.dart';
import 'database/arvion_sync.dart';
import 'local_sync/local_sync.dart';
import 'models/business_profile.dart';
import 'services/backup_service.dart';
import 'services/export_service.dart';
import 'services/profile_repository.dart';
import 'services/session.dart';

/// Overridden in `main()` with the real session (open database + directories).
final Provider<AppSession> sessionProvider = Provider<AppSession>(
  (Ref ref) => throw UnimplementedError('sessionProvider must be overridden'),
);

/// Bumped when the database file is replaced by a restore, so every repository
/// and list provider rebuilds against the new file.
final StateProvider<int> databaseRevisionProvider = StateProvider<int>((Ref ref) => 0);

final Provider<AppDatabase> databaseProvider = Provider<AppDatabase>((Ref ref) {
  ref.watch(databaseRevisionProvider);
  return ref.watch(sessionProvider).database;
});

/// Encrypted sync with the other devices of the business. Off until the person turns it on.
final Provider<LocalSync> localSyncProvider = Provider<LocalSync>((Ref ref) {
  Timer? soon;
  final LocalSync sync = arvionSync(
    ref.watch(sessionProvider),
    onApplied: () {
      soon ??= Timer(const Duration(milliseconds: 300), () {
        soon = null;
        ref.read(syncRevisionProvider.notifier).state++;
        unawaited(ref.read(profileProvider.notifier).reload());
      });
    },
  );
  ref.onDispose(() {
    soon?.cancel();
    sync.dispose();
  });
  unawaited(sync.start());
  return sync;
});

/// Bumped when changes from another device arrived.
final StateProvider<int> syncRevisionProvider = StateProvider<int>((Ref ref) => 0);

extension ReloadAfterSync on WidgetRef {
  /// Call it in `build`. Loads what the page shows again after changes from another device, and
  /// keeps the old contents on the screen meanwhile.
  void reloadAfterSync<T>(
    Future<T> Function() load,
    void Function(Future<T> loaded) show,
  ) {
    listen<int>(syncRevisionProvider, (int? _, int __) async {
      try {
        final T value = await load();
        if (context.mounted) show(SynchronousFuture<T>(value));
      } catch (_) {
        // For example an invoice that was deleted on the other device. The page stays as it is.
      }
    });
  }
}

final Provider<ProfileRepository> profileRepositoryProvider =
    Provider<ProfileRepository>((Ref ref) => ProfileRepository(ref.watch(databaseProvider)));

final Provider<PartyRepository> customerRepositoryProvider =
    Provider<PartyRepository>((Ref ref) => PartyRepository(ref.watch(databaseProvider), PartyKind.customer));

final Provider<PartyRepository> supplierRepositoryProvider =
    Provider<PartyRepository>((Ref ref) => PartyRepository(ref.watch(databaseProvider), PartyKind.supplier));

final Provider<ProductRepository> productRepositoryProvider =
    Provider<ProductRepository>((Ref ref) => ProductRepository(ref.watch(databaseProvider)));

final Provider<AccountRepository> accountRepositoryProvider =
    Provider<AccountRepository>((Ref ref) => AccountRepository(ref.watch(databaseProvider)));

final Provider<SalesRepository> salesRepositoryProvider = Provider<SalesRepository>(
  (Ref ref) => SalesRepository(
    ref.watch(databaseProvider),
    ref.watch(profileRepositoryProvider),
    ref.watch(accountRepositoryProvider),
  ),
);

final Provider<PurchasesRepository> purchasesRepositoryProvider =
    Provider<PurchasesRepository>(
  (Ref ref) => PurchasesRepository(
    ref.watch(databaseProvider),
    ref.watch(profileRepositoryProvider),
    ref.watch(accountRepositoryProvider),
  ),
);

final Provider<PaymentsRepository> paymentsRepositoryProvider =
    Provider<PaymentsRepository>((Ref ref) => PaymentsRepository(ref.watch(databaseProvider)));

final Provider<ExpensesRepository> expensesRepositoryProvider =
    Provider<ExpensesRepository>((Ref ref) => ExpensesRepository(ref.watch(databaseProvider)));

final Provider<InventoryRepository> inventoryRepositoryProvider =
    Provider<InventoryRepository>((Ref ref) => InventoryRepository(ref.watch(databaseProvider)));

final Provider<ReportsRepository> reportsRepositoryProvider =
    Provider<ReportsRepository>((Ref ref) => ReportsRepository(ref.watch(databaseProvider)));

final Provider<DashboardRepository> dashboardRepositoryProvider =
    Provider<DashboardRepository>(
  (Ref ref) => DashboardRepository(
    db: ref.watch(databaseProvider),
    sales: ref.watch(salesRepositoryProvider),
    expenses: ref.watch(expensesRepositoryProvider),
    inventory: ref.watch(inventoryRepositoryProvider),
    accounts: ref.watch(accountRepositoryProvider),
  ),
);

final Provider<ExportService> exportServiceProvider =
    Provider<ExportService>((Ref ref) => const ExportService());

final Provider<BackupService> backupServiceProvider =
    Provider<BackupService>((Ref ref) => BackupService(ref.watch(sessionProvider)));

// -----------------------------------------------------------------------------
// Profile / theme / locale
// -----------------------------------------------------------------------------

/// Persisted business profile and preferences. Theme and language are stored in
/// the same row so they survive an app restart.
class ProfileController extends AsyncNotifier<BusinessProfile> {
  @override
  Future<BusinessProfile> build() => ref.read(profileRepositoryProvider).load();

  Future<void> persist(BusinessProfile profile) async {
    await ref.read(profileRepositoryProvider).save(profile);
    state = AsyncData(profile);
    ref.read(unlockedProvider.notifier).state = true;
  }

  /// Reads the profile again after it came from another device. The app stays unlocked.
  Future<void> reload() async {
    final BusinessProfile profile = await ref.read(profileRepositoryProvider).load();
    if (state.hasValue) state = AsyncData(profile);
  }

  BusinessProfile get _current => state.valueOrNull ?? const BusinessProfile();

  Future<void> setThemeMode(ThemeMode mode) =>
      persist(_current.copyWith(themeMode: mode));

  Future<void> setLocale(String languageCode) =>
      persist(_current.copyWith(localeCode: languageCode));

  Future<void> completeOnboarding(BusinessProfile profile) =>
      persist(profile.copyWith(setupComplete: true));

  Future<void> setPin(String pin) async {
    final String salt = _randomSalt();
    await persist(
      _current.copyWith(pinSalt: salt, pinHash: _hash(pin, salt)),
    );
  }

  Future<void> removePin() async {
    await persist(_current.copyWith(clearPin: true));
  }

  bool verifyPin(String pin) {
    final BusinessProfile profile = _current;
    if (!profile.hasPin) return true;
    return _hash(pin, profile.pinSalt ?? '') == profile.pinHash;
  }

  static String _hash(String pin, String salt) =>
      sha256.convert(utf8.encode('$salt::$pin')).toString();

  static String _randomSalt() {
    final Random random = Random.secure();
    final List<int> bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return base64Url.encode(bytes);
  }
}

final AsyncNotifierProvider<ProfileController, BusinessProfile> profileProvider =
    AsyncNotifierProvider<ProfileController, BusinessProfile>(ProfileController.new);

final Provider<ThemeMode> themeModeProvider = Provider<ThemeMode>((Ref ref) {
  return ref.watch(profileProvider).valueOrNull?.themeMode ?? ThemeMode.system;
});

final Provider<Locale> localeProvider = Provider<Locale>((Ref ref) {
  return ref.watch(profileProvider).valueOrNull?.locale ?? const Locale('en');
});

/// App-lock session state (not persisted: a restart always re-locks).
final StateProvider<bool> unlockedProvider = StateProvider<bool>((Ref ref) => false);

/// Business profile plus the currency formatting settings.
final Provider<BusinessProfile> profileValueProvider = Provider<BusinessProfile>(
  (Ref ref) => ref.watch(profileProvider).valueOrNull ?? const BusinessProfile(),
);
