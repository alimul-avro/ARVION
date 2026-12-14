import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/providers.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/money.dart';
import '../../shared/widgets/dialogs.dart';
import '../../shared/widgets/fields.dart';
import 'party.dart';

/// Create/edit dialog shared by customers and suppliers.
class PartyFormDialog extends ConsumerStatefulWidget {
  const PartyFormDialog({super.key, required this.kind, this.party});

  final PartyKind kind;
  final Party? party;

  @override
  ConsumerState<PartyFormDialog> createState() => _PartyFormDialogState();
}

class _PartyFormDialogState extends ConsumerState<PartyFormDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _name =
      TextEditingController(text: widget.party?.name ?? '');
  late final TextEditingController _phone =
      TextEditingController(text: widget.party?.phone ?? '');
  late final TextEditingController _email =
      TextEditingController(text: widget.party?.email ?? '');
  late final TextEditingController _address =
      TextEditingController(text: widget.party?.address ?? '');
  late final TextEditingController _note =
      TextEditingController(text: widget.party?.note ?? '');
  late final TextEditingController _opening = TextEditingController(
    text: widget.party == null
        ? '0'
        : MoneyFormat.plain(widget.party!.openingBalanceMinor, grouping: false),
  );
  late bool _active = widget.party?.isActive ?? true;
  bool _busy = false;
  int _openingMinor = 0;

  @override
  void initState() {
    super.initState();
    _openingMinor = widget.party?.openingBalanceMinor ?? 0;
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _address.dispose();
    _note.dispose();
    _opening.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_formKey.currentState?.validate() != true) return;
    setState(() => _busy = true);
    try {
      final Party party = Party(
        id: widget.party?.id,
        name: _name.text.trim(),
        phone: _phone.text.trim(),
        email: _email.text.trim(),
        address: _address.text.trim(),
        note: _note.text.trim(),
        openingBalanceMinor: _openingMinor,
        isActive: _active,
      );
      final repo = widget.kind.isCustomer
          ? ref.read(customerRepositoryProvider)
          : ref.read(supplierRepositoryProvider);
      await repo.save(party);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() => _busy = false);
        showAppSnack(context, describeError(context, error), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool isCustomer = widget.kind.isCustomer;
    return AppFormDialog(
      title: widget.party == null
          ? (isCustomer ? l10n.t('customers.add') : l10n.t('suppliers.add'))
          : (isCustomer ? l10n.t('customers.edit') : l10n.t('suppliers.edit')),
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
              textCapitalization: TextCapitalization.words,
              validator: (String? value) =>
                  (value == null || value.trim().isEmpty)
                      ? l10n.t('errors.required')
                      : null,
            ),
            const SizedBox(height: AppSpacing.md),
            FieldRow(
              children: <Widget>[
                AppTextField(
                  label: l10n.t('common.phone'),
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                ),
                AppTextField(
                  label: l10n.t('common.email'),
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: l10n.t('common.address'),
              controller: _address,
              maxLines: 2,
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: AppSpacing.md),
            AppMoneyField(
              label: isCustomer
                  ? l10n.t('customers.openingBalance')
                  : l10n.t('suppliers.openingBalance'),
              controller: _opening,
              onChanged: (int? value) => _openingMinor = value ?? 0,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: l10n.t('common.notes'),
              controller: _note,
              maxLines: 2,
            ),
            const SizedBox(height: AppSpacing.md),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _active,
              onChanged: (bool value) => setState(() => _active = value),
              title: Text(l10n.t('common.active')),
            ),
          ],
        ),
      ),
    );
  }
}
