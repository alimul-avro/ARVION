import 'dart:io';

import 'package:arvion/app/app.dart';
import 'package:arvion/core/models/business_profile.dart';
import 'package:arvion/core/providers.dart';
import 'package:arvion/core/services/profile_repository.dart';
import 'package:arvion/core/services/session.dart';
import 'package:arvion/features/accounts/account.dart';
import 'package:arvion/features/accounts/account_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

bool sqliteReady = false;

void main() {
  setUpAll(() async {
    try {
      final AppSession probe = AppSession.forTesting();
      await probe.database.selectRows('SELECT 1 AS value');
      await probe.close();
      if (probe.rootDirectory.existsSync()) {
        probe.rootDirectory.deleteSync(recursive: true);
      }
      sqliteReady = true;
    } catch (_) {
      sqliteReady = false;
    }
  });

  testWidgets('ArvionApp renders desktop dashboard in light, dark, and Bangla '
      'without layout overflows', (WidgetTester tester) async {
    if (!sqliteReady) return markTestSkipped('sqlite3 not available');

    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final AppSession session = AppSession.forTesting();
    addTearDown(() async {
      await session.close();
      final Directory dir = session.rootDirectory;
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });

    final ProfileRepository profiles = ProfileRepository(session.database);
    await profiles.save(
      const BusinessProfile(
        name: 'ARVION Demo',
        themeMode: ThemeMode.light,
        localeCode: 'en',
        setupComplete: true,
      ),
    );
    await AccountRepository(session.database).save(
      const Account(name: 'Cash', openingBalanceMinor: 100000),
    );

    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[sessionProvider.overrideWithValue(session)],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const ArvionApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ARVION'), findsWidgets);
    expect(tester.takeException(), isNull);

    // Switch live to dark theme and Bangla locale.
    await container
        .read(profileProvider.notifier)
        .setThemeMode(ThemeMode.dark);
    await container.read(profileProvider.notifier).setLocale('bn');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('ArvionApp renders mobile dashboard at 390x844 without overflows',
      (WidgetTester tester) async {
    if (!sqliteReady) return markTestSkipped('sqlite3 not available');

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final AppSession session = AppSession.forTesting();
    addTearDown(() async {
      await session.close();
      final Directory dir = session.rootDirectory;
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });

    await ProfileRepository(session.database).save(
      const BusinessProfile(
        name: 'ARVION Mobile',
        themeMode: ThemeMode.dark,
        localeCode: 'en',
        setupComplete: true,
      ),
    );
    await AccountRepository(session.database).save(
      const Account(name: 'Cash', openingBalanceMinor: 50000),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[sessionProvider.overrideWithValue(session)],
        child: const ArvionApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
