import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/models/business_profile.dart';
import '../../core/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/money.dart';
import '../../shared/layout/responsive.dart';
import '../../shared/widgets/arvion_card.dart';
import '../../shared/widgets/data_table.dart';
import '../../shared/widgets/dialogs.dart';
import '../../shared/widgets/page_header.dart';
import '../../shared/widgets/stat_tile.dart';
import '../../shared/widgets/states.dart';
import '../products/product.dart';
import 'inventory_repository.dart';
import 'stock_adjust_dialog.dart';

class InventoryScreen extends ConsumerStatefulWidget {
  const InventoryScreen({super.key});

  @override
  ConsumerState<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends ConsumerState<InventoryScreen> {
  late Future<_InventoryData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_InventoryData> _load() async {
    final repo = ref.read(inventoryRepositoryProvider);
    return _InventoryData(
      movements: await repo.ledger(limit: 200),
      lowStock: await repo.lowStock(),
      valuationMinor: await repo.valuationMinor(),
      trackedItems: await repo.trackedItemCount(),
    );
  }

  Future<void> _reload() async {
    setState(() => _future = _load());
    await _future;
  }

  Future<void> _adjust() async {
    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => const StockAdjustDialog(),
    );
    if (saved == true && mounted) {
      await _reload();
      if (mounted) {
        showAppSnack(context, AppLocalizations.of(context).t('inventory.saved'));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.reloadAfterSync(_load, (loaded) => setState(() => _future = loaded));
    final AppLocalizations l10n = AppLocalizations.of(context);
    final BusinessProfile profile = ref.watch(profileValueProvider);
    final AppPalette palette = context.palette;

    String money(int minor) => MoneyFormat.format(
          minor,
          symbol: profile.currencySymbol,
          decimals: profile.currencyDecimals,
        );

    return FutureBuilder<_InventoryData>(
      future: _future,
      builder: (BuildContext context, AsyncSnapshot<_InventoryData> snapshot) {
        final _InventoryData? data = snapshot.data;
        return ListView(
          padding: context.pagePadding,
          children: <Widget>[
            PageHeader(
              title: l10n.t('inventory.title'),
              subtitle: l10n.t('inventory.subtitle'),
              actions: <Widget>[
                OutlinedButton.icon(
                  onPressed: _reload,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: Text(l10n.t('common.refresh')),
                ),
                FilledButton.icon(
                  onPressed: _adjust,
                  icon: const Icon(Icons.tune_rounded, size: 16),
                  label: Text(l10n.t('inventory.adjust')),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            if (snapshot.connectionState == ConnectionState.waiting)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.huge),
                child: LoadingState(),
              )
            else if (snapshot.hasError)
              ErrorState(
                message: l10n.t('errors.database'),
                onRetry: _reload,
                retryLabel: l10n.t('app.retry'),
              )
            else if (data != null) ...<Widget>[
              ResponsiveGrid(
                minItemWidth: 200,
                children: <Widget>[
                  StatTile(
                    label: l10n.t('inventory.totalItems'),
                    value: '${data.trackedItems}',
                    icon: Icons.inventory_2_outlined,
                    accent: palette.primary,
                  ),
                  StatTile(
                    label: l10n.t('inventory.stockValue'),
                    value: money(data.valuationMinor),
                    icon: Icons.account_balance_wallet_outlined,
                    accent: palette.secondary,
                  ),
                  StatTile(
                    label: l10n.t('inventory.lowStock'),
                    value: '${data.lowStock.length}',
                    icon: Icons.warning_amber_rounded,
                    accent: palette.warning,
                    onTap: _adjust,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              ArvionCard(
                title: l10n.t('inventory.lowStock'),
                child: DataTableView<Product>(
                  rows: data.lowStock,
                  emptyMessage: l10n.t('dashboard.allGood'),
                  mobileTitle: (Product row) => row.name,
                  columns: <TableColumnSpec<Product>>[
                    TableColumnSpec<Product>(
                      label: l10n.t('common.name'),
                      flex: 3,
                      cell: (BuildContext context, Product row) => Text(row.name),
                    ),
                    TableColumnSpec<Product>(
                      label: l10n.t('products.currentStock'),
                      flex: 2,
                      align: Alignment.centerRight,
                      cell: (BuildContext context, Product row) => Text(
                        row.currentStock.toStringAsFixed(2),
                        style: TextStyle(
                          color: row.currentStock <= 0
                              ? palette.error
                              : palette.warning,
                        ),
                      ),
                    ),
                    TableColumnSpec<Product>(
                      label: l10n.t('products.minStock'),
                      flex: 2,
                      align: Alignment.centerRight,
                      cell: (BuildContext context, Product row) =>
                          Text(row.minStock.toStringAsFixed(0)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              ArvionCard(
                title: l10n.t('inventory.ledger'),
                child: DataTableView<StockMovement>(
                  rows: data.movements,
                  emptyMessage: l10n.t('inventory.empty'),
                  mobileTitle: (StockMovement row) => row.productName,
                  mobileSubtitle: (StockMovement row) =>
                      DateFormats.date(row.date, months: l10n.shortMonths),
                  columns: <TableColumnSpec<StockMovement>>[
                    TableColumnSpec<StockMovement>(
                      label: l10n.t('common.date'),
                      flex: 2,
                      cell: (BuildContext context, StockMovement row) => Text(
                        DateFormats.date(row.date, months: l10n.shortMonths),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    TableColumnSpec<StockMovement>(
                      label: l10n.t('common.item'),
                      flex: 3,
                      cell: (BuildContext context, StockMovement row) =>
                          Text(row.productName),
                    ),
                    TableColumnSpec<StockMovement>(
                      label: l10n.t('common.type'),
                      flex: 2,
                      cell: (BuildContext context, StockMovement row) => Text(
                        row.type.replaceAll('_', ' '),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    TableColumnSpec<StockMovement>(
                      label: l10n.t('common.quantity'),
                      flex: 2,
                      align: Alignment.centerRight,
                      cell: (BuildContext context, StockMovement row) => Text(
                        '${row.isInflow ? '+' : ''}${row.quantity.toStringAsFixed(2)}',
                        style: TextStyle(
                          color: row.isInflow ? palette.success : palette.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    TableColumnSpec<StockMovement>(
                      label: l10n.t('common.notes'),
                      flex: 3,
                      cell: (BuildContext context, StockMovement row) => Text(
                        row.note.isEmpty ? '—' : row.note,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xxl),
          ],
        );
      },
    );
  }
}

class _InventoryData {
  const _InventoryData({
    required this.movements,
    required this.lowStock,
    required this.valuationMinor,
    required this.trackedItems,
  });

  final List<StockMovement> movements;
  final List<Product> lowStock;
  final int valuationMinor;
  final int trackedItems;
}
