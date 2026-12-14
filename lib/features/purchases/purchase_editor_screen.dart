import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_exception.dart';
import '../../core/finance/invoice_calculator.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/models/business_profile.dart';
import '../../core/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/money.dart';
import '../../shared/layout/responsive.dart';
import '../../shared/widgets/arvion_card.dart';
import '../../shared/widgets/dialogs.dart';
import '../../shared/widgets/fields.dart';
import '../../shared/widgets/page_header.dart';
import '../accounts/account.dart';
import '../parties/party.dart';
import '../products/product.dart';
import 'purchase.dart';

/// New purchase (supplier bill): stock comes in, payable goes up.
class PurchaseEditorScreen extends ConsumerStatefulWidget {
  const PurchaseEditorScreen({super.key});

  @override
  ConsumerState<PurchaseEditorScreen> createState() =>
      _PurchaseEditorScreenState();
}

class _PurchaseLine {
  final TextEditingController quantity = TextEditingController(text: '1');
  final TextEditingController price = TextEditingController(text: '0');
  final TextEditingController discount = TextEditingController(text: '0');

  int? productId;
  String description = '';
  double quantityValue = 1;
  int priceMinor = 0;
  int discountMinor = 0;

  int get totalMinor =>
      (quantityValue * priceMinor).round() - discountMinor;

  void dispose() {
    quantity.dispose();
    price.dispose();
    discount.dispose();
  }
}

class _PurchaseEditorScreenState extends ConsumerState<PurchaseEditorScreen> {
  final TextEditingController _paid = TextEditingController(text: '0');
  final TextEditingController _discount = TextEditingController(text: '0');
  final TextEditingController _note = TextEditingController();
  final List<_PurchaseLine> _lines = <_PurchaseLine>[_PurchaseLine()];
  List<Party> _suppliers = <Party>[];
  List<Product> _products = <Product>[];
  List<Account> _accounts = <Account>[];
  int? _supplierId;
  int? _accountId;
  DateTime _date = DateTime.now();
  int _paidMinor = 0;
  int _discountMinor = 0;
  bool _busy = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final List<Party> suppliers =
        await ref.read(supplierRepositoryProvider).search();
    final List<Product> products =
        await ref.read(productRepositoryProvider).search();
    final List<Account> accounts =
        await ref.read(accountRepositoryProvider).all();
    if (!mounted) return;
    setState(() {
      _suppliers = suppliers;
      _products = products;
      _accounts = accounts;
      _accountId = accounts.isEmpty ? null : accounts.first.id;
      _loading = false;
    });
  }

  @override
  void dispose() {
    for (final _PurchaseLine line in _lines) {
      line.dispose();
    }
    _paid.dispose();
    _discount.dispose();
    _note.dispose();
    super.dispose();
  }

  int get _subtotal => _lines.fold<int>(
        0,
        (int sum, _PurchaseLine line) =>
            sum + (line.quantityValue * line.priceMinor).round(),
      );

  int get _lineDiscounts =>
      _lines.fold<int>(0, (int sum, _PurchaseLine line) => sum + line.discountMinor);

  int get _total {
    final int value = _subtotal - _lineDiscounts - _discountMinor;
    return value < 0 ? 0 : value;
  }

  void _selectProduct(_PurchaseLine line, int? productId) {
    Product? product;
    for (final Product item in _products) {
      if (item.id == productId) {
        product = item;
        break;
      }
    }
    setState(() {
      line.productId = productId;
      if (product != null) {
        line.description = product.name;
        line.priceMinor = product.purchasePriceMinor;
        line.price.text =
            MoneyFormat.plain(product.purchasePriceMinor, grouping: false);
      }
    });
  }

  Future<void> _save() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (_lines.isEmpty) {
      showAppSnack(context, l10n.t('sales.needItems'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final PurchaseDraft draft = PurchaseDraft(
        supplierId: _supplierId,
        date: _date,
        discountMinor: _discountMinor,
        paidMinor: _paidMinor,
        accountId: _accountId,
        note: _note.text.trim(),
        lines: <PurchaseLineDraft>[
          for (final _PurchaseLine line in _lines)
            PurchaseLineDraft(
              productId: line.productId,
              description: line.description,
              quantity: line.quantityValue,
              unitPriceMinor: line.priceMinor,
              discountMinor: line.discountMinor,
            ),
        ],
      );
      final int id = await ref.read(purchasesRepositoryProvider).create(draft);
      if (!mounted) return;
      showAppSnack(context, l10n.t('purchases.saved'));
      context.go('/purchases/$id');
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppSnack(context, describeError(context, error), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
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
          title: l10n.t('purchases.new'),
          subtitle: l10n.t('purchases.subtitle'),
          actions: <Widget>[
            OutlinedButton.icon(
              onPressed: () => context.go('/purchases'),
              icon: const Icon(Icons.arrow_back_rounded, size: 16),
              label: Text(l10n.t('common.back')),
            ),
            FilledButton.icon(
              onPressed: _busy ? null : _save,
              icon: const Icon(Icons.check_rounded, size: 16),
              label: Text(l10n.t('purchases.save')),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        if (_loading)
          const Center(child: CircularProgressIndicator())
        else ...<Widget>[
          ArvionCard(
            child: FieldRow(
              children: <Widget>[
                AppDropdown<int>(
                  label: l10n.t('purchases.supplier'),
                  value: _supplierId,
                  items: <DropdownMenuItem<int>>[
                    for (final Party supplier in _suppliers)
                      DropdownMenuItem<int>(
                        value: supplier.id,
                        child: Text(supplier.name),
                      ),
                  ],
                  onChanged: (int? value) => setState(() => _supplierId = value),
                ),
                AppDateField(
                  label: l10n.t('common.date'),
                  value: _date,
                  months: l10n.shortMonths,
                  onChanged: (DateTime value) => setState(() => _date = value),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          ArvionCard(
            title: l10n.t('purchases.items'),
            trailing: TextButton.icon(
              onPressed: () => setState(() => _lines.add(_PurchaseLine())),
              icon: const Icon(Icons.add_rounded, size: 16),
              label: Text(l10n.t('sales.addItem')),
            ),
            child: Column(
              children: <Widget>[
                for (final _PurchaseLine line in _lines)
                  Container(
                    margin: const EdgeInsets.only(bottom: AppSpacing.md),
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadii.md),
                      border: Border.all(color: palette.divider),
                    ),
                    child: Column(
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: AppDropdown<int>(
                                label: l10n.t('common.item'),
                                value: line.productId,
                                hint: l10n.t('sales.selectProduct'),
                                items: <DropdownMenuItem<int>>[
                                  for (final Product product in _products)
                                    DropdownMenuItem<int>(
                                      value: product.id,
                                      child: Text(product.name),
                                    ),
                                ],
                                onChanged: (int? value) =>
                                    _selectProduct(line, value),
                              ),
                            ),
                            IconButton(
                              onPressed: _lines.length == 1
                                  ? null
                                  : () => setState(() {
                                        line.dispose();
                                        _lines.remove(line);
                                      }),
                              icon: Icon(Icons.delete_outline_rounded,
                                  size: 18, color: palette.error),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.sm,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: <Widget>[
                            SizedBox(
                              width: 90,
                              child: AppNumberField(
                                label: l10n.t('common.quantityShort'),
                                controller: line.quantity,
                                onChanged: (double? value) => setState(
                                  () => line.quantityValue = value ?? 0,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 120,
                              child: AppMoneyField(
                                label: l10n.t('common.rate'),
                                controller: line.price,
                                symbol: profile.currencySymbol,
                                onChanged: (int? value) => setState(
                                  () => line.priceMinor = value ?? 0,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 104,
                              child: AppMoneyField(
                                label: l10n.t('common.discount'),
                                controller: line.discount,
                                onChanged: (int? value) => setState(
                                  () => line.discountMinor = value ?? 0,
                                ),
                              ),
                            ),
                            Text(
                              money(line.totalMinor),
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setState(() => _lines.add(_PurchaseLine())),
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: Text(l10n.t('sales.addItem')),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          context.useCompactTables
              ? Column(
                  children: <Widget>[
                    _detailsCard(l10n, profile),
                    const SizedBox(height: AppSpacing.lg),
                    _totalsCard(l10n, money, palette),
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(flex: 3, child: _detailsCard(l10n, profile)),
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(flex: 2, child: _totalsCard(l10n, money, palette)),
                  ],
                ),
        ],
        const SizedBox(height: AppSpacing.xxl),
      ],
    );
  }

  Widget _detailsCard(AppLocalizations l10n, BusinessProfile profile) {
    return ArvionCard(
      title: l10n.t('common.details'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          FieldRow(
            children: <Widget>[
              AppMoneyField(
                label: l10n.t('common.paid'),
                controller: _paid,
                symbol: profile.currencySymbol,
                onChanged: (int? value) => setState(() => _paidMinor = value ?? 0),
              ),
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
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          AppMoneyField(
            label: l10n.t('common.discount'),
            controller: _discount,
            symbol: profile.currencySymbol,
            onChanged: (int? value) => setState(() => _discountMinor = value ?? 0),
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            label: l10n.t('common.notes'),
            controller: _note,
            maxLines: 2,
          ),
        ],
      ),
    );
  }

  Widget _totalsCard(
    AppLocalizations l10n,
    String Function(int) money,
    AppPalette palette,
  ) {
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

    final int due = InvoiceCalculator.dueMinor(_total, _paidMinor);
    return ArvionCard(
      title: l10n.t('common.summary'),
      child: Column(
        children: <Widget>[
          row(l10n.t('common.subtotal'), money(_subtotal)),
          if (_lineDiscounts + _discountMinor > 0)
            row(l10n.t('common.discount'), '- ${money(_lineDiscounts + _discountMinor)}'),
          Divider(color: palette.divider, height: 18),
          row(l10n.t('common.total'), money(_total), bold: true),
          row(l10n.t('common.paid'), money(_paidMinor)),
          row(l10n.t('common.due'), money(due), bold: true, color: palette.error),
        ],
      ),
    );
  }
}
