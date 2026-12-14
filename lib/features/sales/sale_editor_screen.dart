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
import 'sale.dart';

/// New sale screen. Adds products, computes totals with the shared
/// [InvoiceCalculator] and posts everything in one transaction.
class SaleEditorScreen extends ConsumerStatefulWidget {
  const SaleEditorScreen({super.key});

  @override
  ConsumerState<SaleEditorScreen> createState() => _SaleEditorScreenState();
}

class _LineState {
  _LineState();

  final TextEditingController description = TextEditingController();
  final TextEditingController quantity = TextEditingController(text: '1');
  final TextEditingController price = TextEditingController(text: '0');
  final TextEditingController discount = TextEditingController(text: '0');
  final TextEditingController tax = TextEditingController(text: '0');

  int? productId;
  int unitCostMinor = 0;
  double quantityValue = 1;
  int priceMinor = 0;
  int discountMinor = 0;
  int taxBps = 0;

  InvoiceLineInput toInput() => InvoiceLineInput(
        quantity: quantityValue,
        unitPriceMinor: priceMinor,
        discountMinor: discountMinor,
        taxRateBps: taxBps,
        unitCostMinor: unitCostMinor,
      );

  void dispose() {
    description.dispose();
    quantity.dispose();
    price.dispose();
    discount.dispose();
    tax.dispose();
  }
}

class _SaleEditorScreenState extends ConsumerState<SaleEditorScreen> {
  final TextEditingController _discount = TextEditingController(text: '0');
  final TextEditingController _paid = TextEditingController(text: '0');
  final TextEditingController _note = TextEditingController();
  final List<_LineState> _lines = <_LineState>[_LineState()];

  List<Party> _customers = <Party>[];
  List<Product> _products = <Product>[];
  List<Account> _accounts = <Account>[];
  int? _customerId;
  int? _accountId;
  DateTime _date = DateTime.now();
  int _discountMinor = 0;
  int _paidMinor = 0;
  bool _busy = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final List<Party> customers =
        await ref.read(customerRepositoryProvider).search();
    final List<Product> products =
        await ref.read(productRepositoryProvider).search();
    final List<Account> accounts =
        await ref.read(accountRepositoryProvider).all();
    if (!mounted) return;
    setState(() {
      _customers = customers;
      _products = products;
      _accounts = accounts;
      _accountId = accounts.isEmpty ? null : accounts.first.id;
      _loading = false;
    });
  }

  @override
  void dispose() {
    for (final _LineState line in _lines) {
      line.dispose();
    }
    _discount.dispose();
    _paid.dispose();
    _note.dispose();
    super.dispose();
  }

  InvoiceTotals get _totals => InvoiceCalculator.document(
        lines: _lines.map((_LineState line) => line.toInput()).toList(growable: false),
        documentDiscountMinor: _discountMinor,
      );

  void _addLine() => setState(() => _lines.add(_LineState()));

  void _removeLine(int index) {
    if (_lines.length == 1) return;
    setState(() {
      _lines[index].dispose();
      _lines.removeAt(index);
    });
  }

  void _selectProduct(_LineState line, int? productId) {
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
        line.description.text = product.name;
        line.priceMinor = product.salePriceMinor;
        line.price.text = MoneyFormat.plain(product.salePriceMinor, grouping: false);
        line.unitCostMinor = product.purchasePriceMinor;
        line.taxBps = 0;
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
      final SaleDraft draft = SaleDraft(
        customerId: _customerId,
        date: _date,
        discountMinor: _discountMinor,
        paidMinor: _paidMinor,
        accountId: _accountId,
        note: _note.text.trim(),
        lines: <SaleLineDraft>[
          for (final _LineState line in _lines)
            SaleLineDraft(
              productId: line.productId,
              description: line.description.text.trim(),
              quantity: line.quantityValue,
              unitPriceMinor: line.priceMinor,
              discountMinor: line.discountMinor,
              taxRateBps: line.taxBps,
              unitCostMinor: line.unitCostMinor,
            ),
        ],
      );
      final int id = await ref.read(salesRepositoryProvider).create(draft);
      if (!mounted) return;
      showAppSnack(context, l10n.t('sales.saved'));
      context.go('/sales/$id');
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
    final InvoiceTotals totals = _totals;

    String money(int minor) => MoneyFormat.format(
          minor,
          symbol: profile.currencySymbol,
          decimals: profile.currencyDecimals,
        );

    return ListView(
      padding: context.pagePadding,
      children: <Widget>[
        PageHeader(
          title: l10n.t('sales.new'),
          subtitle: l10n.t('sales.subtitle'),
          actions: <Widget>[
            OutlinedButton.icon(
              onPressed: () => context.go('/sales'),
              icon: const Icon(Icons.arrow_back_rounded, size: 16),
              label: Text(l10n.t('common.back')),
            ),
            FilledButton.icon(
              onPressed: _busy ? null : _save,
              icon: const Icon(Icons.check_rounded, size: 16),
              label: Text(l10n.t('sales.save')),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        if (_loading)
          const Center(child: CircularProgressIndicator())
        else ...<Widget>[
          ArvionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                FieldRow(
                  children: <Widget>[
                    AppDropdown<int>(
                      label: l10n.t('sales.customer'),
                      value: _customerId,
                      hint: l10n.t('sales.walkIn'),
                      items: <DropdownMenuItem<int>>[
                        for (final Party customer in _customers)
                          DropdownMenuItem<int>(
                            value: customer.id,
                            child: Text(customer.name),
                          ),
                      ],
                      onChanged: (int? value) => setState(() => _customerId = value),
                    ),
                    AppDateField(
                      label: l10n.t('common.date'),
                      value: _date,
                      months: l10n.shortMonths,
                      onChanged: (DateTime value) => setState(() => _date = value),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          ArvionCard(
            title: l10n.t('common.items'),
            trailing: TextButton.icon(
              onPressed: _addLine,
              icon: const Icon(Icons.add_rounded, size: 16),
              label: Text(l10n.t('sales.addItem')),
            ),
            child: Column(
              children: <Widget>[
                for (int i = 0; i < _lines.length; i++)
                  _LineEditor(
                    key: ValueKey<_LineState>(_lines[i]),
                    line: _lines[i],
                    products: _products,
                    onProductChanged: (int? value) =>
                        _selectProduct(_lines[i], value),
                    onChanged: () => setState(() {}),
                    onRemove: _lines.length == 1 ? null : () => _removeLine(i),
                    currencySymbol: profile.currencySymbol,
                  ),
                const SizedBox(height: AppSpacing.sm),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _addLine,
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
                    _paymentCard(l10n, profile, totals, money),
                    const SizedBox(height: AppSpacing.lg),
                    _totalsCard(l10n, totals, money, palette),
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(flex: 3, child: _paymentCard(l10n, profile, totals, money)),
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(flex: 2, child: _totalsCard(l10n, totals, money, palette)),
                  ],
                ),
        ],
        const SizedBox(height: AppSpacing.xxl),
      ],
    );
  }

  Widget _paymentCard(
    AppLocalizations l10n,
    BusinessProfile profile,
    InvoiceTotals totals,
    String Function(int) money,
  ) {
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
                helper: l10n.t('sales.paymentHint'),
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
    InvoiceTotals totals,
    String Function(int) money,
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
                    fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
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

    final int due = InvoiceCalculator.dueMinor(totals.totalMinor, _paidMinor);
    return ArvionCard(
      title: l10n.t('common.summary'),
      child: Column(
        children: <Widget>[
          row(l10n.t('common.subtotal'), money(totals.subtotalMinor)),
          if (totals.lineDiscountMinor + totals.documentDiscountMinor > 0)
            row(
              l10n.t('common.discount'),
              '- ${money(totals.lineDiscountMinor + totals.documentDiscountMinor)}',
            ),
          if (totals.taxMinor > 0)
            row(l10n.t('common.tax'), money(totals.taxMinor)),
          Divider(color: palette.divider, height: 18),
          row(l10n.t('common.total'), money(totals.totalMinor), bold: true),
          row(l10n.t('common.paid'), money(_paidMinor)),
          row(l10n.t('common.due'), money(due), bold: true, color: palette.error),
        ],
      ),
    );
  }
}

class _LineEditor extends StatelessWidget {
  const _LineEditor({
    super.key,
    required this.line,
    required this.products,
    required this.onProductChanged,
    required this.onChanged,
    required this.currencySymbol,
    this.onRemove,
  });

  final _LineState line;
  final List<Product> products;
  final ValueChanged<int?> onProductChanged;
  final VoidCallback onChanged;
  final VoidCallback? onRemove;
  final String currencySymbol;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final int lineTotal = InvoiceCalculator.line(line.toInput()).totalMinor;

    final Widget productField = AppDropdown<int>(
      label: l10n.t('common.item'),
      value: line.productId,
      hint: l10n.t('sales.selectProduct'),
      items: <DropdownMenuItem<int>>[
        for (final Product product in products)
          DropdownMenuItem<int>(
            value: product.id,
            child: Text(
              product.isService
                  ? product.name
                  : '${product.name} (${product.currentStock.toStringAsFixed(0)})',
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: onProductChanged,
    );

    final Widget numericFields = Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: <Widget>[
        SizedBox(
          width: 86,
          child: AppNumberField(
            label: l10n.t('common.quantityShort'),
            controller: line.quantity,
            onChanged: (double? value) {
              line.quantityValue = value ?? 0;
              onChanged();
            },
          ),
        ),
        SizedBox(
          width: 112,
          child: AppMoneyField(
            label: l10n.t('common.rate'),
            controller: line.price,
            symbol: currencySymbol,
            onChanged: (int? value) {
              line.priceMinor = value ?? 0;
              onChanged();
            },
          ),
        ),
        SizedBox(
          width: 96,
          child: AppMoneyField(
            label: l10n.t('common.discount'),
            controller: line.discount,
            onChanged: (int? value) {
              line.discountMinor = value ?? 0;
              onChanged();
            },
          ),
        ),
        SizedBox(
          width: 72,
          child: AppNumberField(
            label: l10n.t('common.tax'),
            controller: line.tax,
            onChanged: (double? value) {
              line.taxBps = ((value ?? 0) * 100).round();
              onChanged();
            },
          ),
        ),
      ],
    );

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: context.palette.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Expanded(child: productField),
              const SizedBox(width: AppSpacing.sm),
              IconButton(
                onPressed: onRemove,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: context.palette.error,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: <Widget>[
              Expanded(child: numericFields),
              const SizedBox(width: AppSpacing.sm),
              Text(
                MoneyFormat.format(lineTotal, symbol: currencySymbol),
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
