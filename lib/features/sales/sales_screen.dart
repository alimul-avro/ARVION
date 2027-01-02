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
import 'sale.dart';

class SalesScreen extends ConsumerStatefulWidget {
  const SalesScreen({super.key});

  @override
  ConsumerState<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends ConsumerState<SalesScreen> {
  late Future<List<Sale>> _future;
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Sale>> _load() =>
      ref.read(salesRepositoryProvider).list(query: _query, limit: 300);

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
          title: l10n.t('sales.title'),
          subtitle: l10n.t('sales.subtitle'),
          actions: <Widget>[
            OutlinedButton.icon(
              onPressed: _reload,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: Text(l10n.t('common.refresh')),
            ),
            FilledButton.icon(
              onPressed: () => context.go('/sales/new'),
              icon: const Icon(Icons.add_rounded, size: 16),
              label: Text(l10n.t('sales.new')),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        ArvionCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: FutureBuilder<List<Sale>>(
            future: _future,
            builder: (BuildContext context, AsyncSnapshot<List<Sale>> snapshot) {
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
              final List<Sale> rows = snapshot.data ?? <Sale>[];
              return DataTableView<Sale>(
                rows: rows,
                emptyMessage: l10n.t('sales.empty'),
                emptyAction: FilledButton(
                  onPressed: () => context.go('/sales/new'),
                  child: Text(l10n.t('sales.new')),
                ),
                onTap: (Sale row) => context.go('/sales/${row.id}'),
                mobileTitle: (Sale row) => row.invoiceNo,
                mobileSubtitle: (Sale row) =>
                    row.customerName ?? l10n.t('sales.walkIn'),
                header: Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: Row(
                    children: <Widget>[
                      Expanded(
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
                      if (rows.isNotEmpty)
                        Text(
                          '${rows.length} ${l10n.t('nav.invoices')}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
                columns: <TableColumnSpec<Sale>>[
                  TableColumnSpec<Sale>(
                    label: l10n.t('sales.invoiceNo'),
                    flex: 2,
                    cell: (BuildContext context, Sale row) => Text(
                      row.invoiceNo,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  TableColumnSpec<Sale>(
                    label: l10n.t('common.date'),
                    flex: 2,
                    cell: (BuildContext context, Sale row) => Text(
                      DateFormats.date(row.date, months: l10n.shortMonths),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  TableColumnSpec<Sale>(
                    label: l10n.t('sales.customer'),
                    flex: 3,
                    cell: (BuildContext context, Sale row) => Text(
                      row.customerName ?? l10n.t('sales.walkIn'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TableColumnSpec<Sale>(
                    label: l10n.t('common.total'),
                    flex: 2,
                    align: Alignment.centerRight,
                    cell: (BuildContext context, Sale row) =>
                        Text(money(row.totalMinor)),
                  ),
                  TableColumnSpec<Sale>(
                    label: l10n.t('common.due'),
                    flex: 2,
                    align: Alignment.centerRight,
                    cell: (BuildContext context, Sale row) => Text(
                      money(row.dueMinor),
                      style: TextStyle(
                        color: row.dueMinor > 0 ? palette.error : palette.textSecondary,
                      ),
                    ),
                  ),
                  TableColumnSpec<Sale>(
                    label: l10n.t('common.status'),
                    flex: 2,
                    align: Alignment.centerRight,
                    cell: (BuildContext context, Sale row) => StatusChip(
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
