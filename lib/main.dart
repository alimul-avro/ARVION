import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'core/local_sync/sync_background.dart';
import 'core/providers.dart';
import 'core/services/app_updater.dart';
import 'core/services/session.dart';

/// ARVION entry point.
///
/// Everything is local: the SQLite file and attachments live in the per-user
/// application support directory, resolved at runtime (no absolute paths).
///
/// Android starts it with `--background` after a restart of the phone, when
/// only local sync is needed. Then the screens wait for a window.
Future<void> main(List<String> arguments) async {
  WidgetsFlutterBinding.ensureInitialized();
  // Listens from the start, because the window can come while the database opens.
  final Future<void>? window = arguments.contains('--background') ? firstWindow() : null;
  final AppSession session = await AppSession.create();
  final ProviderContainer container = ProviderContainer(
    overrides: <Override>[
      sessionProvider.overrideWithValue(session),
    ],
  );
  if (window != null) {
    container.read(localSyncProvider);
    await window;
  }
  _whenWindowCloses(container);
  runApp(
    UncontrolledProviderScope(container: container, child: const ArvionApp()),
  );
}

/// Local sync can go on after the window was closed. The PIN is then asked again when the
/// window comes back, and on Windows an update installs by itself meanwhile.
void _whenWindowCloses(ProviderContainer container) {
  final AppUpdater updater = AppUpdater.instance;
  final SyncBackground background = SyncBackground.instance;
  void lock() => container.read(unlockedProvider.notifier).state = false;
  Future<void> update() async {
    if (updater.step == UpdateStep.ready && await background.isHidden()) {
      await updater.installHidden();
    }
  }

  AppLifecycleListener(onDetach: lock);
  updater.addListener(update);
  background.onHidden = () {
    lock();
    update();
  };
}
