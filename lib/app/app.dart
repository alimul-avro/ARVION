import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/branding/brand_logo.dart';
import '../core/local_sync/local_sync.dart';
import '../core/local_sync/local_sync_widgets.dart';
import '../core/localization/app_localizations.dart';
import '../core/providers.dart';
import '../core/services/update_widgets.dart';
import '../core/theme/app_palette.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_tokens.dart';
import 'lock_screen.dart';
import 'router.dart';

class ArvionApp extends ConsumerWidget {
  const ArvionApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LocalSync sync = ref.watch(localSyncProvider);
    final AsyncValue<Object?> profile = ref.watch(profileProvider);
    final ThemeMode themeMode = ref.watch(themeModeProvider);
    final Locale locale = ref.watch(localeProvider);
    final bool unlocked = ref.watch(unlockedProvider);
    final dynamic value = profile.valueOrNull;
    final bool hasPin = (value?.hasPin as bool?) ?? false;

    const List<LocalizationsDelegate<dynamic>> delegates =
        <LocalizationsDelegate<dynamic>>[
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ];

    if (profile.isLoading) {
      return _material(
        themeMode: themeMode,
        locale: locale,
        delegates: delegates,
        home: const _SplashScreen(),
      );
    }

    if (hasPin && !unlocked) {
      return _material(
        themeMode: themeMode,
        locale: locale,
        delegates: delegates,
        home: const LockScreen(),
      );
    }

    return MaterialApp.router(
      title: 'ARVION',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: delegates,
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) => UpdateGate(
        bengali: locale.languageCode == 'bn',
        child: SyncNotice(
          sync,
          bengali: locale.languageCode == 'bn',
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    );
  }

  Widget _material({
    required ThemeMode themeMode,
    required Locale locale,
    required List<LocalizationsDelegate<dynamic>> delegates,
    required Widget home,
  }) {
    return MaterialApp(
      title: 'ARVION',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: delegates,
      home: home,
    );
  }
}

/// Shown while the profile and settings load (a few milliseconds on desktop).
class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const BrandLogo(height: 42),
            const SizedBox(height: AppSpacing.xl),
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: palette.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
