import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/models/business_profile.dart';
import '../../core/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/money.dart';
import '../products/product.dart';
import '../../shared/layout/responsive.dart';
import '../../shared/widgets/arvion_card.dart';
import '../../shared/widgets/page_header.dart';
import '../../shared/widgets/stat_tile.dart';
import '../../shared/widgets/states.dart';
import 'dashboard_repository.dart';
import 'widgets/sales_trend_chart.dart';

/// 0 = this month, 1 = last 30 days, 2 = this year.
final AutoDisposeFutureProviderFamily<DashboardData, int> dashboardProvider =
    FutureProvider.autoDispose.family<DashboardData, int>((Ref ref, int range) {
  ref.listen(syncRevisionProvider, (_, __) => ref.invalidateSelf());
  final DateTime now = DateTime.now();
  final DateTime from = switch (range) {
    0 => DateFormats.startOfMonth(now),
    1 => DateFormats.startOfDay(now.subtract(const Duration(days: 29))),
    _ => DateFormats.startOfYear(now),
  };
  return ref.watch(dashboardRepositoryProvider).load(from: from, to: now);
});

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  int _range = 0;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final BusinessProfile profile = ref.watch(profileValueProvider);
    final AsyncValue<DashboardData> data = ref.watch(dashboardProvider(_range));

    String money(int minor) => MoneyFormat.format(
          minor,
          symbol: profile.currencySymbol,
          decimals: profile.currencyDecimals,
        );

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(dashboardProvider(_range)),
      child: ListView(
        padding: context.pagePadding,
        children: <Widget>[
          PageHeader(
            title: l10n.t('dashboard.title'),
            subtitle: l10n.t('dashboard.subtitle'),
            actions: <Widget>[
              _PeriodSelector(
                value: _range,
                onChanged: (int value) => setState(() => _range = value),
              ),
              OutlinedButton.icon(
                onPressed: () => context.go('/sales/new'),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: Text(l10n.t('sales.new')),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          data.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.huge),
              child: LoadingState(),
            ),
            error: (Object error, StackTrace stack) => ArvionCard(
              child: ErrorState(
                message: l10n.t('errors.database'),
                onRetry: () => ref.invalidate(dashboardProvider(_range)),
                retryLabel: l10n.t('app.retry'),
              ),
            ),
            data: (DashboardData value) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  ResponsiveGrid(
                    minItemWidth: 210,
                    children: <Widget>[
                      StatTile(
                        label: l10n.t('dashboard.sales'),
                        value: money(value.salesMinor),
                        icon: Icons.point_of_sale_rounded,
                        accent: palette.primary,
                        caption: '${value.salesCount} ${l10n.t('nav.invoices')}',
                        onTap: () => context.go('/sales'),
                      ),
                      StatTile(
                        label: l10n.t('dashboard.purchase'),
                        value: money(value.purchasesMinor),
                        icon: Icons.shopping_bag_rounded,
                        accent: palette.accent,
                        onTap: () => context.go('/purchases'),
                      ),
                      StatTile(
                        label: l10n.t('dashboard.profit'),
                        value: money(value.netProfitMinor),
                        icon: Icons.trending_up_rounded,
                        accent: palette.secondary,
                        caption: '${l10n.t('common.expense')}: ${money(value.expensesMinor)}',
                      ),
                      StatTile(
                        label: l10n.t('dashboard.dues'),
                        value: money(value.customerDuesMinor),
                        icon: Icons.receipt_long_rounded,
                        accent: palette.error,
                        caption:
                            '${l10n.t('dashboard.supplierDues')}: ${money(value.supplierDuesMinor)}',
                        onTap: () => context.go('/reports'),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  if (context.useCompactTables)
                    Column(
                      children: <Widget>[
                        _trendCard(context, l10n, value, profile),
                        const SizedBox(height: AppSpacing.lg),
                        _recentCard(context, l10n, value, money),
                        const SizedBox(height: AppSpacing.lg),
                        _lowStockCard(context, l10n, value, money),
                        const SizedBox(height: AppSpacing.lg),
                        _balancesCard(context, l10n, value, money),
                      ],
                    )
                  else ...<Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(flex: 3, child: _trendCard(context, l10n, value, profile)),
                        const SizedBox(width: AppSpacing.lg),
                        Expanded(flex: 2, child: _recentCard(context, l10n, value, money)),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(flex: 3, child: _lowStockCard(context, l10n, value, money)),
                        const SizedBox(width: AppSpacing.lg),
                        Expanded(flex: 2, child: _balancesCard(context, l10n, value, money)),
                      ],
                    ),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: AppSpacing.xxl),
        ],
      ),
    );
  }

  Widget _trendCard(
    BuildContext context,
    AppLocalizations l10n,
    DashboardData data,
    BusinessProfile profile,
  ) {
    return ArvionCard(
      title: l10n.t('dashboard.salesTrend'),
      trailing: Text(
        DateFormats.date(data.from),
        style: Theme.of(context).textTheme.labelSmall,
      ),
      child: SalesTrendChart(
        points: data.trend,
        symbol: profile.currencySymbol,
      ),
    );
  }

  Widget _recentCard(
    BuildContext context,
    AppLocalizations l10n,
    DashboardData data,
    String Function(int) money,
  ) {
    final AppPalette palette = context.palette;
    return ArvionCard(
      title: l10n.t('dashboard.recentTransactions'),
      trailing: TextButton(
        onPressed: () => context.go('/sales'),
        child: Text(l10n.t('dashboard.viewAll')),
      ),
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.sm),
      child: data.recent.isEmpty
          ? EmptyState(
              message: l10n.t('dashboard.noSales'),
              icon: Icons.receipt_long_outlined,
              compact: true,
            )
          : Column(
              children: <Widget>[
                for (final RecentActivity activity in data.recent)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: (activity.inflow ? palette.success : palette.error)
                                .withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(AppRadii.sm),
                          ),
                          child: Icon(
                            activity.kind == 'payment'
                                ? Icons.swap_horiz_rounded
                                : activity.inflow
                                    ? Icons.arrow_downward_rounded
                                    : Icons.arrow_upward_rounded,
                            size: 15,
                            color: activity.inflow ? palette.success : palette.error,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                activity.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              Text(
                                '${activity.subtitle} · ${DateFormats.relative(activity.date)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          money(activity.amountMinor),
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                color: activity.inflow ? palette.success : palette.textPrimary,
                              ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _lowStockCard(
    BuildContext context,
    AppLocalizations l10n,
    DashboardData data,
    String Function(int) money,
  ) {
    final AppPalette palette = context.palette;
    return ArvionCard(
      title: l10n.t('dashboard.lowStock'),
      trailing: TextButton(
        onPressed: () => context.go('/inventory'),
        child: Text(l10n.t('dashboard.viewAll')),
      ),
      child: data.lowStock.isEmpty
          ? EmptyState(
              message: l10n.t('dashboard.allGood'),
              icon: Icons.verified_rounded,
              compact: true,
            )
          : Column(
              children: <Widget>[
                for (final Product product in data.lowStock)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            product.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                        StatusChip(
                          label:
                              '${product.currentStock.toStringAsFixed(0)} / ${product.minStock.toStringAsFixed(0)}',
                          color: product.currentStock <= 0
                              ? palette.error
                              : palette.warning,
                        ),
                      ],
                    ),
                  ),
                if (data.lowStockCount > data.lowStock.length)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: Text(
                      l10n.t('dashboard.stockRunning',
                          args: <String, String>{'count': '${data.lowStockCount}'}),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _balancesCard(
    BuildContext context,
    AppLocalizations l10n,
    DashboardData data,
    String Function(int) money,
  ) {
    final AppPalette palette = context.palette;
    return ArvionCard(
      title: l10n.t('nav.accounts'),
      trailing: TextButton(
        onPressed: () => context.go('/accounts'),
        child: Text(l10n.t('dashboard.viewAll')),
      ),
      child: Column(
        children: <Widget>[
          _balanceRow(
            context,
            l10n.t('dashboard.cashBalance'),
            money(data.cashMinor),
            Icons.account_balance_wallet_rounded,
            palette.success,
          ),
          const SizedBox(height: AppSpacing.md),
          _balanceRow(
            context,
            l10n.t('dashboard.bankBalance'),
            money(data.bankMinor),
            Icons.account_balance_rounded,
            palette.primary,
          ),
          const SizedBox(height: AppSpacing.md),
          _balanceRow(
            context,
            l10n.t('dashboard.customerDues'),
            money(data.customerDuesMinor),
            Icons.call_received_rounded,
            palette.warning,
          ),
          const SizedBox(height: AppSpacing.md),
          _balanceRow(
            context,
            l10n.t('dashboard.supplierDues'),
            money(data.supplierDuesMinor),
            Icons.call_made_rounded,
            palette.error,
          ),
        ],
      ),
    );
  }

  Widget _balanceRow(
    BuildContext context,
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Row(
      children: <Widget>[
        Icon(icon, size: 17, color: color),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        Text(value, style: Theme.of(context).textTheme.titleSmall),
      ],
    );
  }
}

class _PeriodSelector extends StatelessWidget {
  const _PeriodSelector({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = context.palette;
    final List<String> labels = <String>[
      l10n.t('common.thisMonth'),
      l10n.t('common.last30'),
      l10n.t('common.thisYear'),
    ];
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: palette.isDark ? palette.elevatedSurface : palette.background,
        borderRadius: BorderRadius.circular(AppRadii.sm),
        border: Border.all(color: palette.border),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (int i = 0; i < labels.length; i++)
              InkWell(
                onTap: () => onChanged(i),
                borderRadius: BorderRadius.circular(AppRadii.xs),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: value == i ? palette.surface : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadii.xs),
                  ),
                  child: Text(
                    labels[i],
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: value == i ? palette.primary : palette.textSecondary,
                          fontWeight: value == i ? FontWeight.w700 : FontWeight.w500,
                        ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
