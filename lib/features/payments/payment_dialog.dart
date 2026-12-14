import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/providers.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/money.dart';
import '../../shared/widgets/dialogs.dart';
import '../../shared/widgets/fields.dart';
import '../accounts/account.dart';
import 'payment.dart';

/// Records money received from a customer, paid to a supplier, or a payment
/// against one specific invoice/bill.
Future<bool?> showRecordPaymentDialog(
  BuildContext context, {
  required String partyType,
  required int partyId,
  required String partyName,
  int? saleId,
  int? purchaseId,
  String? reference,
  int? amountDueMinor,
}) {
  return showDialog<bool>(
    context: context,
    builder: (BuildContext context) => PaymentDialog(
      partyType: partyType,
      partyId: partyId,
      partyName: partyName,
      saleId: saleId,
      purchaseId: purchaseId,
      reference: reference,
      amountDueMinor: amountDueMinor,
    ),
  );
}

class PaymentDialog extends ConsumerStatefulWidget {
  const PaymentDialog({
    super.key,
    required this.partyType,
    required this.partyId,
    required this.partyName,
    this.saleId,
    this.purchaseId,
    this.reference,
    this.amountDueMinor,
  });

  final String partyType;
  final int partyId;
  final String partyName;
  final int? saleId;
  final int? purchaseId;
  final String? reference;
  final int? amountDueMinor;

  @override
  ConsumerState<PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends ConsumerState<PaymentDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _amount = TextEditingController(
    text: widget.amountDueMinor == null
        ? ''
        : MoneyFormat.plain(widget.amountDueMinor!, grouping: false),
  );
  final TextEditingController _note = TextEditingController();
  DateTime _date = DateTime.now();
  int? _accountId;
  String _method = 'cash';
  bool _busy = false;
  int? _amountMinor;

  @override
  void initState() {
    super.initState();
    _amountMinor = widget.amountDueMinor;
    _loadAccounts();
  }

  Future<void> _loadAccounts() async {
    final List<Account> accounts = await ref.read(accountRepositoryProvider).all();
    if (!mounted) return;
    setState(() {
      _accountId = accounts.isEmpty ? null : accounts.first.id;
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (_formKey.currentState?.validate() != true) return;
    if (_accountId == null) {
      showAppSnack(context, l10n.t('errors.required'), error: true);
      return;
    }
    if ((_amountMinor ?? 0) <= 0) {
      showAppSnack(context, l10n.t('errors.positive'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      if (widget.saleId != null) {
        await ref.read(salesRepositoryProvider).addPayment(
              saleId: widget.saleId!,
              amountMinor: _amountMinor!,
              accountId: _accountId!,
              date: _date,
              method: _method,
              note: _note.text.trim(),
            );
      } else if (widget.purchaseId != null) {
        await ref.read(purchasesRepositoryProvider).addPayment(
              purchaseId: widget.purchaseId!,
              amountMinor: _amountMinor!,
              accountId: _accountId!,
              date: _date,
              method: _method,
              note: _note.text.trim(),
            );
      } else {
        await ref.read(paymentsRepositoryProvider).record(
              partyType: widget.partyType,
              partyId: widget.partyId,
              accountId: _accountId!,
              amountMinor: _amountMinor!,
              date: _date,
              method: _method,
              reference: widget.reference ?? '',
              note: _note.text.trim(),
            );
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppSnack(context, describeError(context, error), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<List<Account>> accounts =
        ref.watch(_accountsProvider);
    return AppFormDialog(
      title: l10n.t('payments.record'),
      busy: _busy,
      submitLabel: l10n.t('common.save'),
      cancelLabel: l10n.t('common.cancel'),
      onCancel: () => Navigator.of(context).pop(false),
      onSubmit: _save,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(AppRadii.sm),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      widget.partyName,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  Text(
                    widget.partyType == 'customer'
                        ? l10n.t('payments.received')
                        : l10n.t('payments.paidOut'),
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppMoneyField(
              label: l10n.t('common.amount'),
              controller: _amount,
              autofocus: true,
              onChanged: (int? value) => _amountMinor = value,
              validator: (String? value) =>
                  (MoneyFormat.parse(value ?? '') ?? 0) <= 0
                      ? l10n.t('errors.amount')
                      : null,
            ),
            const SizedBox(height: AppSpacing.md),
            FieldRow(
              children: <Widget>[
                accounts.when(
                  data: (List<Account> list) => AppDropdown<int>(
                    label: l10n.t('common.account'),
                    value: _accountId,
                    items: <DropdownMenuItem<int>>[
                      for (final Account account in list)
                        DropdownMenuItem<int>(
                          value: account.id,
                          child: Text(account.name),
                        ),
                    ],
                    onChanged: (int? value) => setState(() => _accountId = value),
                  ),
                  loading: () => const Center(child: LinearProgressIndicator()),
                  error: (Object error, StackTrace stack) => const SizedBox.shrink(),
                ),
                AppDropdown<String>(
                  label: l10n.t('common.method'),
                  value: _method,
                  items: <DropdownMenuItem<String>>[
                    DropdownMenuItem<String>(
                      value: 'cash',
                      child: Text(l10n.t('common.cash')),
                    ),
                    DropdownMenuItem<String>(
                      value: 'bank',
                      child: Text(l10n.t('common.bank')),
                    ),
                    DropdownMenuItem<String>(
                      value: 'mfs',
                      child: Text(l10n.t('common.mfs')),
                    ),
                  ],
                  onChanged: (String? value) =>
                      setState(() => _method = value ?? 'cash'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            AppDateField(
              label: l10n.t('common.date'),
              value: _date,
              onChanged: (DateTime value) => setState(() => _date = value),
              months: l10n.shortMonths,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: l10n.t('common.notes'),
              controller: _note,
              maxLines: 2,
            ),
            if (widget.reference != null && widget.reference!.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              Text(
                '${l10n.t('common.reference')}: ${widget.reference}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

final AutoDisposeFutureProvider<List<Account>> _accountsProvider =
    FutureProvider.autoDispose<List<Account>>(
  (Ref ref) => ref.watch(accountRepositoryProvider).all(),
);

/// Payment row used by the payments screen and party statements.
String paymentDirectionLabel(PaymentRecord payment, AppLocalizations l10n) =>
    payment.isInflow ? l10n.t('payments.received') : l10n.t('payments.paidOut');

/// Formats a date for payment lists.
String paymentDate(DateTime date) => DateFormats.date(date);
