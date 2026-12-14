import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/models/business_profile.dart';
import '../core/providers.dart';
import '../features/accounts/accounts_screen.dart';
import '../features/backup_restore/backup_screen.dart';
import '../features/customers/customers_screen.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/expenses/expenses_screen.dart';
import '../features/inventory/inventory_screen.dart';
import '../features/invoices/invoices_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/parties/party_detail_screen.dart';
import '../features/parties/party.dart';
import '../features/payments/payments_screen.dart';
import '../features/products/products_screen.dart';
import '../features/purchases/purchase_detail_screen.dart';
import '../features/purchases/purchase_editor_screen.dart';
import '../features/purchases/purchases_screen.dart';
import '../features/reports/reports_screen.dart';
import '../features/sales/sale_detail_screen.dart';
import '../features/sales/sale_editor_screen.dart';
import '../features/sales/sales_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/suppliers/suppliers_screen.dart';
import 'app_shell.dart';

/// Notifies GoRouter whenever the profile changes, so the onboarding redirect
/// re-evaluates without rebuilding the router (which would reset navigation).
final Provider<ValueNotifier<int>> routerRefreshProvider =
    Provider<ValueNotifier<int>>((Ref ref) {
  final ValueNotifier<int> notifier = ValueNotifier<int>(0);
  ref.listen<AsyncValue<BusinessProfile>>(profileProvider, (_, __) {
    notifier.value = notifier.value + 1;
  });
  ref.onDispose(notifier.dispose);
  return notifier;
});

final Provider<GoRouter> routerProvider = Provider<GoRouter>((Ref ref) {
  final ValueNotifier<int> refresh = ref.watch(routerRefreshProvider);
  final GoRouter router = GoRouter(
    initialLocation: '/dashboard',
    refreshListenable: refresh,
    redirect: (context, state) {
      final AsyncValue<BusinessProfile> profile = ref.read(profileProvider);
      if (profile.isLoading) return null;
      final bool ready = profile.valueOrNull?.setupComplete ?? false;
      final bool onOnboarding = state.matchedLocation == '/onboarding';
      if (!ready && !onOnboarding) return '/onboarding';
      if (ready && onOnboarding) return '/dashboard';
      return null;
    },
    routes: <RouteBase>[
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => AppShell(
          location: state.matchedLocation,
          child: child,
        ),
        routes: <RouteBase>[
          GoRoute(
            path: '/dashboard',
            builder: (context, state) => const DashboardScreen(),
          ),
          GoRoute(
            path: '/sales',
            builder: (context, state) => const SalesScreen(),
          ),
          GoRoute(
            path: '/sales/new',
            builder: (context, state) => const SaleEditorScreen(),
          ),
          GoRoute(
            path: '/sales/:id',
            builder: (context, state) => SaleDetailScreen(
              saleId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
            ),
          ),
          GoRoute(
            path: '/purchases',
            builder: (context, state) => const PurchasesScreen(),
          ),
          GoRoute(
            path: '/purchases/new',
            builder: (context, state) => const PurchaseEditorScreen(),
          ),
          GoRoute(
            path: '/purchases/:id',
            builder: (context, state) => PurchaseDetailScreen(
              purchaseId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
            ),
          ),
          GoRoute(
            path: '/invoices',
            builder: (context, state) => const InvoicesScreen(),
          ),
          GoRoute(
            path: '/payments',
            builder: (context, state) => const PaymentsScreen(),
          ),
          GoRoute(
            path: '/expenses',
            builder: (context, state) => const ExpensesScreen(),
          ),
          GoRoute(
            path: '/accounts',
            builder: (context, state) => const AccountsScreen(),
          ),
          GoRoute(
            path: '/products',
            builder: (context, state) => const ProductsScreen(),
          ),
          GoRoute(
            path: '/customers',
            builder: (context, state) => const CustomersScreen(),
          ),
          GoRoute(
            path: '/customers/:id',
            builder: (context, state) => PartyDetailScreen(
              kind: PartyKind.customer,
              partyId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
            ),
          ),
          GoRoute(
            path: '/suppliers',
            builder: (context, state) => const SuppliersScreen(),
          ),
          GoRoute(
            path: '/suppliers/:id',
            builder: (context, state) => PartyDetailScreen(
              kind: PartyKind.supplier,
              partyId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
            ),
          ),
          GoRoute(
            path: '/inventory',
            builder: (context, state) => const InventoryScreen(),
          ),
          GoRoute(
            path: '/reports',
            builder: (context, state) => const ReportsScreen(),
          ),
          GoRoute(
            path: '/settings',
            builder: (context, state) => const SettingsScreen(),
          ),
          GoRoute(
            path: '/backup',
            builder: (context, state) => const BackupScreen(),
          ),
          GoRoute(
            path: '/more',
            builder: (context, state) => const MoreScreen(),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
