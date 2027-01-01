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
import '../../shared/layout/responsive.dart';
import '../../shared/widgets/arvion_card.dart';
import '../../shared/widgets/data_table.dart';
import '../../shared/widgets/fields.dart';
import '../../shared/widgets/page_header.dart';
import '../../shared/widgets/states.dart';
import 'purchase.dart';

class PurchasesScreen extends ConsumerStatefulWidget {
  const PurchasesScreen({super.key});

  @override
  ConsumerState<PurchasesScreen> createState() => _PurchasesScreenState();
}

class _PurchasesScreenState extends ConsumerState<PurchasesScreen> {
  late Future<List<Purchase>> _future;
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Purchase>> _load() =>
      ref.read(purchasesRepositoryProvider).list(query: _query, limit: 300);

  Future<void> _reload() async {
    setState(() => _future = _load());
    await _future;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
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
          title: l10n.t('purchases.title'),
          subtitle: l10n.t('purchases.subtitle'),
          actions: <Widget>[
            OutlinedButton.icon(
              onPressed: _reload,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: Text(l10n.t('common.refresh')),
            ),
            FilledButton.icon(
              onPressed: () => context.go('/purchases/new'),
              icon: const Icon(Icons.add_rounded, size: 16),
              label: Text(l10n.t('purchases.new')),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        ArvionCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: FutureBuilder<List<Purchase>>(
            future: _future,
            builder: (BuildContext context, AsyncSnapshot<List<Purchase>> snapshot) {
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
              final List<Purchase> rows = snapshot.data ?? <Purchase>[];
              return DataTableView<Purchase>(
                rows: rows,
                emptyMessage: l10n.t('purchases.empty'),
                emptyAction: FilledButton(
                  onPressed: () => context.go('/purchases/new'),
                  child: Text(l10n.t('purchases.new')),
                ),
                onTap: (Purchase row) => context.go('/purchases/${row.id}'),
                mobileTitle: (Purchase row) => row.billNo,
                mobileSubtitle: (Purchase row) => row.supplierName ?? '—',
                header: Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: SearchBox(
                    hint: l10n.t('app.search'),
                    width: 320,
                    controller: _search,
                    onChanged: (String value) async {
                      _query = value;
                      await _reload();
                    },
                  ),
                ),
                columns: <TableColumnSpec<Purchase>>[
                  TableColumnSpec<Purchase>(
                    label: l10n.t('purchases.billNo'),
                    flex: 2,
                    cell: (BuildContext context, Purchase row) => Text(
                      row.billNo,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  TableColumnSpec<Purchase>(
                    label: l10n.t('common.date'),
                    flex: 2,
                    cell: (BuildContext context, Purchase row) => Text(
                      DateFormats.date(row.date, months: l10n.shortMonths),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  TableColumnSpec<Purchase>(
                    label: l10n.t('purchases.supplier'),
                    flex: 3,
                    cell: (BuildContext context, Purchase row) => Text(
                      row.supplierName ?? '—',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TableColumnSpec<Purchase>(
                    label: l10n.t('common.total'),
                    flex: 2,
                    align: Alignment.centerRight,
                    cell: (BuildContext context, Purchase row) =>
                        Text(money(row.totalMinor)),
                  ),
                  TableColumnSpec<Purchase>(
                    label: l10n.t('common.due'),
                    flex: 2,
                    align: Alignment.centerRight,
                    cell: (BuildContext context, Purchase row) => Text(
                      money(row.dueMinor),
                      style: TextStyle(
                        color: row.dueMinor > 0 ? palette.error : palette.textSecondary,
                      ),
                    ),
                  ),
                  TableColumnSpec<Purchase>(
                    label: l10n.t('common.status'),
                    flex: 2,
                    align: Alignment.centerRight,
                    cell: (BuildContext context, Purchase row) => StatusChip(
                      label: l10n.t('status.${row.status}'),
                      color: StatusChip.colorOf(context, row.status),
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
