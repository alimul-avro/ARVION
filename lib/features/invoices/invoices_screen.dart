import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_exception.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/models/business_profile.dart';
import '../../core/providers.dart';
import '../../core/services/document_actions.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/money.dart';
import '../../shared/layout/responsive.dart';
import '../../shared/widgets/arvion_card.dart';
import '../../shared/widgets/data_table.dart';
import '../../shared/widgets/dialogs.dart';
import '../../shared/widgets/fields.dart';
import '../../shared/widgets/page_header.dart';
import '../../shared/widgets/states.dart';
import '../sales/sale.dart';
import 'document_pdf_service.dart';

/// Invoice register with one-click PDF/print for each document.
class InvoicesScreen extends ConsumerStatefulWidget {
  const InvoicesScreen({super.key});

  @override
  ConsumerState<InvoicesScreen> createState() => _InvoicesScreenState();
}

class _InvoicesScreenState extends ConsumerState<InvoicesScreen> {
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

  Future<void> _print(Sale sale) async {
    final BusinessProfile profile = ref.read(profileValueProvider);
    try {
      final Uint8List bytes =
          await DocumentPdfService.saleInvoice(sale: sale, profile: profile);
      final bool ok =
          await DocumentActions.printPdf(bytes: bytes, name: sale.invoiceNo);
      if (!ok && mounted) {
        await ref.read(exportServiceProvider).saveWithPicker(
              bytes: bytes,
              fileName: '${sale.invoiceNo}.pdf',
              extensions: <String>['pdf'],
            );
      }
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
          title: l10n.t('nav.invoices'),
          subtitle: l10n.t('sales.subtitle'),
          actions: <Widget>[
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
                onTap: (Sale row) => context.go('/sales/${row.id}'),
                mobileTitle: (Sale row) => row.invoiceNo,
                mobileSubtitle: (Sale row) => money(row.totalMinor),
                mobileTrailing: (Sale row) => IconButton(
                  onPressed: () => _print(row),
                  icon: const Icon(Icons.print_outlined, size: 18),
                ),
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
                    label: l10n.t('common.status'),
                    flex: 2,
                    align: Alignment.centerRight,
                    cell: (BuildContext context, Sale row) => StatusChip(
                      label: l10n.t('status.${row.status}'),
                      color: StatusChip.colorOf(context, row.status),
                    ),
                  ),
                  TableColumnSpec<Sale>(
                    label: l10n.t('common.actions'),
                    flex: 1,
                    align: Alignment.centerRight,
                    cell: (BuildContext context, Sale row) => IconButton(
                      tooltip: l10n.t('sales.printInvoice'),
                      onPressed: () => _print(row),
                      icon: Icon(Icons.print_outlined,
                          size: 17, color: palette.textSecondary),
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
