import 'dart:async';

import 'package:alchemist/alchemist.dart';

/// Runs before every test file. Only CI goldens are used: text is drawn as
/// blocks (Ahem font), so the snapshots match on Windows, macOS and the
/// GitHub Actions Linux runner. Platform goldens would differ per OS.
Future<void> testExecutable(FutureOr<void> Function() testMain) {
  return AlchemistConfig.runWithConfig(
    config: const AlchemistConfig(
      platformGoldensConfig: PlatformGoldensConfig(enabled: false),
    ),
    run: () async => testMain(),
  );
}
