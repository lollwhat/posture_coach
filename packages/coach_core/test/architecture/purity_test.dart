/// Architecture guard: coach_core stays pure Dart (CLAUDE.md, Architecture).
///
/// These tests read the package's own source and pubspec, so a Flutter or
/// plugin import fails `dart test` instead of relying on review.
library;

import 'dart:io';

import 'package:test/test.dart';

/// `dart:` libraries coach_core may use. Everything here runs on the plain
/// Dart VM with no device, file system or network access.
const _allowedDartLibraries = {
  'dart:async',
  'dart:collection',
  'dart:convert',
  'dart:core',
  'dart:math',
  'dart:typed_data',
};

final _directive = RegExp(
  r'''^\s*(import|export|part)\s+(['"][^;]*);''',
  multiLine: true,
);
final _quoted = RegExp(r'''['"]([^'"]+)['"]''');

bool _allowed(String uri) => uri.startsWith('dart:')
    ? _allowedDartLibraries.contains(uri)
    : uri.startsWith('package:')
    ? uri.startsWith('package:coach_core/')
    : true; // relative import inside lib/

void main() {
  // `dart test` runs with the package root as the working directory.
  final libDir = Directory('lib');

  List<File> dartFiles() =>
      libDir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  test('lib/ has Dart files to check', () {
    expect(dartFiles(), isNotEmpty);
  });

  test('lib/ imports only pure dart: libraries and its own files', () {
    final violations = <String>[];
    for (final file in dartFiles()) {
      for (final m in _directive.allMatches(file.readAsStringSync())) {
        // Every URI, including conditional-import alternatives such as
        // `import 'stub.dart' if (dart.library.io) 'dart:io';`.
        for (final q in _quoted.allMatches(m.group(2)!)) {
          final uri = q.group(1)!;
          if (!_allowed(uri)) {
            violations.add('${file.path}: ${m.group(1)} $uri');
          }
        }
      }
    }
    expect(
      violations,
      isEmpty,
      reason:
          'coach_core must not depend on Flutter, plugins, dart:io or '
          'dart:ui. Move platform code to lib/platform/ in the app.',
    );
  });

  test('pubspec.yaml has no runtime dependencies', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    // A top-level `dependencies` key would let Flutter or a plugin in.
    // Only dev_dependencies (lints, test) are allowed.
    expect(
      RegExp(r'^dependencies\s*:', multiLine: true).hasMatch(pubspec),
      isFalse,
      reason: 'coach_core is pure Dart with no runtime dependencies.',
    );
    expect(
      pubspec.contains(RegExp(r'sdk:\s*flutter')),
      isFalse,
      reason: 'coach_core must not depend on the Flutter SDK.',
    );
  });
}
