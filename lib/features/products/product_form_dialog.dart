import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/models/business_profile.dart';
import '../../core/providers.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/money.dart';
import '../../shared/widgets/dialogs.dart';
import '../../shared/widgets/fields.dart';
import 'master_data_dialog.dart';
import 'product.dart';

class ProductFormDialog extends ConsumerStatefulWidget {
  const ProductFormDialog({super.key, this.product});

  final Product? product;

  @override
  ConsumerState<ProductFormDialog> createState() => _ProductFormDialogState();
}

class _ProductFormDialogState extends ConsumerState<ProductFormDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _name =
      TextEditingController(text: widget.product?.name ?? '');
  late final TextEditingController _sku =
      TextEditingController(text: widget.product?.sku ?? '');
  late final TextEditingController _barcode =
      TextEditingController(text: widget.product?.barcode ?? '');
  late final TextEditingController _description =
      TextEditingController(text: widget.product?.description ?? '');
  late final TextEditingController _purchasePrice = TextEditingController(
    text: MoneyFormat.plain(widget.product?.purchasePriceMinor ?? 0, grouping: false),
  );
  late final TextEditingController _salePrice = TextEditingController(
    text: MoneyFormat.plain(widget.product?.salePriceMinor ?? 0, grouping: false),
  );
  late final TextEditingController _openingStock = TextEditingController(
    text: (widget.product?.openingStock ?? 0).toString(),
  );
  late final TextEditingController _minStock = TextEditingController(
    text: (widget.product?.minStock ?? 0).toString(),
  );
  late bool _isService = widget.product?.isService ?? false;
  late bool _active = widget.product?.isActive ?? true;
  late int? _categoryId = widget.product?.categoryId;
  late int? _unitId = widget.product?.unitId;
  int _purchaseMinor = 0;
  int _saleMinor = 0;
  List<Category> _categories = <Category>[];
  List<Unit> _units = <Unit>[];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _purchaseMinor = widget.product?.purchasePriceMinor ?? 0;
    _saleMinor = widget.product?.salePriceMinor ?? 0;
    _loadMasterData();
  }

  Future<void> _loadMasterData() async {
    final repo = ref.read(productRepositoryProvider);
    final List<Category> categories = await repo.categories();
    final List<Unit> units = await repo.units();
    if (!mounted) return;
    setState(() {
      _categories = categories;
      _units = units;
      if (_unitId == null && units.isNotEmpty) _unitId = units.first.id;
      if (_categoryId == null && categories.isNotEmpty) {
        _categoryId = categories.first.id;
      }
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _sku.dispose();
    _barcode.dispose();
    _description.dispose();
    _purchasePrice.dispose();
    _salePrice.dispose();
    _openingStock.dispose();
    _minStock.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_formKey.currentState?.validate() != true) return;
    setState(() => _busy = true);
    try {
      final Product product = Product(
        id: widget.product?.id,
        name: _name.text.trim(),
        sku: _sku.text.trim(),
        barcode: _barcode.text.trim(),
        categoryId: _categoryId,
        unitId: _unitId,
        description: _description.text.trim(),
        purchasePriceMinor: _purchaseMinor,
        salePriceMinor: _saleMinor,
        openingStock: double.tryParse(_openingStock.text.trim()) ?? 0,
        minStock: double.tryParse(_minStock.text.trim()) ?? 0,
        isService: _isService,
        isActive: _active,
      );
      await ref.read(productRepositoryProvider).save(product);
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
    final BusinessProfile profile = ref.watch(profileValueProvider);
    final bool isNew = widget.product == null;
    return AppFormDialog(
      title: isNew ? l10n.t('products.add') : l10n.t('products.edit'),
      busy: _busy,
      submitLabel: l10n.t('common.save'),
      cancelLabel: l10n.t('common.cancel'),
      onCancel: () => Navigator.of(context).pop(false),
      onSubmit: _save,
      maxWidth: 620,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppTextField(
              label: l10n.t('common.name'),
              controller: _name,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              validator: (String? value) =>
                  (value == null || value.trim().isEmpty)
                      ? l10n.t('errors.required')
                      : null,
            ),
            const SizedBox(height: AppSpacing.md),
            FieldRow(
              children: <Widget>[
                AppTextField(label: l10n.t('products.sku'), controller: _sku),
                AppTextField(
                  label: l10n.t('products.barcode'),
                  controller: _barcode,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            FieldRow(
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: AppDropdown<int>(
                        label: l10n.t('common.category'),
                        value: _categoryId,
                        items: <DropdownMenuItem<int>>[
                          for (final Category category in _categories)
                            DropdownMenuItem<int>(
                              value: category.id,
                              child: Text(category.name),
                            ),
                        ],
                        onChanged: (int? value) =>
                            setState(() => _categoryId = value),
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.t('products.categories'),
                      onPressed: () async {
                        await showMasterDataDialog(
                          context,
                          kind: MasterKind.category,
                        );
                        await _loadMasterData();
                      },
                      icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                    ),
                  ],
                ),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: AppDropdown<int>(
                        label: l10n.t('common.unit'),
                        value: _unitId,
                        items: <DropdownMenuItem<int>>[
                          for (final Unit unit in _units)
                            DropdownMenuItem<int>(
                              value: unit.id,
                              child: Text('${unit.name} (${unit.shortName})'),
                            ),
                        ],
                        onChanged: (int? value) => setState(() => _unitId = value),
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.t('products.units'),
                      onPressed: () async {
                        await showMasterDataDialog(context, kind: MasterKind.unit);
                        await _loadMasterData();
                      },
                      icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            FieldRow(
              children: <Widget>[
                AppMoneyField(
                  label: l10n.t('products.purchasePrice'),
                  controller: _purchasePrice,
                  symbol: profile.currencySymbol,
                  onChanged: (int? value) => _purchaseMinor = value ?? 0,
                ),
                AppMoneyField(
                  label: l10n.t('products.salePrice'),
                  controller: _salePrice,
                  symbol: profile.currencySymbol,
                  onChanged: (int? value) => _saleMinor = value ?? 0,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            if (!_isService)
              FieldRow(
                children: <Widget>[
                  AppNumberField(
                    label: l10n.t('products.openingStock'),
                    controller: _openingStock,
                    enabled: isNew,
                    helper: isNew ? null : l10n.t('inventory.adjust'),
                  ),
                  AppNumberField(
                    label: l10n.t('products.minStock'),
                    controller: _minStock,
                  ),
                ],
              ),
            const SizedBox(height: AppSpacing.sm),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _isService,
              onChanged: (bool value) => setState(() => _isService = value),
              title: Text(l10n.t('products.service')),
              subtitle: Text(
                l10n.t('products.type'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _active,
              onChanged: (bool value) => setState(() => _active = value),
              title: Text(l10n.t('common.active')),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              label: l10n.t('common.notes'),
              controller: _description,
              maxLines: 2,
            ),
          ],
        ),
      ),
    );
  }
}
