import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/models/business_profile.dart';
import '../../core/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/money.dart';
import '../../shared/layout/responsive.dart';
import '../../shared/widgets/arvion_card.dart';
import '../../shared/widgets/data_table.dart';
import '../../shared/widgets/dialogs.dart';
import '../../shared/widgets/fields.dart';
import '../../shared/widgets/page_header.dart';
import '../../shared/widgets/states.dart';
import 'master_data_dialog.dart';
import 'product.dart';
import 'product_form_dialog.dart';

class ProductsScreen extends ConsumerStatefulWidget {
  const ProductsScreen({super.key});

  @override
  ConsumerState<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends ConsumerState<ProductsScreen> {
  late Future<List<Product>> _future;
  final TextEditingController _search = TextEditingController();
  String _query = '';
  bool _lowStockOnly = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Product>> _load() => ref.read(productRepositoryProvider).search(
        query: _query,
        lowStockOnly: _lowStockOnly,
      );

  Future<void> _reload() async {
    setState(() => _future = _load());
    await _future;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _openForm([Product? product]) async {
    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => ProductFormDialog(product: product),
    );
    if (saved == true && mounted) {
      await _reload();
      if (mounted) {
        showAppSnack(context, AppLocalizations.of(context).t('products.saved'));
      }
    }
  }

  Future<void> _delete(Product product) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool confirmed = await showConfirmDialog(
      context,
      title: l10n.t('products.deleteTitle'),
      message: l10n.t('products.deleteBody'),
      confirmLabel: l10n.t('common.delete'),
      cancelLabel: l10n.t('common.cancel'),
    );
    if (!confirmed || !mounted) return;
    try {
      await ref.read(productRepositoryProvider).delete(product.id!);
      await _reload();
      if (mounted) showAppSnack(context, l10n.t('common.deleted'));
    } catch (error) {
      if (mounted) showAppSnack(context, describeError(context, error), error: true);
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

    return ListView(
      padding: context.pagePadding,
      children: <Widget>[
        PageHeader(
          title: l10n.t('products.title'),
          subtitle: l10n.t('products.subtitle'),
          actions: <Widget>[
            OutlinedButton.icon(
              onPressed: () async {
                await showMasterDataDialog(context, kind: MasterKind.category);
                await _reload();
              },
              icon: const Icon(Icons.category_outlined, size: 16),
              label: Text(l10n.t('products.categories')),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                await showMasterDataDialog(context, kind: MasterKind.unit);
                await _reload();
              },
              icon: const Icon(Icons.straighten_rounded, size: 16),
              label: Text(l10n.t('products.units')),
            ),
            FilledButton.icon(
              onPressed: () => _openForm(),
              icon: const Icon(Icons.add_rounded, size: 16),
              label: Text(l10n.t('products.add')),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        ArvionCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: FutureBuilder<List<Product>>(
            future: _future,
            builder: (BuildContext context, AsyncSnapshot<List<Product>> snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const LoadingState();
              }
              if (snapshot.hasError) {
                return ErrorState(
                  message: l10n.t('errors.database'),
                  onRetry: _reload,
                  retryLabel: l10n.t('app.retry'),
                );
              }
              final List<Product> rows = snapshot.data ?? <Product>[];
              return DataTableView<Product>(
                rows: rows,
                emptyMessage: l10n.t('products.empty'),
                emptyAction: FilledButton(
                  onPressed: () => _openForm(),
                  child: Text(l10n.t('products.add')),
                ),
                onTap: (Product row) => _openForm(row),
                mobileTitle: (Product row) => row.name,
                mobileSubtitle: (Product row) =>
                    row.sku.isEmpty ? (row.categoryName ?? '') : row.sku,
                header: Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      SearchBox(
                        hint: l10n.t('products.searchHint'),
                        width: 320,
                        controller: _search,
                        onChanged: (String value) async {
                          _query = value;
                          await _reload();
                        },
                      ),
                      FilterChip(
                        label: Text(l10n.t('products.lowStockOnly')),
                        selected: _lowStockOnly,
                        onSelected: (bool value) async {
                          setState(() => _lowStockOnly = value);
                          await _reload();
                        },
                      ),
                      Text(
                        '${rows.length} ${l10n.t('common.items')}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                columns: <TableColumnSpec<Product>>[
                  TableColumnSpec<Product>(
                    label: l10n.t('common.name'),
                    flex: 3,
                    cell: (BuildContext context, Product row) => Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(row.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                              if (row.sku.isNotEmpty)
                                Text(
                                  row.sku,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(fontSize: 11),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  TableColumnSpec<Product>(
                    label: l10n.t('common.category'),
                    flex: 2,
                    cell: (BuildContext context, Product row) => Text(
                      row.categoryName ?? '—',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  TableColumnSpec<Product>(
                    label: l10n.t('products.currentStock'),
                    flex: 2,
                    align: Alignment.centerRight,
                    cell: (BuildContext context, Product row) {
                      if (row.isService) {
                        return Text('—', style: Theme.of(context).textTheme.bodySmall);
                      }
                      final Color color = row.isOutOfStock
                          ? palette.error
                          : row.isLowStock
                              ? palette.warning
                              : palette.textPrimary;
                      return Text(
                        '${row.currentStock.toStringAsFixed(row.currentStock % 1 == 0 ? 0 : 2)} ${row.unitShortName ?? ''}',
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(color: color),
                      );
                    },
                  ),
                  TableColumnSpec<Product>(
                    label: l10n.t('products.salePrice'),
                    flex: 2,
                    align: Alignment.centerRight,
                    cell: (BuildContext context, Product row) => Text(
                      money(row.salePriceMinor),
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  TableColumnSpec<Product>(
                    label: l10n.t('common.actions'),
                    flex: 1,
                    align: Alignment.centerRight,
                    cell: (BuildContext context, Product row) => PopupMenuButton<String>(
                      icon: const Icon(Icons.more_horiz_rounded, size: 18),
                      onSelected: (String value) {
                        if (value == 'edit') _openForm(row);
                        if (value == 'delete') _delete(row);
                      },
                      itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                        PopupMenuItem<String>(
                          value: 'edit',
                          child: Text(l10n.t('common.edit')),
                        ),
                        PopupMenuItem<String>(
                          value: 'delete',
                          child: Text(l10n.t('common.delete')),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
