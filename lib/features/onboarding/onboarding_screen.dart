import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/branding/brand_logo.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/models/business_profile.dart';
import '../../core/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/money.dart';
import '../../shared/widgets/arvion_card.dart';
import '../../shared/widgets/dialogs.dart';
import '../../shared/widgets/fields.dart';
import '../accounts/account.dart';

/// First-run setup: business identity, opening balances, appearance.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _owner = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _address = TextEditingController();
  final TextEditingController _cash = TextEditingController(text: '0');
  final TextEditingController _bank = TextEditingController(text: '0');

  int _step = 0;
  String _currencyCode = 'BDT';
  String _currencySymbol = '৳';
  String _locale = 'en';
  ThemeMode _themeMode = ThemeMode.system;
  bool _busy = false;

  static const List<(String, String, int)> _currencies = <(String, String, int)>[
    ('BDT', '৳', 2),
    ('USD', '\$', 2),
    ('EUR', '€', 2),
    ('INR', '₹', 2),
    ('PKR', '₨', 2),
    ('AED', 'د.إ', 2),
    ('GBP', '£', 2),
    ('JPY', '¥', 0),
  ];

  @override
  void dispose() {
    _name.dispose();
    _owner.dispose();
    _phone.dispose();
    _address.dispose();
    _cash.dispose();
    _bank.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if ((_name.text.trim()).isEmpty) {
      showAppSnack(context, l10n.t('onboarding.requiredName'), error: true);
      setState(() => _step = 0);
      return;
    }
    setState(() => _busy = true);
    try {
      final int decimals = _currencies
          .firstWhere(( (String, String, int) c) => c.$1 == _currencyCode)
          .$3;
      final BusinessProfile profile = BusinessProfile(
        name: _name.text.trim(),
        ownerName: _owner.text.trim(),
        phone: _phone.text.trim(),
        address: _address.text.trim(),
        currencyCode: _currencyCode,
        currencySymbol: _currencySymbol,
        currencyDecimals: decimals,
        localeCode: _locale,
        themeMode: _themeMode,
      );
      final int cashMinor = MoneyFormat.parse(_cash.text, decimals: decimals) ?? 0;
      final int bankMinor = MoneyFormat.parse(_bank.text, decimals: decimals) ?? 0;

      final AccountRepositoryRef accounts = AccountRepositoryRef(ref);
      if (cashMinor != 0) {
        await accounts.save(
          Account(
            name: 'Cash',
            type: AccountType.cash,
            openingBalanceMinor: cashMinor,
          ),
        );
      } else {
        await accounts.save(const Account(name: 'Cash', type: AccountType.cash));
      }
      if (bankMinor != 0) {
        await accounts.save(
          Account(
            name: 'Bank',
            type: AccountType.bank,
            openingBalanceMinor: bankMinor,
          ),
        );
      }

      await ref.read(profileProvider.notifier).completeOnboarding(profile);
      ref.read(unlockedProvider.notifier).state = true;
    } catch (error) {
      if (mounted) showAppSnack(context, '$error', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Center(child: BrandLogo(height: 40)),
                  const SizedBox(height: AppSpacing.lg),
                  Center(
                    child: Text(
                      l10n.t('app.tagline'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  ArvionCard(
                    padding: const EdgeInsets.all(AppSpacing.xxl),
                    child: Form(
                      key: _formKey,
                      child: AnimatedSize(
                        duration: const Duration(milliseconds: 160),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Text(
                              l10n.t('onboarding.step', args: <String, String>{
                                'step': '${_step + 1}',
                                'total': '3',
                              }),
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(color: palette.primary),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              switch (_step) {
                                0 => l10n.t('onboarding.business'),
                                1 => l10n.t('onboarding.openingBalances'),
                                _ => l10n.t('onboarding.appearance'),
                              },
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              switch (_step) {
                                0 => l10n.t('onboarding.businessSubtitle'),
                                1 => l10n.t('onboarding.currency'),
                                _ => l10n.t('onboarding.appearanceSubtitle'),
                              },
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: AppSpacing.xl),
                            if (_step == 0) _businessStep(l10n),
                            if (_step == 1) _balancesStep(l10n),
                            if (_step == 2) _appearanceStep(l10n),
                            const SizedBox(height: AppSpacing.xxl),
                            Row(
                              children: <Widget>[
                                if (_step > 0)
                                  OutlinedButton(
                                    onPressed: _busy
                                        ? null
                                        : () => setState(() => _step -= 1),
                                    child: Text(l10n.t('common.previous')),
                                  ),
                                const Spacer(),
                                FilledButton(
                                  onPressed: _busy
                                      ? null
                                      : () {
                                          if (_step == 0 &&
                                              _formKey.currentState
                                                      ?.validate() !=
                                                  true) {
                                            return;
                                          }
                                          if (_step < 2) {
                                            setState(() => _step += 1);
                                          } else {
                                            _finish();
                                          }
                                        },
                                  child: Text(
                                    _step == 2
                                        ? l10n.t('onboarding.finish')
                                        : l10n.t('common.next'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    l10n.t('app.offline'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _businessStep(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppTextField(
          label: l10n.t('onboarding.businessName'),
          controller: _name,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          validator: (String? value) => (value == null || value.trim().isEmpty)
              ? l10n.t('errors.required')
              : null,
        ),
        const SizedBox(height: AppSpacing.md),
        FieldRow(
          children: <Widget>[
            AppTextField(
              label: l10n.t('onboarding.ownerName'),
              controller: _owner,
              textCapitalization: TextCapitalization.words,
            ),
            AppTextField(
              label: l10n.t('common.phone'),
              controller: _phone,
              keyboardType: TextInputType.phone,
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
        FieldRow(
          children: <Widget>[
            AppDropdown<String>(
              label: l10n.t('onboarding.currency'),
              value: _currencyCode,
              items: <DropdownMenuItem<String>>[
                for (final (String, String, int) currency in _currencies)
                  DropdownMenuItem<String>(
                    value: currency.$1,
                    child: Text('${currency.$1} · ${currency.$2}'),
                  ),
              ],
              onChanged: (String? value) {
                if (value == null) return;
                final (String, String, int) match = _currencies
                    .firstWhere(( (String, String, int) c) => c.$1 == value);
                setState(() {
                  _currencyCode = match.$1;
                  _currencySymbol = match.$2;
                });
              },
            ),
            AppDropdown<String>(
              label: l10n.t('onboarding.language'),
              value: _locale,
              items: <DropdownMenuItem<String>>[
                DropdownMenuItem<String>(
                  value: 'en',
                  child: Text(l10n.t('settings.english')),
                ),
                DropdownMenuItem<String>(
                  value: 'bn',
                  child: Text(l10n.t('settings.bangla')),
                ),
              ],
              onChanged: (String? value) {
                if (value != null) setState(() => _locale = value);
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _balancesStep(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppMoneyField(
          label: l10n.t('onboarding.cashOpening'),
          controller: _cash,
          symbol: _currencySymbol,
        ),
        const SizedBox(height: AppSpacing.md),
        AppMoneyField(
          label: l10n.t('onboarding.bankOpening'),
          controller: _bank,
          symbol: _currencySymbol,
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          l10n.t('settings.aboutText'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _appearanceStep(AppLocalizations l10n) {
    final AppPalette palette = context.palette;
    final List<(ThemeMode, String, IconData)> options = <(ThemeMode, String, IconData)>[
      (ThemeMode.light, l10n.t('onboarding.themeLight'), Icons.light_mode_rounded),
      (ThemeMode.dark, l10n.t('onboarding.themeDark'), Icons.dark_mode_rounded),
      (ThemeMode.system, l10n.t('onboarding.themeSystem'), Icons.brightness_auto_rounded),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final (ThemeMode, String, IconData) option in options)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: InkWell(
              onTap: () => setState(() => _themeMode = option.$1),
              borderRadius: BorderRadius.circular(AppRadii.md),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.md,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadii.md),
                  border: Border.all(
                    color: _themeMode == option.$1
                        ? palette.primary
                        : palette.border,
                    width: _themeMode == option.$1 ? 1.4 : 1,
                  ),
                  color: _themeMode == option.$1
                      ? palette.primarySoft
                      : Colors.transparent,
                ),
                child: Row(
                  children: <Widget>[
                    Icon(option.$3, size: 18, color: palette.primary),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(child: Text(option.$2)),
                    if (_themeMode == option.$1)
                      Icon(Icons.check_circle_rounded,
                          size: 18, color: palette.primary),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        Center(
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: palette.isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF5F7FA),
              borderRadius: BorderRadius.circular(AppRadii.lg),
              border: Border.all(color: palette.border),
            ),
            child: const BrandLogo(height: 34),
          ),
        ),
      ],
    );
  }
}

/// Small helper so onboarding can write accounts without exposing the raw
/// repository type in the widget signature.
class AccountRepositoryRef {
  AccountRepositoryRef(this.ref);

  final WidgetRef ref;

  Future<int> save(Account account) =>
      ref.read(accountRepositoryProvider).save(account);
}
