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
import '../../shared/widgets/page_header.dart';
import '../../shared/widgets/stat_tile.dart';
import '../../shared/widgets/states.dart';
import '../invoices/document_pdf_service.dart';
import '../payments/payment_dialog.dart';
import 'party.dart';
import 'party_form_dialog.dart';

/// Customer/supplier detail: balances, invoices, payments and a printable
/// statement.
class PartyDetailScreen extends ConsumerStatefulWidget {
  const PartyDetailScreen({
    super.key,
    required this.kind,
    required this.partyId,
  });

  final PartyKind kind;
  final int partyId;

  @override
  ConsumerState<PartyDetailScreen> createState() => _PartyDetailScreenState();
}

class _PartyDetailScreenState extends ConsumerState<PartyDetailScreen> {
  late Future<_PartyBundle> _future;

  bool get _isCustomer => widget.kind.isCustomer;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_PartyBundle> _load() async {
    final repo = _isCustomer
        ? ref.read(customerRepositoryProvider)
        : ref.read(supplierRepositoryProvider);
    final Party? party = await repo.byId(widget.partyId);
    if (party == null) throw const AppException(ErrorCodes.notFound);
    return _PartyBundle(
      party: party,
      summary: await repo.summary(widget.partyId),
      documents: await repo.documents(widget.partyId),
      payments: await repo.payments(widget.partyId),
      statement: await repo.statement(party),
    );
  }

  Future<void> _reload() async {
    setState(() => _future = _load());
    await _future;
  }

  Future<void> _edit(Party party) async {
    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) =>
          PartyFormDialog(kind: widget.kind, party: party),
    );
    if (saved == true && mounted) await _reload();
  }

  Future<void> _delete(Party party) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool confirmed = await showConfirmDialog(
      context,
      title: l10n.t(_isCustomer ? 'customers.deleteTitle' : 'suppliers.deleteTitle'),
      message: l10n.t(_isCustomer ? 'customers.deleteBody' : 'suppliers.deleteBody'),
      confirmLabel: l10n.t('common.delete'),
      cancelLabel: l10n.t('common.cancel'),
    );
    if (!confirmed || !mounted) return;
    try {
      final repo = _isCustomer
          ? ref.read(customerRepositoryProvider)
          : ref.read(supplierRepositoryProvider);
      await repo.delete(widget.partyId);
      if (mounted) {
        showAppSnack(context, l10n.t('common.deleted'));
        context.go(_isCustomer ? '/customers' : '/suppliers');
      }
    } catch (error) {
      if (mounted) showAppSnack(context, describeError(context, error), error: true);
    }
  }

  Future<void> _printStatement(_PartyBundle bundle) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final BusinessProfile profile = ref.read(profileValueProvider);
    try {
      final Uint8List bytes = await DocumentPdfService.statement(
        profile: profile,
        partyName: bundle.party.name,
        title: l10n.t(
          _isCustomer ? 'doc.customerStatement' : 'doc.supplierStatement',
        ),
        entries: bundle.statement,
        closingBalanceMinor: bundle.summary.outstandingMinor,
      );
      final bool ok = await DocumentActions.printPdf(
        bytes: bytes,
        name: '${bundle.party.name}-statement',
      );
      if (!ok && mounted) {
        await ref.read(exportServiceProvider).saveWithPicker(
              bytes: bytes,
              fileName: '${bundle.party.name}-statement.pdf',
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

    return FutureBuilder<_PartyBundle>(
      future: _future,
      builder: (BuildContext context, AsyncSnapshot<_PartyBundle> snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingState();
        }
        if (snapshot.hasError || snapshot.data == null) {
          return ErrorState(
            message: l10n.t('errors.generic'),
            onRetry: _reload,
            retryLabel: l10n.t('app.retry'),
          );
        }
        final _PartyBundle bundle = snapshot.data!;
        final Party party = bundle.party;
        return ListView(
          padding: context.pagePadding,
          children: <Widget>[
            PageHeader(
              title: party.name,
              subtitle: <String>[
                if (party.phone.isNotEmpty) party.phone,
                if (party.email.isNotEmpty) party.email,
                if (party.address.isNotEmpty) party.address,
              ].join(' · '),
              actions: <Widget>[
                OutlinedButton.icon(
                  onPressed: () => context.go(_isCustomer ? '/customers' : '/suppliers'),
                  icon: const Icon(Icons.arrow_back_rounded, size: 16),
                  label: Text(l10n.t('common.back')),
                ),
                OutlinedButton.icon(
                  onPressed: () => _edit(party),
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: Text(l10n.t('common.edit')),
                ),
                OutlinedButton.icon(
                  onPressed: () => _printStatement(bundle),
                  icon: const Icon(Icons.description_outlined, size: 16),
                  label: Text(l10n.t('customers.statement')),
                ),
                FilledButton.icon(
                  onPressed: () async {
                    final bool? saved = await showRecordPaymentDialog(
                      context,
                      partyType: widget.kind.partyType,
                      partyId: party.id ?? widget.partyId,
                      partyName: party.name,
                    );
                    if (saved == true && mounted) await _reload();
                  },
                  icon: const Icon(Icons.payments_outlined, size: 16),
                  label: Text(l10n.t('payments.record')),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            ResponsiveGrid(
              minItemWidth: 200,
              children: <Widget>[
                StatTile(
                  label: _isCustomer
                      ? l10n.t('customers.outstanding')
                      : l10n.t('suppliers.payable'),
                  value: money(bundle.summary.outstandingMinor),
                  icon: Icons.account_balance_wallet_outlined,
                  accent: bundle.summary.outstandingMinor > 0
                      ? palette.error
                      : palette.success,
                ),
                StatTile(
                  label: l10n.t('customers.totalPurchases'),
                  value: money(bundle.summary.totalBusinessMinor),
                  icon: Icons.receipt_long_rounded,
                  accent: palette.primary,
                  caption: '${bundle.summary.invoiceCount} ${l10n.t('nav.invoices')}',
                ),
                StatTile(
                  label: l10n.t('common.paid'),
                  value: money(bundle.summary.paidMinor),
                  icon: Icons.check_circle_outline_rounded,
                  accent: palette.secondary,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            ArvionCard(
              title: l10n.t(_isCustomer ? 'customers.history' : 'suppliers.history'),
              child: DataTableView<Map<String, Object?>>(
                rows: bundle.documents,
                emptyMessage: l10n.t('common.noData'),
                mobileTitle: (Map<String, Object?> row) => _isCustomer
                    ? row.stringOf('invoice_no')
                    : row.stringOf('bill_no'),
                onTap: (Map<String, Object?> row) => context.go(
                  _isCustomer ? '/sales/${row['id']}' : '/purchases/${row['id']}',
                ),
                columns: <TableColumnSpec<Map<String, Object?>>>[
                  TableColumnSpec<Map<String, Object?>>(
                    label: l10n.t('common.date'),
                    flex: 2,
                    cell: (BuildContext context, Map<String, Object?> row) => Text(
                      DateFormats.date(
                        DateTime.fromMillisecondsSinceEpoch(row.intOf('occurred_at')),
                        months: l10n.shortMonths,
                      ),
                    ),
                  ),
                  TableColumnSpec<Map<String, Object?>>(
                    label: _isCustomer ? l10n.t('sales.invoiceNo') : l10n.t('purchases.billNo'),
                    flex: 2,
                    cell: (BuildContext context, Map<String, Object?> row) => Text(
                      _isCustomer
                          ? row.stringOf('invoice_no')
                          : row.stringOf('bill_no'),
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  TableColumnSpec<Map<String, Object?>>(
                    label: l10n.t('common.total'),
                    flex: 2,
                    align: Alignment.centerRight,
                    cell: (BuildContext context, Map<String, Object?> row) =>
                        Text(money(row.intOf('total_minor'))),
                  ),
                  TableColumnSpec<Map<String, Object?>>(
                    label: l10n.t('common.due'),
                    flex: 2,
                    align: Alignment.centerRight,
                    cell: (BuildContext context, Map<String, Object?> row) => Text(
                      money(row.intOf('due_minor')),
                      style: TextStyle(color: palette.error),
                    ),
                  ),
                  TableColumnSpec<Map<String, Object?>>(
                    label: l10n.t('common.status'),
                    flex: 2,
                    align: Alignment.centerRight,
                    cell: (BuildContext context, Map<String, Object?> row) => StatusChip(
                      label: l10n.t('status.${row.stringOf('status')}'),
                      color: StatusChip.colorOf(context, row.stringOf('status')),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            ArvionCard(
              title: l10n.t('customers.payments'),
              child: DataTableView<Map<String, Object?>>(
                rows: bundle.payments,
                emptyMessage: l10n.t('payments.empty'),
                mobileTitle: (Map<String, Object?> row) => money(row.intOf('amount_minor')),
                mobileSubtitle: (Map<String, Object?> row) => DateFormats.date(
                  DateTime.fromMillisecondsSinceEpoch(row.intOf('occurred_at')),
                  months: l10n.shortMonths,
                ),
                columns: <TableColumnSpec<Map<String, Object?>>>[
                  TableColumnSpec<Map<String, Object?>>(
                    label: l10n.t('common.date'),
                    flex: 2,
                    cell: (BuildContext context, Map<String, Object?> row) => Text(
                      DateFormats.date(
                        DateTime.fromMillisecondsSinceEpoch(row.intOf('occurred_at')),
                        months: l10n.shortMonths,
                      ),
                    ),
                  ),
                  TableColumnSpec<Map<String, Object?>>(
                    label: l10n.t('common.account'),
                    flex: 2,
                    cell: (BuildContext context, Map<String, Object?> row) =>
                        Text(row.stringOf('account_name')),
                  ),
                  TableColumnSpec<Map<String, Object?>>(
                    label: l10n.t('common.reference'),
                    flex: 2,
                    cell: (BuildContext context, Map<String, Object?> row) => Text(
                      row.stringOf('reference').isEmpty ? '—' : row.stringOf('reference'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  TableColumnSpec<Map<String, Object?>>(
                    label: l10n.t('common.amount'),
                    flex: 2,
                    align: Alignment.centerRight,
                    cell: (BuildContext context, Map<String, Object?> row) => Text(
                      money(row.intOf('amount_minor')),
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(color: palette.success),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _delete(party),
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
}

class _PartyBundle {
  const _PartyBundle({
    required this.party,
    required this.summary,
    required this.documents,
    required this.payments,
    required this.statement,
  });

  final Party party;
  final PartySummary summary;
  final List<Map<String, Object?>> documents;
  final List<Map<String, Object?>> payments;
  final List<StatementEntry> statement;
}
