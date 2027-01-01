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
import '../parties/party.dart';
import 'payment.dart';
import 'payment_dialog.dart';

class PaymentsScreen extends ConsumerStatefulWidget {
  const PaymentsScreen({super.key});

  @override
  ConsumerState<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends ConsumerState<PaymentsScreen> {
  late Future<List<PaymentRecord>> _future;
  final TextEditingController _search = TextEditingController();
  String _query = '';
  String _partyType = '';

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<PaymentRecord>> _load() => ref
      .read(paymentsRepositoryProvider)
      .list(partyType: _partyType, query: _query, limit: 300);

  Future<void> _reload() async {
    setState(() => _future = _load());
    await _future;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _record() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String? partyType = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => SimpleDialog(
        title: Text(l10n.t('payments.record')),
        children: <Widget>[
          SimpleDialogOption(
            onPressed: () => Navigator.of(context).pop('customer'),
            child: Text(l10n.t('payments.received')),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(context).pop('supplier'),
            child: Text(l10n.t('payments.paidOut')),
          ),
        ],
      ),
    );
    if (partyType == null || !mounted) return;

    final List<Party> parties = partyType == 'customer'
        ? await ref.read(customerRepositoryProvider).search()
        : await ref.read(supplierRepositoryProvider).search();
    if (!mounted) return;
    if (parties.isEmpty) {
      showAppSnack(context, l10n.t('payments.needParty'), error: true);
      return;
    }
    final int? partyId = await showDialog<int>(
      context: context,
      builder: (BuildContext context) => SimpleDialog(
        title: Text(
          partyType == 'customer'
              ? l10n.t('sales.customer')
              : l10n.t('purchases.supplier'),
        ),
        children: <Widget>[
          for (final Party party in parties)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(party.id),
              child: SizedBox(
                width: 360,
                child: Text(
                  '${party.name}${party.phone.isEmpty ? '' : ' · ${party.phone}'}',
                ),
              ),
            ),
        ],
      ),
    );
    if (partyId == null || !mounted) return;
    final String name =
        parties.firstWhere((Party party) => party.id == partyId).name;
    final bool? saved = await showRecordPaymentDialog(
      context,
      partyType: partyType,
      partyId: partyId,
      partyName: name,
    );
    if (saved == true && mounted) await _reload();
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
          title: l10n.t('payments.title'),
          subtitle: l10n.t('payments.subtitle'),
          actions: <Widget>[
            OutlinedButton.icon(
              onPressed: _reload,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: Text(l10n.t('common.refresh')),
            ),
            FilledButton.icon(
              onPressed: _record,
              icon: const Icon(Icons.add_rounded, size: 16),
              label: Text(l10n.t('payments.record')),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        ArvionCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: FutureBuilder<List<PaymentRecord>>(
            future: _future,
            builder: (BuildContext context, AsyncSnapshot<List<PaymentRecord>> snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const LoadingState();
              }
              final List<PaymentRecord> rows = snapshot.data ?? <PaymentRecord>[];
              return DataTableView<PaymentRecord>(
                rows: rows,
                emptyMessage: l10n.t('payments.empty'),
                mobileTitle: (PaymentRecord row) => row.partyName ?? '—',
                mobileSubtitle: (PaymentRecord row) => money(row.amountMinor),
                header: Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      SearchBox(
                        hint: l10n.t('app.search'),
                        width: 280,
                        controller: _search,
                        onChanged: (String value) async {
                          _query = value;
                          await _reload();
                        },
                      ),
                      SegmentedButton<String>(
                        segments: <ButtonSegment<String>>[
                          ButtonSegment<String>(
                            value: '',
                            label: Text(l10n.t('common.all')),
                          ),
                          ButtonSegment<String>(
                            value: 'customer',
                            label: Text(l10n.t('payments.received')),
                          ),
                          ButtonSegment<String>(
                            value: 'supplier',
                            label: Text(l10n.t('payments.paidOut')),
                          ),
                        ],
                        selected: <String>{_partyType},
                        onSelectionChanged: (Set<String> value) async {
                          _partyType = value.first;
                          await _reload();
                        },
                      ),
                    ],
                  ),
                ),
                columns: <TableColumnSpec<PaymentRecord>>[
                  TableColumnSpec<PaymentRecord>(
                    label: l10n.t('common.date'),
                    flex: 2,
                    cell: (BuildContext context, PaymentRecord row) => Text(
                      paymentDate(row.date),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  TableColumnSpec<PaymentRecord>(
                    label: l10n.t('common.party'),
                    flex: 3,
                    cell: (BuildContext context, PaymentRecord row) => Text(
                      row.partyName ?? '—',
                    ),
                  ),
                  TableColumnSpec<PaymentRecord>(
                    label: l10n.t('common.account'),
                    flex: 2,
                    cell: (BuildContext context, PaymentRecord row) =>
                        Text(row.accountName ?? '—'),
                  ),
                  TableColumnSpec<PaymentRecord>(
                    label: l10n.t('common.reference'),
                    flex: 2,
                    cell: (BuildContext context, PaymentRecord row) => Text(
                      row.reference.isEmpty ? '—' : row.reference,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  TableColumnSpec<PaymentRecord>(
                    label: l10n.t('common.method'),
                    flex: 2,
                    cell: (BuildContext context, PaymentRecord row) => Text(
                      row.method,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  TableColumnSpec<PaymentRecord>(
                    label: l10n.t('common.amount'),
                    flex: 2,
                    align: Alignment.centerRight,
                    cell: (BuildContext context, PaymentRecord row) => Text(
                      '${row.isInflow ? '+' : '-'} ${money(row.amountMinor)}',
                      style: TextStyle(
                        color: row.isInflow ? palette.success : palette.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TableColumnSpec<PaymentRecord>(
                    label: l10n.t('common.actions'),
                    flex: 1,
                    align: Alignment.centerRight,
                    cell: (BuildContext context, PaymentRecord row) => IconButton(
                      tooltip: l10n.t('common.delete'),
                      onPressed: () async {
                        final bool ok = await showConfirmDialog(
                          context,
                          title: l10n.t('common.delete'),
                          message: l10n.t('payments.deleteBody'),
                          confirmLabel: l10n.t('common.delete'),
                          cancelLabel: l10n.t('common.cancel'),
                        );
                        if (!ok || !context.mounted) return;
                        try {
                          await ref.read(paymentsRepositoryProvider).delete(row.id);
                          await _reload();
                          if (context.mounted) {
                            showAppSnack(context, l10n.t('common.deleted'));
                          }
                        } catch (error) {
                          if (context.mounted) {
                            showAppSnack(context, describeError(context, error),
                                error: true);
                          }
                        }
                      },
                      icon: Icon(Icons.delete_outline_rounded,
                          size: 17, color: palette.error),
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
