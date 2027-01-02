import 'dart:typed_data';

import 'package:drift/drift.dart' show Variable;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/database/app_database.dart';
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
import '../../shared/widgets/page_header.dart';
import '../../shared/widgets/states.dart';
import '../accounts/account.dart';
import '../invoices/document_pdf_service.dart';
import '../payments/payment_dialog.dart';
import 'sale.dart';

class SaleDetailScreen extends ConsumerStatefulWidget {
  const SaleDetailScreen({super.key, required this.saleId});

  final int saleId;

  @override
  ConsumerState<SaleDetailScreen> createState() => _SaleDetailScreenState();
}

class _SaleDetailScreenState extends ConsumerState<SaleDetailScreen> {
  late Future<_SaleBundle> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_SaleBundle> _load() async {
    final repo = ref.read(salesRepositoryProvider);
    final Sale? sale = await repo.byId(widget.saleId);
    if (sale == null) throw const AppException(ErrorCodes.notFound);
    final AppDatabase db = ref.read(databaseProvider);
    final List<Map<String, Object?>> payments = await db.selectRows(
      '''
      SELECT p.*, a.name AS account_name FROM payments p
      LEFT JOIN accounts a ON a.id = p.account_id
      WHERE p.sale_id = ? ORDER BY p.occurred_at DESC
      ''',
      variables: <Variable<Object>>[Variable<int>(widget.saleId)],
    );
    final int returned = await db.scalarInt(
      'SELECT COALESCE(SUM(total_minor), 0) AS value FROM sales_returns WHERE sale_id = ?',
      variables: <Variable<Object>>[Variable<int>(widget.saleId)],
    );
    return _SaleBundle(sale: sale, payments: payments, returnedMinor: returned);
  }

  Future<void> _reload() async {
    setState(() => _future = _load());
    await _future;
  }

  Future<void> _print(Sale sale) async {
    final BusinessProfile profile = ref.read(profileValueProvider);
    try {
      final Uint8List bytes = await DocumentPdfService.saleInvoice(
        sale: sale,
        profile: profile,
      );
      final bool ok = await DocumentActions.printPdf(
        bytes: bytes,
        name: sale.invoiceNo,
      );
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

  Future<void> _delete(Sale sale) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool confirmed = await showConfirmDialog(
      context,
      title: l10n.t('sales.deleteTitle'),
      message: l10n.t('sales.deleteBody'),
      confirmLabel: l10n.t('common.delete'),
      cancelLabel: l10n.t('common.cancel'),
    );
    if (!confirmed || !mounted) return;
    try {
      await ref.read(salesRepositoryProvider).delete(sale.id);
      if (mounted) {
        showAppSnack(context, l10n.t('common.deleted'));
        context.go('/sales');
      }
    } catch (error) {
      if (mounted) showAppSnack(context, describeError(context, error), error: true);
    }
  }

  Future<void> _return(Sale sale) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<Account> accounts = await ref.read(accountRepositoryProvider).all();
    if (!mounted) return;
    final List<TextEditingController> controllers =
        List<TextEditingController>.generate(
      sale.items.length,
      (_) => TextEditingController(text: '0'),
    );
    final int? returnId = await showDialog<int>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(l10n.t('sales.returnTitle')),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(l10n.t('sales.returnHint'),
                  style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: AppSpacing.md),
              for (int i = 0; i < sale.items.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          '${sale.items[i].description} · ${sale.items[i].quantity.toStringAsFixed(2)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      SizedBox(
                        width: 90,
                        child: TextField(
                          controller: controllers[i],
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Qty'),
                        ),
                      ),
                    ],
                  ),
                ),
              if (accounts.isNotEmpty)
                Text(
                  '${l10n.t('sales.refundAccount')}: ${accounts.first.name}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.t('common.cancel')),
          ),
          FilledButton(
            onPressed: () async {
              final Map<int, double> quantities = <int, double>{};
              for (int i = 0; i < sale.items.length; i++) {
                final double value =
                    double.tryParse(controllers[i].text.trim()) ?? 0;
                if (value > 0) quantities[sale.items[i].id] = value;
              }
              try {
                final int id = await ref.read(salesRepositoryProvider).createReturn(
                      saleId: sale.id,
                      quantitiesByItemId: quantities,
                      accountId: accounts.isEmpty ? null : accounts.first.id,
                    );
                if (context.mounted) Navigator.of(context).pop(id);
              } catch (error) {
                if (context.mounted) {
                  showAppSnack(context, describeError(context, error), error: true);
                }
              }
            },
            child: Text(l10n.t('common.save')),
          ),
        ],
      ),
    );
    for (final TextEditingController controller in controllers) {
      controller.dispose();
    }
    if (returnId != null && mounted) {
      await _reload();
      if (mounted) showAppSnack(context, l10n.t('sales.returnSaved'));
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

    return FutureBuilder<_SaleBundle>(
      future: _future,
      builder: (BuildContext context, AsyncSnapshot<_SaleBundle> snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingState();
        }
        if (snapshot.hasError || snapshot.data == null) {
          return ErrorState(
            message: l10n.t('errors.invoiceMissing'),
            onRetry: _reload,
            retryLabel: l10n.t('app.retry'),
          );
        }
        final _SaleBundle bundle = snapshot.data!;
        final Sale sale = bundle.sale;
        return ListView(
          padding: context.pagePadding,
          children: <Widget>[
            PageHeader(
              title: sale.invoiceNo,
              subtitle:
                  '${sale.customerName ?? l10n.t('sales.walkIn')} · ${DateFormats.date(sale.date, months: l10n.shortMonths)}',
              actions: <Widget>[
                OutlinedButton.icon(
                  onPressed: () => context.go('/sales'),
                  icon: const Icon(Icons.arrow_back_rounded, size: 16),
                  label: Text(l10n.t('common.back')),
                ),
                OutlinedButton.icon(
                  onPressed: () => _return(sale),
                  icon: const Icon(Icons.assignment_return_rounded, size: 16),
                  label: Text(l10n.t('common.return')),
                ),
                OutlinedButton.icon(
                  onPressed: () => _print(sale),
                  icon: const Icon(Icons.print_rounded, size: 16),
                  label: Text(l10n.t('sales.printInvoice')),
                ),
                FilledButton.icon(
                  onPressed: sale.dueMinor <= 0
                      ? null
                      : () async {
                          final bool? saved = await showRecordPaymentDialog(
                            context,
                            partyType: 'customer',
                            partyId: sale.customerId ?? 0,
                            partyName: sale.customerName ?? l10n.t('sales.walkIn'),
                            saleId: sale.id,
                            reference: sale.invoiceNo,
                            amountDueMinor: sale.dueMinor,
                          );
                          if (saved == true && mounted) await _reload();
                        },
                  icon: const Icon(Icons.payments_outlined, size: 16),
                  label: Text(l10n.t('sales.addPayment')),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            context.useCompactTables
                ? Column(
                    children: <Widget>[
                      _summaryCard(sale, bundle, money, l10n, palette),
                      const SizedBox(height: AppSpacing.lg),
                      _itemsCard(sale, money, l10n),
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(flex: 3, child: _itemsCard(sale, money, l10n)),
                      const SizedBox(width: AppSpacing.lg),
                      Expanded(
                        flex: 2,
                        child: _summaryCard(sale, bundle, money, l10n, palette),
                      ),
                    ],
                  ),
            const SizedBox(height: AppSpacing.lg),
            ArvionCard(
              title: l10n.t('customers.payments'),
              child: DataTableView<Map<String, Object?>>(
                rows: bundle.payments,
                emptyMessage: l10n.t('payments.empty'),
                mobileTitle: (Map<String, Object?> row) =>
                    money(row.intOf('amount_minor')),
                columns: <TableColumnSpec<Map<String, Object?>>>[
                  TableColumnSpec<Map<String, Object?>>(
                    label: l10n.t('common.date'),
                    flex: 2,
                    cell: (BuildContext context, Map<String, Object?> row) => Text(
                      DateFormats.date(
                        DateTime.fromMillisecondsSinceEpoch(row.intOf('occurred_at')),
                        months: l10n.shortMonths,
                      ),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  TableColumnSpec<Map<String, Object?>>(
                    label: l10n.t('common.account'),
                    flex: 2,
                    cell: (BuildContext context, Map<String, Object?> row) =>
                        Text(row.stringOf('account_name')),
                  ),
                  TableColumnSpec<Map<String, Object?>>(
                    label: l10n.t('common.method'),
                    flex: 2,
                    cell: (BuildContext context, Map<String, Object?> row) => Text(
                      row.stringOf('method'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  TableColumnSpec<Map<String, Object?>>(
                    label: l10n.t('common.amount'),
                    flex: 2,
                    align: Alignment.centerRight,
                    cell: (BuildContext context, Map<String, Object?> row) => Text(
                      money(row.intOf('amount_minor')),
                      style: TextStyle(color: palette.success),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _delete(sale),
                icon: Icon(Icons.delete_outline_rounded, size: 16, color: palette.error),
                label: Text(
                  l10n.t('common.delete'),
                  style: TextStyle(color: palette.error),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _itemsCard(Sale sale, String Function(int) money, AppLocalizations l10n) {
    return ArvionCard(
      title: l10n.t('sales.items'),
      child: DataTableView<SaleItem>(
        rows: sale.items,
        emptyMessage: l10n.t('common.noData'),
        mobileTitle: (SaleItem item) => item.description,
        mobileSubtitle: (SaleItem item) =>
            '${item.quantity.toStringAsFixed(2)} × ${money(item.unitPriceMinor)}',
        columns: <TableColumnSpec<SaleItem>>[
          TableColumnSpec<SaleItem>(
            label: l10n.t('doc.description'),
            flex: 3,
            cell: (BuildContext context, SaleItem item) => Text(item.description),
          ),
          TableColumnSpec<SaleItem>(
            label: l10n.t('doc.qty'),
            flex: 1,
            align: Alignment.centerRight,
            cell: (BuildContext context, SaleItem item) =>
                Text(item.quantity.toStringAsFixed(2)),
          ),
          TableColumnSpec<SaleItem>(
            label: l10n.t('doc.rate'),
            flex: 2,
            align: Alignment.centerRight,
            cell: (BuildContext context, SaleItem item) =>
                Text(money(item.unitPriceMinor)),
          ),
          TableColumnSpec<SaleItem>(
            label: l10n.t('doc.lineTotal'),
            flex: 2,
            align: Alignment.centerRight,
            cell: (BuildContext context, SaleItem item) => Text(
              money(item.lineTotalMinor),
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryCard(
    Sale sale,
    _SaleBundle bundle,
    String Function(int) money,
    AppLocalizations l10n,
    AppPalette palette,
  ) {
    Widget row(String label, String value, {bool bold = false, Color? color}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: color ?? palette.textSecondary,
                  ),
            ),
            Text(
              value,
              style: (bold
                      ? Theme.of(context).textTheme.titleMedium
                      : Theme.of(context).textTheme.bodyMedium)
                  ?.copyWith(color: color),
            ),
          ],
        ),
      );
    }

    return ArvionCard(
      title: l10n.t('common.summary'),
      trailing: StatusChip(
        label: l10n.t('status.${sale.status}'),
        color: StatusChip.colorOf(context, sale.status),
      ),
      child: Column(
        children: <Widget>[
          row(l10n.t('common.subtotal'), money(sale.subtotalMinor)),
          if (sale.discountMinor > 0)
            row(l10n.t('common.discount'), '- ${money(sale.discountMinor)}'),
          if (sale.taxMinor > 0) row(l10n.t('common.tax'), money(sale.taxMinor)),
          Divider(color: palette.divider, height: 18),
          row(l10n.t('common.total'), money(sale.totalMinor), bold: true),
          row(l10n.t('common.paid'), money(sale.paidMinor)),
          row(l10n.t('common.due'), money(sale.dueMinor),
              bold: true, color: palette.error),
          if (bundle.returnedMinor > 0)
            row(l10n.t('common.return'), '- ${money(bundle.returnedMinor)}'),
          Divider(color: palette.divider, height: 18),
          row(l10n.t('common.profit'), money(sale.profitMinor),
              color: palette.success),
          if (sale.note.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                sale.note,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SaleBundle {
  const _SaleBundle({
    required this.sale,
    required this.payments,
    required this.returnedMinor,
  });

  final Sale sale;
  final List<Map<String, Object?>> payments;
  final int returnedMinor;
}
