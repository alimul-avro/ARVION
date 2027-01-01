import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/models/business_profile.dart';
import '../../core/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/money.dart';
import '../../shared/layout/responsive.dart';
import '../../shared/widgets/arvion_card.dart';
import '../../shared/widgets/dialogs.dart';
import '../../shared/widgets/fields.dart';
import '../../shared/widgets/page_header.dart';
import '../../shared/widgets/stat_tile.dart';
import '../../shared/widgets/states.dart';
import 'account.dart';

class AccountsScreen extends ConsumerStatefulWidget {
  const AccountsScreen({super.key});

  @override
  ConsumerState<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends ConsumerState<AccountsScreen> {
  late Future<List<Account>> _future;

  @override
  void initState() {
    super.initState();
    _future = ref.read(accountRepositoryProvider).all();
  }

  Future<void> _reload() async {
    setState(() => _future = ref.read(accountRepositoryProvider).all());
    await _future;
  }

  Future<void> _edit([Account? account]) async {
    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => _AccountDialog(account: account),
    );
    if (saved == true && mounted) await _reload();
  }

  Future<void> _transfer(List<Account> accounts) async {
    if (accounts.length < 2) {
      showAppSnack(context, AppLocalizations.of(context).t('accounts.needTwo'),
          error: true);
      return;
    }
    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => _TransferDialog(accounts: accounts),
    );
    if (saved == true && mounted) {
      await _reload();
      if (mounted) {
        showAppSnack(context, AppLocalizations.of(context).t('accounts.transferred'));
      }
    }
  }

  Future<void> _ledger(Account account) async {
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => _LedgerDialog(account: account),
    );
  }

  Future<void> _delete(Account account) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool ok = await showConfirmDialog(
      context,
      title: l10n.t('common.delete'),
      message: l10n.t('accounts.deleteBody'),
      confirmLabel: l10n.t('common.delete'),
      cancelLabel: l10n.t('common.cancel'),
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(accountRepositoryProvider).delete(account.id!);
      await _reload();
      if (mounted) showAppSnack(context, l10n.t('common.deleted'));
    } catch (error) {
      if (mounted) showAppSnack(context, describeError(context, error), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.reloadAfterSync(() => ref.read(accountRepositoryProvider).all(), (loaded) => setState(() => _future = loaded));
    final AppLocalizations l10n = AppLocalizations.of(context);
    final BusinessProfile profile = ref.watch(profileValueProvider);
    final AppPalette palette = context.palette;

    String money(int minor) => MoneyFormat.format(
          minor,
          symbol: profile.currencySymbol,
          decimals: profile.currencyDecimals,
        );

    return FutureBuilder<List<Account>>(
      future: _future,
      builder: (BuildContext context, AsyncSnapshot<List<Account>> snapshot) {
        final List<Account> accounts = snapshot.data ?? <Account>[];
        int totalOf(AccountType type) => accounts
            .where((Account account) => account.type == type)
            .fold<int>(0, (int sum, Account account) => sum + account.balanceMinor);

        return ListView(
          padding: context.pagePadding,
          children: <Widget>[
            PageHeader(
              title: l10n.t('nav.accounts'),
              subtitle: l10n.t('accounts.subtitle'),
              actions: <Widget>[
                OutlinedButton.icon(
                  onPressed: () => _transfer(accounts),
                  icon: const Icon(Icons.swap_horiz_rounded, size: 16),
                  label: Text(l10n.t('accounts.transfer')),
                ),
                FilledButton.icon(
                  onPressed: () => _edit(),
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: Text(l10n.t('accounts.add')),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            if (snapshot.connectionState == ConnectionState.waiting)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.huge),
                child: LoadingState(),
              )
            else ...<Widget>[
              ResponsiveGrid(
                minItemWidth: 200,
                children: <Widget>[
                  StatTile(
                    label: l10n.t('common.cash'),
                    value: money(totalOf(AccountType.cash)),
                    icon: Icons.payments_outlined,
                    accent: palette.success,
                  ),
                  StatTile(
                    label: l10n.t('common.bank'),
                    value: money(totalOf(AccountType.bank)),
                    icon: Icons.account_balance_outlined,
                    accent: palette.primary,
                  ),
                  StatTile(
                    label: l10n.t('common.mfs'),
                    value: money(totalOf(AccountType.mfs)),
                    icon: Icons.phone_android_rounded,
                    accent: palette.accent,
                  ),
                  StatTile(
                    label: l10n.t('dashboard.cashBank'),
                    value: money(
                      accounts.fold<int>(
                        0,
                        (int sum, Account account) => sum + account.balanceMinor,
                      ),
                    ),
                    icon: Icons.savings_outlined,
                    accent: palette.secondary,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              ArvionCard(
                title: l10n.t('accounts.title'),
                child: accounts.isEmpty
                    ? EmptyState(
                        message: l10n.t('accounts.empty'),
                        action: FilledButton(
                          onPressed: () => _edit(),
                          child: Text(l10n.t('accounts.add')),
                        ),
                      )
                    : Column(
                        children: <Widget>[
                          for (final Account account in accounts)
                            Container(
                              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                              padding: const EdgeInsets.all(AppSpacing.md),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(AppRadii.md),
                                border: Border.all(color: palette.divider),
                              ),
                              child: Row(
                                children: <Widget>[
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: palette.primarySoft,
                                      borderRadius: BorderRadius.circular(AppRadii.sm),
                                    ),
                                    child: Icon(
                                      switch (account.type) {
                                        AccountType.cash => Icons.payments_outlined,
                                        AccountType.bank => Icons.account_balance_outlined,
                                        AccountType.mfs => Icons.phone_android_rounded,
                                        AccountType.other => Icons.wallet_outlined,
                                      },
                                      size: 18,
                                      color: palette.primary,
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.md),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          account.name,
                                          style: Theme.of(context).textTheme.titleSmall,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        Text(
                                          <String>[
                                            l10n.t(account.type.labelKey),
                                            if (account.accountNumber.isNotEmpty)
                                              account.accountNumber,
                                          ].join(' · '),
                                          style: Theme.of(context).textTheme.bodySmall,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    money(account.balanceMinor),
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(
                                          color: account.balanceMinor < 0
                                              ? palette.error
                                              : palette.textPrimary,
                                        ),
                                  ),
                                  PopupMenuButton<String>(
                                    icon: const Icon(Icons.more_horiz_rounded, size: 18),
                                    onSelected: (String value) {
                                      switch (value) {
                                        case 'edit':
                                          _edit(account);
                                        case 'ledger':
                                          _ledger(account);
                                        case 'delete':
                                          _delete(account);
                                      }
                                    },
                                    itemBuilder: (BuildContext context) =>
                                        <PopupMenuEntry<String>>[
                                      PopupMenuItem<String>(
                                        value: 'ledger',
                                        child: Text(l10n.t('accounts.ledger')),
                                      ),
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
                                ],
                              ),
                            ),
                        ],
                      ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _AccountDialog extends ConsumerStatefulWidget {
  const _AccountDialog({this.account});

  final Account? account;

  @override
  ConsumerState<_AccountDialog> createState() => _AccountDialogState();
}

class _AccountDialogState extends ConsumerState<_AccountDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _name =
      TextEditingController(text: widget.account?.name ?? '');
  late final TextEditingController _number =
      TextEditingController(text: widget.account?.accountNumber ?? '');
  late final TextEditingController _opening = TextEditingController(
    text: widget.account == null
        ? '0'
        : MoneyFormat.plain(widget.account!.openingBalanceMinor, grouping: false),
  );
  late final TextEditingController _note =
      TextEditingController(text: widget.account?.note ?? '');
  late AccountType _type = widget.account?.type ?? AccountType.cash;
  late int _openingMinor = widget.account?.openingBalanceMinor ?? 0;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _number.dispose();
    _opening.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_formKey.currentState?.validate() != true) return;
    setState(() => _busy = true);
    try {
      await ref.read(accountRepositoryProvider).save(
            Account(
              id: widget.account?.id,
              name: _name.text.trim(),
              type: _type,
              accountNumber: _number.text.trim(),
              openingBalanceMinor: _openingMinor,
              note: _note.text.trim(),
              isActive: widget.account?.isActive ?? true,
            ),
          );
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
    return AppFormDialog(
      title: widget.account == null ? l10n.t('accounts.add') : l10n.t('accounts.edit'),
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
            AppTextField(
              label: l10n.t('common.name'),
              controller: _name,
              autofocus: true,
              validator: (String? value) =>
                  (value ?? '').trim().isEmpty ? l10n.t('errors.required') : null,
            ),
            const SizedBox(height: AppSpacing.md),
            FieldRow(
              children: <Widget>[
                AppDropdown<AccountType>(
                  label: l10n.t('common.type'),
                  value: _type,
                  items: <DropdownMenuItem<AccountType>>[
                    for (final AccountType type in AccountType.values)
                      DropdownMenuItem<AccountType>(
                        value: type,
                        child: Text(l10n.t(type.labelKey)),
                      ),
                  ],
                  onChanged: (AccountType? value) =>
                      setState(() => _type = value ?? AccountType.cash),
                ),
                AppTextField(
                  label: l10n.t('accounts.number'),
                  controller: _number,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            AppMoneyField(
              label: l10n.t('accounts.openingBalance'),
              controller: _opening,
              helper: widget.account == null ? l10n.t('accounts.openingHint') : null,
              enabled: widget.account == null,
              onChanged: (int? value) => _openingMinor = value ?? 0,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(label: l10n.t('common.notes'), controller: _note, maxLines: 2),
          ],
        ),
      ),
    );
  }
}

class _TransferDialog extends ConsumerStatefulWidget {
  const _TransferDialog({required this.accounts});

  final List<Account> accounts;

  @override
  ConsumerState<_TransferDialog> createState() => _TransferDialogState();
}

class _TransferDialogState extends ConsumerState<_TransferDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _amount = TextEditingController(text: '0');
  final TextEditingController _note = TextEditingController();
  late int _fromId = widget.accounts.first.id!;
  late int _toId = widget.accounts[1].id!;
  DateTime _date = DateTime.now();
  int _amountMinor = 0;
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_formKey.currentState?.validate() != true) return;
    setState(() => _busy = true);
    try {
      await ref.read(accountRepositoryProvider).transfer(
            fromId: _fromId,
            toId: _toId,
            amountMinor: _amountMinor,
            date: _date,
            note: _note.text.trim(),
          );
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
    return AppFormDialog(
      title: l10n.t('accounts.transfer'),
      busy: _busy,
      submitLabel: l10n.t('accounts.transfer'),
      cancelLabel: l10n.t('common.cancel'),
      maxWidth: 520,
      onCancel: () => Navigator.of(context).pop(false),
      onSubmit: _save,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            FieldRow(
              children: <Widget>[
                AppDropdown<int>(
                  label: l10n.t('accounts.from'),
                  value: _fromId,
                  items: <DropdownMenuItem<int>>[
                    for (final Account account in widget.accounts)
                      DropdownMenuItem<int>(
                        value: account.id,
                        child: Text(account.name),
                      ),
                  ],
                  onChanged: (int? value) => setState(() => _fromId = value ?? _fromId),
                ),
                AppDropdown<int>(
                  label: l10n.t('accounts.to'),
                  value: _toId,
                  items: <DropdownMenuItem<int>>[
                    for (final Account account in widget.accounts)
                      DropdownMenuItem<int>(
                        value: account.id,
                        child: Text(account.name),
                      ),
                  ],
                  onChanged: (int? value) => setState(() => _toId = value ?? _toId),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            AppMoneyField(
              label: l10n.t('common.amount'),
              controller: _amount,
              autofocus: true,
              onChanged: (int? value) => _amountMinor = value ?? 0,
              validator: (String? value) => (MoneyFormat.parse(value ?? '') ?? 0) <= 0
                  ? l10n.t('errors.amount')
                  : null,
            ),
            const SizedBox(height: AppSpacing.md),
            AppDateField(
              label: l10n.t('common.date'),
              value: _date,
              months: l10n.shortMonths,
              onChanged: (DateTime value) => setState(() => _date = value),
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(label: l10n.t('common.notes'), controller: _note),
          ],
        ),
      ),
    );
  }
}

class _LedgerDialog extends ConsumerStatefulWidget {
  const _LedgerDialog({required this.account});

  final Account account;

  @override
  ConsumerState<_LedgerDialog> createState() => _LedgerDialogState();
}

class _LedgerDialogState extends ConsumerState<_LedgerDialog> {
  late final Future<List<AccountEntry>> _future =
      ref.read(accountRepositoryProvider).ledger(widget.account.id!);

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = context.palette;
    final BusinessProfile profile = ref.watch(profileValueProvider);
    return Dialog(
      insetPadding: const EdgeInsets.all(AppSpacing.lg),
      backgroundColor: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.lg),
        side: BorderSide(color: palette.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 620),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '${widget.account.name} · ${l10n.t('accounts.ledger')}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: palette.divider),
            Flexible(
              child: FutureBuilder<List<AccountEntry>>(
                future: _future,
                builder: (BuildContext context,
                    AsyncSnapshot<List<AccountEntry>> snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const LoadingState();
                  }
                  final List<AccountEntry> rows = snapshot.data ?? <AccountEntry>[];
                  if (rows.isEmpty) {
                    return EmptyState(message: l10n.t('accounts.noEntries'));
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    itemCount: rows.length,
                    separatorBuilder: (BuildContext context, int index) =>
                        Divider(color: palette.divider, height: 1),
                    itemBuilder: (BuildContext context, int index) {
                      final AccountEntry entry = rows[index];
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(entry.description),
                        subtitle: Text(
                          DateFormats.date(entry.date, months: l10n.shortMonths),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        trailing: Text(
                          '${entry.isInflow ? '+' : '-'} '
                          '${MoneyFormat.format(entry.amountMinor, symbol: profile.currencySymbol, decimals: profile.currencyDecimals)}',
                          style: TextStyle(
                            color: entry.isInflow ? palette.success : palette.error,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
