import 'dart:async';

import 'package:alchemist/alchemist.dart';

/// Runs before every test file. Only CI goldens are used: text is drawn as
/// blocks (Ahem font), so the snapshots match on Windows, macOS and the
/// GitHub Actions Linux runner. Platform goldens would differ per OS.
///
/// Windows and Linux can still anti-alias a few edge pixels differently, so
/// up to 0.1% of pixels may differ. A real layout change moves thousands of
/// pixels and still fails.
Future<void> testExecutable(FutureOr<void> Function() testMain) {
  return AlchemistConfig.runWithConfig(
    config: const AlchemistConfig(
      platformGoldensConfig: PlatformGoldensConfig(enabled: false),
      ciGoldensConfig: CiGoldensConfig(diffThreshold: 0.001),
    ),
    run: () async => testMain(),
  );
}
