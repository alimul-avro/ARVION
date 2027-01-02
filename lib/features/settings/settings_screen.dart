import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/app_version.dart';
import '../../core/errors/app_exception.dart';
import '../../core/local_sync/local_sync_widgets.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/models/business_profile.dart';
import '../../core/providers.dart';
import '../../core/services/update_widgets.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/layout/responsive.dart';
import '../../core/branding/brand_logo.dart';
import '../../shared/widgets/arvion_card.dart';
import '../../shared/widgets/dialogs.dart';
import '../../shared/widgets/fields.dart';
import '../../shared/widgets/page_header.dart';

/// Settings: business identity, appearance, language, currency, document
/// numbering and the local app lock. Theme and language apply immediately;
/// text fields are saved with the Save button.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _owner;
  late final TextEditingController _address;
  late final TextEditingController _phone;
  late final TextEditingController _email;
  late final TextEditingController _website;
  late final TextEditingController _taxId;
  late final TextEditingController _currencyCode;
  late final TextEditingController _currencySymbol;
  late final TextEditingController _invoicePrefix;
  late final TextEditingController _purchasePrefix;
  late final TextEditingController _paymentPrefix;
  late final TextEditingController _expensePrefix;
  late final TextEditingController _footer;
  late final TextEditingController _terms;
  BusinessProfile _profile = const BusinessProfile();
  bool _initialised = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final BusinessProfile profile = ref.read(profileValueProvider);
    _profile = profile;
    _name = TextEditingController(text: profile.name);
    _owner = TextEditingController(text: profile.ownerName);
    _address = TextEditingController(text: profile.address);
    _phone = TextEditingController(text: profile.phone);
    _email = TextEditingController(text: profile.email);
    _website = TextEditingController(text: profile.website);
    _taxId = TextEditingController(text: profile.taxId);
    _currencyCode = TextEditingController(text: profile.currencyCode);
    _currencySymbol = TextEditingController(text: profile.currencySymbol);
    _invoicePrefix = TextEditingController(text: profile.invoicePrefix);
    _purchasePrefix = TextEditingController(text: profile.purchasePrefix);
    _paymentPrefix = TextEditingController(text: profile.paymentPrefix);
    _expensePrefix = TextEditingController(text: profile.expensePrefix);
    _footer = TextEditingController(text: profile.invoiceFooter);
    _terms = TextEditingController(text: profile.invoiceTerms);
    _initialised = true;
  }

  @override
  void dispose() {
    for (final TextEditingController controller in <TextEditingController>[
      _name,
      _owner,
      _address,
      _phone,
      _email,
      _website,
      _taxId,
      _currencyCode,
      _currencySymbol,
      _invoicePrefix,
      _purchasePrefix,
      _paymentPrefix,
      _expensePrefix,
      _footer,
      _terms,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (_formKey.currentState?.validate() != true) return;
    setState(() => _busy = true);
    try {
      await ref.read(profileProvider.notifier).persist(
            _profile.copyWith(
              name: _name.text.trim(),
              ownerName: _owner.text.trim(),
              address: _address.text.trim(),
              phone: _phone.text.trim(),
              email: _email.text.trim(),
              website: _website.text.trim(),
              taxId: _taxId.text.trim(),
              currencyCode: _currencyCode.text.trim().toUpperCase(),
              currencySymbol: _currencySymbol.text.trim(),
              invoicePrefix: _invoicePrefix.text.trim(),
              purchasePrefix: _purchasePrefix.text.trim(),
              paymentPrefix: _paymentPrefix.text.trim(),
              expensePrefix: _expensePrefix.text.trim(),
              invoiceFooter: _footer.text.trim(),
              invoiceTerms: _terms.text.trim(),
            ),
          );
      if (!mounted) return;
      showAppSnack(context, l10n.t('settings.saved'));
    } catch (error) {
      if (mounted) showAppSnack(context, describeError(context, error), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setPin() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextEditingController pin = TextEditingController();
    final TextEditingController confirm = TextEditingController();
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(l10n.t('settings.setPin')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              controller: pin,
              autofocus: true,
              obscureText: true,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: l10n.t('settings.pin')),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: confirm,
              obscureText: true,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: l10n.t('settings.confirmPin')),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.t('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(pin.text.length >= 4),
            child: Text(l10n.t('common.save')),
          ),
        ],
      ),
    );
    if (ok == true) {
      if (pin.text != confirm.text || pin.text.length < 4) {
        if (mounted) showAppSnack(context, l10n.t('settings.pinMismatch'), error: true);
      } else {
        await ref.read(profileProvider.notifier).setPin(pin.text);
        if (mounted) showAppSnack(context, l10n.t('settings.pinSet'));
      }
    }
    pin.dispose();
    confirm.dispose();
  }

  Future<void> _removePin() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (!await showConfirmDialog(
      context,
      title: l10n.t('settings.removePin'),
      message: l10n.t('settings.removePinBody'),
      confirmLabel: l10n.t('common.confirm'),
      cancelLabel: l10n.t('common.cancel'),
    )) {
      return;
    }
    await ref.read(profileProvider.notifier).removePin();
    if (mounted) showAppSnack(context, l10n.t('settings.pinRemoved'));
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = context.palette;
    final BusinessProfile profile = ref.watch(profileValueProvider);
    if (_initialised && profile.themeMode != _profile.themeMode) {
      _profile = _profile.copyWith(themeMode: profile.themeMode);
    }
    if (_initialised && profile.localeCode != _profile.localeCode) {
      _profile = _profile.copyWith(localeCode: profile.localeCode);
    }

    return Form(
      key: _formKey,
      child: ListView(
        padding: context.pagePadding,
        children: <Widget>[
          PageHeader(
            title: l10n.t('nav.settings'),
            subtitle: l10n.t('settings.subtitle'),
            actions: <Widget>[
              FilledButton.icon(
                onPressed: _busy ? null : _save,
                icon: const Icon(Icons.check_rounded, size: 16),
                label: Text(l10n.t('settings.save')),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          context.useCompactTables
              ? Column(
                  children: <Widget>[
                    _appearanceCard(l10n),
                    const SizedBox(height: AppSpacing.lg),
                    _businessCard(l10n),
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(flex: 3, child: _businessCard(l10n)),
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(flex: 2, child: _appearanceCard(l10n)),
                  ],
                ),
          const SizedBox(height: AppSpacing.lg),
          context.useCompactTables
              ? Column(
                  children: <Widget>[
                    _documentsCard(l10n, palette),
                    const SizedBox(height: AppSpacing.lg),
                    _securityCard(l10n, profile),
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(flex: 3, child: _documentsCard(l10n, palette)),
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(flex: 2, child: _securityCard(l10n, profile)),
                  ],
                ),
          const SizedBox(height: AppSpacing.lg),
          ArvionCard(
            child: LocalSyncSettings(
              ref.watch(localSyncProvider),
              bengali: profile.localeCode == 'bn',
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          ArvionCard(
            title: UpdateTexts(bengali: profile.localeCode == 'bn').title,
            child: UpdateSettings(bengali: profile.localeCode == 'bn'),
          ),
          const SizedBox(height: AppSpacing.lg),
          ArvionCard(
            child: Row(
              children: <Widget>[
                const BrandMark(height: 30),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('ARVION $kAppVersion',
                          style: Theme.of(context).textTheme.titleSmall),
                      Text(
                        l10n.t('settings.aboutBody'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => context.go('/backup'),
                  child: Text(l10n.t('nav.backup')),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
        ],
      ),
    );
  }

  Widget _businessCard(AppLocalizations l10n) {
    return ArvionCard(
      title: l10n.t('settings.business'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AppTextField(
            label: l10n.t('settings.businessName'),
            controller: _name,
            validator: (String? value) =>
                (value ?? '').trim().isEmpty ? l10n.t('errors.required') : null,
          ),
          const SizedBox(height: AppSpacing.md),
          FieldRow(
            children: <Widget>[
              AppTextField(label: l10n.t('settings.owner'), controller: _owner),
              AppTextField(label: l10n.t('settings.phone'), controller: _phone),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            label: l10n.t('settings.address'),
            controller: _address,
            maxLines: 2,
          ),
          const SizedBox(height: AppSpacing.md),
          FieldRow(
            children: <Widget>[
              AppTextField(label: l10n.t('settings.email'), controller: _email),
              AppTextField(label: l10n.t('settings.website'), controller: _website),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          FieldRow(
            children: <Widget>[
              AppTextField(label: l10n.t('settings.taxId'), controller: _taxId),
              AppTextField(
                label: l10n.t('settings.currencyCode'),
                controller: _currencyCode,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          FieldRow(
            children: <Widget>[
              AppTextField(
                label: l10n.t('settings.currencySymbol'),
                controller: _currencySymbol,
              ),
              AppDropdown<int>(
                label: l10n.t('settings.decimals'),
                value: _profile.currencyDecimals,
                items: const <DropdownMenuItem<int>>[
                  DropdownMenuItem<int>(value: 0, child: Text('0')),
                  DropdownMenuItem<int>(value: 2, child: Text('2')),
                ],
                onChanged: (int? value) => setState(
                  () => _profile =
                      _profile.copyWith(currencyDecimals: value ?? 2),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _appearanceCard(AppLocalizations l10n) {
    final BusinessProfile profile = ref.watch(profileProvider).valueOrNull ??
        const BusinessProfile();
    return ArvionCard(
      title: l10n.t('settings.appearance'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(l10n.t('settings.theme'), style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: AppSpacing.sm),
          SegmentedButton<ThemeMode>(
            segments: <ButtonSegment<ThemeMode>>[
              ButtonSegment<ThemeMode>(
                value: ThemeMode.light,
                icon: const Icon(Icons.light_mode_outlined, size: 16),
                label: Text(l10n.t('settings.light')),
              ),
              ButtonSegment<ThemeMode>(
                value: ThemeMode.dark,
                icon: const Icon(Icons.dark_mode_outlined, size: 16),
                label: Text(l10n.t('settings.dark')),
              ),
              ButtonSegment<ThemeMode>(
                value: ThemeMode.system,
                icon: const Icon(Icons.brightness_auto_outlined, size: 16),
                label: Text(l10n.t('settings.system')),
              ),
            ],
            selected: <ThemeMode>{profile.themeMode},
            showSelectedIcon: false,
            onSelectionChanged: (Set<ThemeMode> value) async {
              await ref.read(profileProvider.notifier).setThemeMode(value.first);
              if (mounted) setState(() => _profile = _profile.copyWith(themeMode: value.first));
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(l10n.t('settings.language'),
              style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: AppSpacing.sm),
          SegmentedButton<String>(
            segments: <ButtonSegment<String>>[
              ButtonSegment<String>(value: 'en', label: Text(l10n.t('settings.english'))),
              ButtonSegment<String>(value: 'bn', label: Text(l10n.t('settings.bangla'))),
            ],
            selected: <String>{profile.localeCode},
            showSelectedIcon: false,
            onSelectionChanged: (Set<String> value) async {
              await ref.read(profileProvider.notifier).setLocale(value.first);
              if (mounted) setState(() => _profile = _profile.copyWith(localeCode: value.first));
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: <Widget>[
              Icon(Icons.info_outline_rounded,
                  size: 16, color: context.palette.textSecondary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l10n.t('settings.appearanceHint'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _documentsCard(AppLocalizations l10n, AppPalette palette) {
    return ArvionCard(
      title: l10n.t('settings.documents'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          FieldRow(
            children: <Widget>[
              AppTextField(
                label: l10n.t('settings.invoicePrefix'),
                controller: _invoicePrefix,
              ),
              AppTextField(
                label: l10n.t('settings.purchasePrefix'),
                controller: _purchasePrefix,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          FieldRow(
            children: <Widget>[
              AppTextField(
                label: l10n.t('settings.paymentPrefix'),
                controller: _paymentPrefix,
              ),
              AppTextField(
                label: l10n.t('settings.expensePrefix'),
                controller: _expensePrefix,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            label: l10n.t('settings.footer'),
            controller: _footer,
            maxLines: 2,
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            label: l10n.t('settings.terms'),
            controller: _terms,
            maxLines: 2,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.t('settings.numberingHint'),
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: palette.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _securityCard(AppLocalizations l10n, BusinessProfile profile) {
    return ArvionCard(
      title: l10n.t('settings.security'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            profile.hasPin ? l10n.t('settings.pinOn') : l10n.t('settings.pinOff'),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.t('settings.pinWarning'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: <Widget>[
              FilledButton.icon(
                onPressed: _setPin,
                icon: const Icon(Icons.lock_outline_rounded, size: 16),
                label: Text(
                  profile.hasPin ? l10n.t('settings.changePin') : l10n.t('settings.setPin'),
                ),
              ),
              if (profile.hasPin) ...<Widget>[
                const SizedBox(width: AppSpacing.sm),
                OutlinedButton(
                  onPressed: _removePin,
                  child: Text(l10n.t('settings.removePin')),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
