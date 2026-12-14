import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/branding/brand_logo.dart';
import '../core/localization/app_localizations.dart';
import '../core/providers.dart';
import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';

/// Optional local app lock.
///
/// This is a UI gate over local data, **not** database encryption - see
/// docs/TECHNICAL_BLUEPRINT.md (Security). A restart always re-locks.
class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  final TextEditingController _pin = TextEditingController();
  String? _error;
  bool _checking = false;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  void _submit() {
    final AppLocalizations l10n = AppLocalizations.of(context);
    setState(() => _checking = true);
    final bool ok = ref.read(profileProvider.notifier).verifyPin(_pin.text.trim());
    if (ok) {
      ref.read(unlockedProvider.notifier).state = true;
    } else {
      setState(() {
        _error = l10n.t('settings.wrongPin');
        _checking = false;
        _pin.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xxl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Center(child: BrandLogo(height: 38)),
                const SizedBox(height: AppSpacing.xxxl),
                Text(
                  l10n.t('settings.unlock'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  l10n.t('settings.enterPin'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.xl),
                TextField(
                  controller: _pin,
                  autofocus: true,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 22, letterSpacing: 8),
                  onSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: l10n.t('settings.pin'),
                    errorText: _error,
                    errorStyle: TextStyle(color: palette.error),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                FilledButton(
                  onPressed: _checking ? null : _submit,
                  child: Text(l10n.t('settings.unlock')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
