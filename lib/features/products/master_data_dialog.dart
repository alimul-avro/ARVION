import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/providers.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/dialogs.dart';
import '../../shared/widgets/fields.dart';
import 'product.dart';

enum MasterKind { category, unit }

/// Manage product categories and units from a single dialog.
Future<void> showMasterDataDialog(
  BuildContext context, {
  required MasterKind kind,
}) {
  return showDialog<void>(
    context: context,
    builder: (BuildContext context) => _MasterDataDialog(kind: kind),
  );
}

class _MasterDataDialog extends ConsumerStatefulWidget {
  const _MasterDataDialog({required this.kind});

  final MasterKind kind;

  @override
  ConsumerState<_MasterDataDialog> createState() => _MasterDataDialogState();
}

class _MasterDataDialogState extends ConsumerState<_MasterDataDialog> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _short = TextEditingController();
  List<Category> _categories = <Category>[];
  List<Unit> _units = <Unit>[];
  bool _busy = false;

  bool get _isCategory => widget.kind == MasterKind.category;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = ref.read(productRepositoryProvider);
    final List<Category> categories = await repo.categories();
    final List<Unit> units = await repo.units();
    if (!mounted) return;
    setState(() {
      _categories = categories;
      _units = units;
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _short.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (_name.text.trim().isEmpty) {
      showAppSnack(context, l10n.t('errors.required'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final repo = ref.read(productRepositoryProvider);
      if (_isCategory) {
        await repo.saveCategory(Category(name: _name.text.trim()));
      } else {
        await repo.saveUnit(
          Unit(
            name: _name.text.trim(),
            shortName: _short.text.trim().isEmpty
                ? _name.text.trim().toLowerCase()
                : _short.text.trim(),
          ),
        );
      }
      _name.clear();
      _short.clear();
      await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(Category? category, Unit? unit) async {
    final repo = ref.read(productRepositoryProvider);
    if (category?.id != null) await repo.deleteCategory(category!.id!);
    if (unit?.id != null) await repo.deleteUnit(unit!.id!);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(
        l10n.t(_isCategory ? 'products.categories' : 'products.units'),
        style: Theme.of(context).textTheme.titleLarge,
      ),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: AppTextField(
                    label: l10n.t(_isCategory ? 'products.categoryName' : 'products.unitName'),
                    controller: _name,
                    autofocus: true,
                  ),
                ),
                if (!_isCategory) ...<Widget>[
                  const SizedBox(width: AppSpacing.sm),
                  SizedBox(
                    width: 90,
                    child: AppTextField(
                      label: l10n.t('products.unitShort'),
                      controller: _short,
                    ),
                  ),
                ],
                const SizedBox(width: AppSpacing.sm),
                IconButton.filled(
                  onPressed: _busy ? null : _add,
                  icon: const Icon(Icons.add_rounded, size: 18),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Flexible(
              child: SizedBox(
                height: 260,
                child: ListView(
                  children: <Widget>[
                    if (_isCategory)
                      for (final Category category in _categories)
                        ListTile(
                          dense: true,
                          title: Text(category.name),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline_rounded, size: 18),
                            onPressed: () => _remove(category, null),
                          ),
                        )
                    else
                      for (final Unit unit in _units)
                        ListTile(
                          dense: true,
                          title: Text(unit.name),
                          subtitle: Text(unit.shortName),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline_rounded, size: 18),
                            onPressed: () => _remove(null, unit),
                          ),
                        ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.t('common.close')),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.t('common.done')),
        ),
      ],
    );
  }
}
