import 'dart:async';

import 'package:alchemist/alchemist.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/tolerant_golden_comparator.dart';

/// Runs before every test file.
///
/// Only CI goldens are used: text is drawn as blocks (Ahem font), so the
/// snapshots match on Windows, macOS and the GitHub Actions Linux runner.
/// Platform goldens would differ per OS.
///
/// Photos are still decoded and scaled with slightly different rounding on
/// each OS, so goldens are compared with [TolerantGoldenComparator]: tiny
/// colour noise is ignored, real visual changes still fail.
Future<void> testExecutable(FutureOr<void> Function() testMain) {
  final existing = goldenFileComparator;
  if (existing is LocalFileComparator) {
    goldenFileComparator = TolerantGoldenComparator.fromExisting(existing);
  }
  return AlchemistConfig.runWithConfig(
    config: const AlchemistConfig(
      platformGoldensConfig: PlatformGoldensConfig(enabled: false),
    ),
    run: () async => testMain(),
  );
}
