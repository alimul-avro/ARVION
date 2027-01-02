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
import 'purchase.dart';

class PurchaseDetailScreen extends ConsumerStatefulWidget {
  const PurchaseDetailScreen({super.key, required this.purchaseId});

  final int purchaseId;

  @override
  ConsumerState<PurchaseDetailScreen> createState() =>
      _PurchaseDetailScreenState();
}

class _PurchaseDetailScreenState extends ConsumerState<PurchaseDetailScreen> {
  late Future<_PurchaseBundle> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_PurchaseBundle> _load() async {
    final Purchase? purchase =
        await ref.read(purchasesRepositoryProvider).byId(widget.purchaseId);
    if (purchase == null) throw const AppException(ErrorCodes.notFound);
    final AppDatabase db = ref.read(databaseProvider);
    final List<Map<String, Object?>> payments = await db.selectRows(
      '''
      SELECT p.*, a.name AS account_name FROM payments p
      LEFT JOIN accounts a ON a.id = p.account_id
      WHERE p.purchase_id = ? ORDER BY p.occurred_at DESC
      ''',
      variables: <Variable<Object>>[Variable<int>(widget.purchaseId)],
    );
    return _PurchaseBundle(purchase: purchase, payments: payments);
  }

  Future<void> _reload() async {
    setState(() => _future = _load());
    await _future;
  }

  Future<void> _print(Purchase purchase) async {
    final BusinessProfile profile = ref.read(profileValueProvider);
    try {
      final Uint8List bytes = await DocumentPdfService.purchaseBill(
        purchase: purchase,
        profile: profile,
      );
      final bool ok = await DocumentActions.printPdf(
        bytes: bytes,
        name: purchase.billNo,
      );
      if (!ok && mounted) {
        await ref.read(exportServiceProvider).saveWithPicker(
              bytes: bytes,
              fileName: '${purchase.billNo}.pdf',
              extensions: <String>['pdf'],
            );
      }
    } catch (error) {
      if (mounted) showAppSnack(context, describeError(context, error), error: true);
    }
  }

  Future<void> _return(Purchase purchase) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<Account> accounts = await ref.read(accountRepositoryProvider).all();
    if (!mounted) return;
    final List<TextEditingController> controllers =
        List<TextEditingController>.generate(
      purchase.items.length,
      (_) => TextEditingController(text: '0'),
    );
    final int? created = await showDialog<int>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(l10n.t('purchases.returnTitle')),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < purchase.items.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          '${purchase.items[i].description} · ${purchase.items[i].quantity.toStringAsFixed(2)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      SizedBox(
                        width: 90,
                        child: TextField(
                          controller: controllers[i],
                          keyboardType:
                              const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Qty'),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.t('common.cancel')),
          ),
          FilledButton(
            onPressed: () async {
              final Map<int, double> quantities = <int, double>{};
              for (int i = 0; i < purchase.items.length; i++) {
                final double value =
                    double.tryParse(controllers[i].text.trim()) ?? 0;
                if (value > 0) quantities[purchase.items[i].id] = value;
              }
              try {
                final int id = await ref
                    .read(purchasesRepositoryProvider)
                    .createReturn(
                      purchaseId: purchase.id,
                      quantitiesByItemId: quantities,
                      accountId: accounts.isEmpty ? null : accounts.first.id,
                    );
                if (dialogContext.mounted) Navigator.of(dialogContext).pop(id);
              } catch (error) {
                if (dialogContext.mounted) {
                  showAppSnack(dialogContext, describeError(dialogContext, error),
                      error: true);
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
    if (created != null && mounted) await _reload();
  }

  Future<void> _delete(Purchase purchase) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool confirmed = await showConfirmDialog(
      context,
      title: l10n.t('purchases.deleteTitle'),
      message: l10n.t('purchases.deleteBody'),
      confirmLabel: l10n.t('common.delete'),
      cancelLabel: l10n.t('common.cancel'),
    );
    if (!confirmed || !mounted) return;
    try {
      await ref.read(purchasesRepositoryProvider).delete(purchase.id);
      if (mounted) {
        showAppSnack(context, l10n.t('common.deleted'));
        context.go('/purchases');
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

    return FutureBuilder<_PurchaseBundle>(
      future: _future,
      builder: (BuildContext context, AsyncSnapshot<_PurchaseBundle> snapshot) {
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
        final _PurchaseBundle bundle = snapshot.data!;
        final Purchase purchase = bundle.purchase;
        Widget row(String label, String value, {bool bold = false, Color? color}) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(label,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: color ?? palette.textSecondary)),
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

        return ListView(
          padding: context.pagePadding,
          children: <Widget>[
            PageHeader(
              title: purchase.billNo,
              subtitle:
                  '${purchase.supplierName ?? '—'} · ${DateFormats.date(purchase.date, months: l10n.shortMonths)}',
              actions: <Widget>[
                OutlinedButton.icon(
                  onPressed: () => context.go('/purchases'),
                  icon: const Icon(Icons.arrow_back_rounded, size: 16),
                  label: Text(l10n.t('common.back')),
                ),
                OutlinedButton.icon(
                  onPressed: () => _return(purchase),
                  icon: const Icon(Icons.assignment_return_rounded, size: 16),
                  label: Text(l10n.t('common.return')),
                ),
                OutlinedButton.icon(
                  onPressed: () => _print(purchase),
                  icon: const Icon(Icons.print_rounded, size: 16),
                  label: Text(l10n.t('common.print')),
                ),
                FilledButton.icon(
                  onPressed: purchase.dueMinor <= 0
                      ? null
                      : () async {
                          final bool? saved = await showRecordPaymentDialog(
                            context,
                            partyType: 'supplier',
                            partyId: purchase.supplierId ?? 0,
                            partyName: purchase.supplierName ?? '—',
                            purchaseId: purchase.id,
                            reference: purchase.billNo,
                            amountDueMinor: purchase.dueMinor,
                          );
                          if (saved == true && mounted) await _reload();
                        },
                  icon: const Icon(Icons.payments_outlined, size: 16),
                  label: Text(l10n.t('purchases.payment')),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            context.useCompactTables
                ? Column(
                    children: <Widget>[
                      ArvionCard(
                        title: l10n.t('common.summary'),
                        child: Column(
                          children: <Widget>[
                            row(l10n.t('common.subtotal'), money(purchase.subtotalMinor)),
                            if (purchase.discountMinor > 0)
                              row(l10n.t('common.discount'),
                                  '- ${money(purchase.discountMinor)}'),
                            if (purchase.taxMinor > 0)
                              row(l10n.t('common.tax'), money(purchase.taxMinor)),
                            Divider(color: palette.divider, height: 18),
                            row(l10n.t('common.total'), money(purchase.totalMinor),
                                bold: true),
                            row(l10n.t('common.paid'), money(purchase.paidMinor)),
                            row(l10n.t('common.due'), money(purchase.dueMinor),
                                bold: true, color: palette.error),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      _itemsCard(purchase, money, l10n),
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(flex: 3, child: _itemsCard(purchase, money, l10n)),
                      const SizedBox(width: AppSpacing.lg),
                      Expanded(
                        flex: 2,
                        child: ArvionCard(
                          title: l10n.t('common.summary'),
                          trailing: StatusChip(
                            label: l10n.t('status.${purchase.status}'),
                            color: StatusChip.colorOf(context, purchase.status),
                          ),
                          child: Column(
                            children: <Widget>[
                              row(l10n.t('common.subtotal'),
                                  money(purchase.subtotalMinor)),
                              if (purchase.discountMinor > 0)
                                row(l10n.t('common.discount'),
                                    '- ${money(purchase.discountMinor)}'),
                              if (purchase.taxMinor > 0)
                                row(l10n.t('common.tax'), money(purchase.taxMinor)),
                              Divider(color: palette.divider, height: 18),
                              row(l10n.t('common.total'), money(purchase.totalMinor),
                                  bold: true),
                              row(l10n.t('common.paid'), money(purchase.paidMinor)),
                              row(l10n.t('common.due'), money(purchase.dueMinor),
                                  bold: true, color: palette.error),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
            const SizedBox(height: AppSpacing.lg),
            ArvionCard(
              title: l10n.t('customers.payments'),
              child: DataTableView<Map<String, Object?>>(
                rows: bundle.payments,
                emptyMessage: l10n.t('payments.empty'),
                mobileTitle: (Map<String, Object?> item) =>
                    money(item.intOf('amount_minor')),
                columns: <TableColumnSpec<Map<String, Object?>>>[
                  TableColumnSpec<Map<String, Object?>>(
                    label: l10n.t('common.date'),
                    flex: 2,
                    cell: (BuildContext context, Map<String, Object?> item) => Text(
                      DateFormats.date(
                        DateTime.fromMillisecondsSinceEpoch(item.intOf('occurred_at')),
                        months: l10n.shortMonths,
                      ),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  TableColumnSpec<Map<String, Object?>>(
                    label: l10n.t('common.account'),
                    flex: 2,
                    cell: (BuildContext context, Map<String, Object?> item) =>
                        Text(item.stringOf('account_name')),
                  ),
                  TableColumnSpec<Map<String, Object?>>(
                    label: l10n.t('common.amount'),
                    flex: 2,
                    align: Alignment.centerRight,
                    cell: (BuildContext context, Map<String, Object?> item) => Text(
                      money(item.intOf('amount_minor')),
                      style: TextStyle(color: palette.error),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _delete(purchase),
                icon: Icon(Icons.delete_outline_rounded, size: 16, color: palette.error),
                label: Text(l10n.t('common.delete'),
                    style: TextStyle(color: palette.error)),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _itemsCard(
    Purchase purchase,
    String Function(int) money,
    AppLocalizations l10n,
  ) {
    return ArvionCard(
      title: l10n.t('purchases.items'),
      child: DataTableView<PurchaseItem>(
        rows: purchase.items,
        emptyMessage: l10n.t('common.noData'),
        mobileTitle: (PurchaseItem item) => item.description,
        columns: <TableColumnSpec<PurchaseItem>>[
          TableColumnSpec<PurchaseItem>(
            label: l10n.t('doc.description'),
            flex: 3,
            cell: (BuildContext context, PurchaseItem item) => Text(item.description),
          ),
          TableColumnSpec<PurchaseItem>(
            label: l10n.t('doc.qty'),
            flex: 1,
            align: Alignment.centerRight,
            cell: (BuildContext context, PurchaseItem item) =>
                Text(item.quantity.toStringAsFixed(2)),
          ),
          TableColumnSpec<PurchaseItem>(
            label: l10n.t('doc.rate'),
            flex: 2,
            align: Alignment.centerRight,
            cell: (BuildContext context, PurchaseItem item) =>
                Text(money(item.unitPriceMinor)),
          ),
          TableColumnSpec<PurchaseItem>(
            label: l10n.t('doc.lineTotal'),
            flex: 2,
            align: Alignment.centerRight,
            cell: (BuildContext context, PurchaseItem item) => Text(
              money(item.lineTotalMinor),
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _PurchaseBundle {
  const _PurchaseBundle({required this.purchase, required this.payments});

  final Purchase purchase;
  final List<Map<String, Object?>> payments;
}
