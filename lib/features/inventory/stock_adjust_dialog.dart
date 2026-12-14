import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/providers.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/dialogs.dart';
import '../../shared/widgets/fields.dart';
import '../products/product.dart';

class StockAdjustDialog extends ConsumerStatefulWidget {
  const StockAdjustDialog({super.key, this.product});

  final Product? product;

  @override
  ConsumerState<StockAdjustDialog> createState() => _StockAdjustDialogState();
}

class _StockAdjustDialogState extends ConsumerState<StockAdjustDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _quantity = TextEditingController();
  final TextEditingController _reason = TextEditingController();
  List<Product> _products = <Product>[];
  int? _productId;
  DateTime _date = DateTime.now();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final List<Product> products = await ref
        .read(productRepositoryProvider)
        .search();
    if (!mounted) return;
    setState(() {
      _products = products.where((Product p) => !p.isService).toList(growable: false);
      _productId = widget.product?.id ?? (_products.isEmpty ? null : _products.first.id);
    });
  }

  @override
  void dispose() {
    _quantity.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (_formKey.currentState?.validate() != true) return;
    if (_productId == null) {
      showAppSnack(context, l10n.t('products.unitRequired'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(inventoryRepositoryProvider).adjust(
            productId: _productId!,
            quantity: double.tryParse(_quantity.text.trim()) ?? 0,
            reason: _reason.text.trim(),
            date: _date,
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
      title: l10n.t('inventory.adjust'),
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
            AppDropdown<int>(
              label: l10n.t('common.item'),
              value: _productId,
              items: <DropdownMenuItem<int>>[
                for (final Product product in _products)
                  DropdownMenuItem<int>(
                    value: product.id,
                    child: Text(
                      '${product.name} · ${product.currentStock.toStringAsFixed(0)}',
                    ),
                  ),
              ],
              onChanged: (int? value) => setState(() => _productId = value),
            ),
            const SizedBox(height: AppSpacing.md),
            AppNumberField(
              label: l10n.t('common.quantity'),
              controller: _quantity,
              autofocus: true,
              helper: l10n.t('inventory.quantityHint'),
              validator: (String? value) {
                final double? parsed = double.tryParse(value ?? '');
                if (parsed == null || parsed == 0) {
                  return l10n.t('errors.quantity');
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: l10n.t('inventory.reason'),
              controller: _reason,
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: AppSpacing.md),
            AppDateField(
              label: l10n.t('common.date'),
              value: _date,
              months: l10n.shortMonths,
              onChanged: (DateTime value) => setState(() => _date = value),
            ),
          ],
        ),
      ),
    );
  }
}
