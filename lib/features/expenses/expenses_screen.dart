import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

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
import '../../shared/widgets/data_table.dart';
import '../../shared/widgets/dialogs.dart';
import '../../shared/widgets/fields.dart';
import '../../shared/widgets/page_header.dart';
import '../../shared/widgets/states.dart';
import '../accounts/account.dart';
import 'expense.dart';

class ExpensesScreen extends ConsumerStatefulWidget {
  const ExpensesScreen({super.key});

  @override
  ConsumerState<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends ConsumerState<ExpensesScreen> {
  late Future<List<Expense>> _future;
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Expense>> _load() =>
      ref.read(expensesRepositoryProvider).list(query: _query, limit: 300);

  Future<void> _reload() async {
    setState(() => _future = _load());
    await _future;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _edit([Expense? expense]) async {
    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => _ExpenseDialog(expense: expense),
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
          title: l10n.t('nav.expenses'),
          subtitle: l10n.t('expenses.subtitle'),
          actions: <Widget>[
            OutlinedButton.icon(
              onPressed: _reload,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: Text(l10n.t('common.refresh')),
            ),
            FilledButton.icon(
              onPressed: () => _edit(),
              icon: const Icon(Icons.add_rounded, size: 16),
              label: Text(l10n.t('expenses.add')),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        ArvionCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: FutureBuilder<List<Expense>>(
            future: _future,
            builder: (BuildContext context, AsyncSnapshot<List<Expense>> snapshot) {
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
              final List<Expense> rows = snapshot.data ?? <Expense>[];
              final int total = rows.fold<int>(
                0,
                (int sum, Expense row) => sum + row.amountMinor,
              );
              return DataTableView<Expense>(
                rows: rows,
                emptyMessage: l10n.t('expenses.empty'),
                emptyAction: FilledButton(
                  onPressed: () => _edit(),
                  child: Text(l10n.t('expenses.add')),
                ),
                onTap: (Expense row) => _edit(row),
                mobileTitle: (Expense row) => row.categoryName ?? '—',
                mobileSubtitle: (Expense row) => money(row.amountMinor),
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
                      Text(
                        '${l10n.t('common.total')}: ${money(total)}',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ],
                  ),
                ),
                columns: <TableColumnSpec<Expense>>[
                  TableColumnSpec<Expense>(
                    label: l10n.t('common.date'),
                    flex: 2,
                    cell: (BuildContext context, Expense row) => Text(
                      DateFormats.date(row.date, months: l10n.shortMonths),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  TableColumnSpec<Expense>(
                    label: l10n.t('common.category'),
                    flex: 2,
                    cell: (BuildContext context, Expense row) =>
                        Text(row.categoryName ?? '—'),
                  ),
                  TableColumnSpec<Expense>(
                    label: l10n.t('expenses.payee'),
                    flex: 2,
                    cell: (BuildContext context, Expense row) => Text(
                      row.payee.isEmpty ? '—' : row.payee,
                    ),
                  ),
                  TableColumnSpec<Expense>(
                    label: l10n.t('common.account'),
                    flex: 2,
                    cell: (BuildContext context, Expense row) =>
                        Text(row.accountName ?? '—'),
                  ),
                  TableColumnSpec<Expense>(
                    label: l10n.t('common.amount'),
                    flex: 2,
                    align: Alignment.centerRight,
                    cell: (BuildContext context, Expense row) => Text(
                      money(row.amountMinor),
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(color: palette.error),
                    ),
                  ),
                  TableColumnSpec<Expense>(
                    label: l10n.t('common.actions'),
                    flex: 1,
                    align: Alignment.centerRight,
                    cell: (BuildContext context, Expense row) => IconButton(
                      tooltip: l10n.t('common.delete'),
                      onPressed: () async {
                        final bool ok = await showConfirmDialog(
                          context,
                          title: l10n.t('common.delete'),
                          message: l10n.t('expenses.deleteBody'),
                          confirmLabel: l10n.t('common.delete'),
                          cancelLabel: l10n.t('common.cancel'),
                        );
                        if (!ok || !context.mounted) return;
                        await ref.read(expensesRepositoryProvider).delete(row.id!);
                        await _reload();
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

class _ExpenseDialog extends ConsumerStatefulWidget {
  const _ExpenseDialog({this.expense});

  final Expense? expense;

  @override
  ConsumerState<_ExpenseDialog> createState() => _ExpenseDialogState();
}

class _ExpenseDialogState extends ConsumerState<_ExpenseDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _amount = TextEditingController(
    text: widget.expense == null
        ? '0'
        : MoneyFormat.plain(widget.expense!.amountMinor, grouping: false),
  );
  late final TextEditingController _payee =
      TextEditingController(text: widget.expense?.payee ?? '');
  late final TextEditingController _note =
      TextEditingController(text: widget.expense?.note ?? '');
  List<ExpenseCategory> _categories = <ExpenseCategory>[];
  List<Account> _accounts = <Account>[];
  int? _categoryId;
  int? _accountId;
  DateTime _date = DateTime.now();
  late int _amountMinor = widget.expense?.amountMinor ?? 0;
  String _attachmentPath = '';
  bool _busy = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _attachmentPath = widget.expense?.attachmentPath ?? '';
    _date = widget.expense?.date ?? DateTime.now();
    _load();
  }

  Future<void> _load() async {
    final List<ExpenseCategory> categories =
        await ref.read(expensesRepositoryProvider).categories();
    final List<Account> accounts = await ref.read(accountRepositoryProvider).all();
    if (!mounted) return;
    setState(() {
      _categories = categories;
      _accounts = accounts;
      _categoryId = widget.expense?.categoryId ??
          (categories.isEmpty ? null : categories.first.id);
      _accountId = widget.expense?.accountId ??
          (accounts.isEmpty ? null : accounts.first.id);
      _loading = false;
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _payee.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _addCategory() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextEditingController controller = TextEditingController();
    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(l10n.t('expenses.newCategory')),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(labelText: l10n.t('common.name')),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.t('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: Text(l10n.t('common.save')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty) return;
    await ref.read(expensesRepositoryProvider).addCategory(name);
    await _load();
  }

  Future<void> _attach() async {
    final FilePickerResult? result = await FilePicker.platform.pickFiles();
    if (result == null || result.files.isEmpty) return;
    final String? path = result.files.first.path;
    if (path == null) return;
    final Directory directory = ref.read(sessionProvider).attachmentDirectory;
    final File copy = File(
      p.join(directory.path, '${DateTime.now().millisecondsSinceEpoch}-${p.basename(path)}'),
    );
    await copy.copy(path);
    if (mounted) setState(() => _attachmentPath = copy.path);
  }

  Future<void> _save() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (_formKey.currentState?.validate() != true) return;
    if (_accountId == null) {
      showAppSnack(context, l10n.t('errors.required'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(expensesRepositoryProvider).save(
            Expense(
              id: widget.expense?.id,
              categoryId: _categoryId,
              accountId: _accountId!,
              amountMinor: _amountMinor,
              date: _date,
              payee: _payee.text.trim(),
              note: _note.text.trim(),
              attachmentPath: _attachmentPath,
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
      title: widget.expense == null ? l10n.t('expenses.add') : l10n.t('common.edit'),
      busy: _busy,
      submitLabel: l10n.t('common.save'),
      cancelLabel: l10n.t('common.cancel'),
      onCancel: () => Navigator.of(context).pop(false),
      onSubmit: _save,
      child: _loading
          ? const LoadingState()
          : Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  AppMoneyField(
                    label: l10n.t('common.amount'),
                    controller: _amount,
                    autofocus: true,
                    onChanged: (int? value) => _amountMinor = value ?? 0,
                    validator: (String? value) =>
                        (MoneyFormat.parse(value ?? '') ?? 0) <= 0
                            ? l10n.t('errors.amount')
                            : null,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  FieldRow(
                    children: <Widget>[
                      AppDropdown<int>(
                        label: l10n.t('common.category'),
                        value: _categoryId,
                        items: <DropdownMenuItem<int>>[
                          for (final ExpenseCategory category in _categories)
                            DropdownMenuItem<int>(
                              value: category.id,
                              child: Text(category.name),
                            ),
                        ],
                        onChanged: (int? value) => setState(() => _categoryId = value),
                      ),
                      OutlinedButton.icon(
                        onPressed: _addCategory,
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: Text(l10n.t('expenses.newCategory')),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  FieldRow(
                    children: <Widget>[
                      AppDropdown<int>(
                        label: l10n.t('common.account'),
                        value: _accountId,
                        items: <DropdownMenuItem<int>>[
                          for (final Account account in _accounts)
                            DropdownMenuItem<int>(
                              value: account.id,
                              child: Text(account.name),
                            ),
                        ],
                        onChanged: (int? value) => setState(() => _accountId = value),
                      ),
                      AppDateField(
                        label: l10n.t('common.date'),
                        value: _date,
                        months: l10n.shortMonths,
                        onChanged: (DateTime value) => setState(() => _date = value),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(label: l10n.t('expenses.payee'), controller: _payee),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(label: l10n.t('common.notes'), controller: _note, maxLines: 2),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: <Widget>[
                      OutlinedButton.icon(
                        onPressed: _attach,
                        icon: const Icon(Icons.attach_file_rounded, size: 16),
                        label: Text(l10n.t('expenses.attach')),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          _attachmentPath.isEmpty
                              ? l10n.t('expenses.noAttachment')
                              : p.basename(_attachmentPath),
                          style: Theme.of(context).textTheme.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }
}
