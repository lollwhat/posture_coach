/// Architecture guard: a normal build has no O2 timing log path (NF-4,
/// D10). The timing log (NF-1, NF-2) may write files on the device only in
/// recording builds.
///
/// Tests cannot build with and without the flag, so the normal-build half
/// is checked in the source: the only way to a file
/// writer is a compile-time constant that is false in a normal build.
library;

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/coaching/coaching_providers.dart';

String _code(String path) => File(path)
    .readAsStringSync()
    .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '')
    .replaceAll(RegExp(r'//[^\n]*'), '');

Map<String, String> _lib() => {
  for (final f in Directory('lib').listSync(recursive: true))
    if (f is File && f.path.endsWith('.dart'))
      f.path.replaceAll(r'\', '/'): _code(f.path),
};

List<String> _filesMatching(Map<String, String> lib, RegExp pattern) => [
  for (final MapEntry(key: path, value: code) in lib.entries)
    if (pattern.hasMatch(code)) path,
]..sort();

void main() {
  final lib = _lib();

  test('the flag is a compile-time constant: the recording flag, '
      'nothing else', () {
    final flags = _code('lib/app/build_flags.dart');
    expect(
      flags,
      contains(
        "const bool kRecordingMode = bool.fromEnvironment("
        "'RECORDING_MODE');",
      ),
    );
    expect(
      RegExp(r'const bool kTimingLogEnabled = kRecordingMode;').hasMatch(flags),
      isTrue,
    );
    expect(_filesMatching(lib, RegExp(r'\bkTimingLogEnabled\s*=')), [
      'lib/app/build_flags.dart',
    ]);
  });

  test('the file writer is created in one place, behind the flag', () {
    expect(_filesMatching(lib, RegExp(r'\bTimingLogFile\s*\(')), [
      'lib/app/dev_tools.dart',
    ]);
    final devTools = lib['lib/app/dev_tools.dart']!;
    expect(RegExp(r'\bTimingLogFile\s*\(').allMatches(devTools), hasLength(1));
    expect(
      RegExp(
        r'kTimingLogEnabled\s*\?\s*TimingLogFile\(\)\s*:\s*null',
      ).hasMatch(devTools),
      isTrue,
      reason: 'devTimingLogSink() must return null when the flag is off',
    );
  });

  test('timing logs are written only by the recording-mode writer', () {
    expect(_filesMatching(lib, RegExp(r'\bsaveTimingLog\s*\(')), [
      'lib/features/recording/timing_log_file.dart',
      'lib/platform/storage/fixture_file_store.dart',
    ]);
  });

  test('the sink is set only in main.dart, from devTimingLogSink()', () {
    expect(_filesMatching(lib, RegExp(r'timingLogSinkProvider\s*\.')), [
      'lib/main.dart',
    ]);
    expect(
      RegExp(
        r'timingLogSinkProvider\.overrideWithValue\(\s*devTimingLogSink\(\)\s*\)',
      ).hasMatch(lib['lib/main.dart']!),
      isTrue,
    );
  });

  test('without the override there is no sink, so no timing log', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(timingLogSinkProvider), isNull);
  });
}
