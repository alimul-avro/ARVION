import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'core/providers.dart';
import 'core/services/session.dart';

/// ARVION entry point.
///
/// Everything is local: the SQLite file and attachments live in the per-user
/// application support directory, resolved at runtime (no absolute paths).
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final AppSession session = await AppSession.create();
  runApp(
    ProviderScope(
      overrides: <Override>[
        sessionProvider.overrideWithValue(session),
      ],
      child: const ArvionApp(),
    ),
  );
}
