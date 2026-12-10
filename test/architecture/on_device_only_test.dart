/// Architecture guards for the on-device rule (NF-4, D10, CLAUDE.md).
///
/// These read the app's source, pubspec and Android manifest, so a change
/// that adds networking or lets the coaching path reach storage fails
/// `flutter test` instead of relying on review. They check imports and
/// identifiers, not runtime behaviour: compiling recording mode out of
/// normal builds (the `kRecordingMode` constant) is still a review point.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The app's runtime dependencies, exactly. A new dependency fails this
/// guard on purpose: check it makes no network calls and stores nothing
/// from the camera, then add it here in the same PR.
const _allowedDependencies = {
  'camera',
  'coach_core',
  'device_info_plus',
  'flutter',
  'flutter_riverpod',
  'flutter_tts',
  'go_router',
  'google_mlkit_pose_detection',
  'path_provider',
  'shared_preferences',
  // Local SQLite database for history (D24): platform channels to the
  // system SQLite, no network.
  'sqflite',
  // Voice commands (D58): the OS speech recognizer, used only with
  // on-device recognition (checked below).
  'speech_to_text',
};

/// The one file that may use `speech_to_text` (D58).
const _speechListener = 'lib/platform/speech/voice_listener.dart';

/// APIs that open network connections (`dart:io`, `dart:html`).
final _networkApi = RegExp(
  r'\b(HttpClient|HttpServer|HttpRequest|WebSocket|SecureSocket|'
  r'ServerSocket|RawSocket|RawSecureSocket|RawDatagramSocket|Socket|'
  r'InternetAddress)\b',
);

/// `camera` plugin APIs that write images or video to disk without
/// importing `dart:io`.
final _cameraSaveApi = RegExp(r'\b(takePicture|startVideoRecording|saveTo)\b');

/// The only file allowed the full `dart:io` (file writes). It saves fixtures
/// in the build-flag recording mode (D10) and is reachable only from it.
const _fileWriteAllowList = {'lib/platform/storage/fixture_file_store.dart'};

/// Concrete storage: what the coaching path must never reach. Persistence
/// (session history, D24) goes through a repository interface whose
/// implementation is wired in `lib/main.dart`.
bool _isStorage(String path) => path.startsWith('lib/platform/storage/');
const _storagePackages = {'path_provider', 'shared_preferences', 'sqflite'};

final _directive = RegExp(
  r'''^\s*(?:import|export|part)\s+(['"][^;]*);''',
  multiLine: true,
);
final _quoted = RegExp(r'''['"]([^'"]+)['"]''');

class _Directive {
  _Directive(this.uris, this.text);

  /// Every URI in the directive, including conditional-import alternatives
  /// (`import 'a.dart' if (dart.library.io) 'dart:io';`).
  final List<String> uris;
  final String text;

  bool get isConditional => uris.length > 1;
}

class _Source {
  _Source(this.path, this.text);
  final String path;
  final String text;

  late final List<_Directive> directives = [
    for (final m in _directive.allMatches(text))
      _Directive(
        _quoted.allMatches(m.group(1)!).map((q) => q.group(1)!).toList(),
        m.group(1)!,
      ),
  ];

  Iterable<String> get uris => directives.expand((d) => d.uris);

  /// Repo-relative paths of the app files this one imports.
  Iterable<String> get localImports sync* {
    for (final uri in uris) {
      if (uri.startsWith('package:posture_coach/')) {
        yield 'lib/${uri.substring('package:posture_coach/'.length)}';
      } else if (!uri.contains(':')) {
        yield Uri.parse(path).resolve(uri).path;
      }
    }
  }

  /// Package names this file imports (`package:<name>/…`).
  Iterable<String> get packages => uris
      .where((u) => u.startsWith('package:'))
      .map((u) => u.substring('package:'.length).split('/').first);

  /// Source with comments removed, so doc comments naming an API don't
  /// count. Not string-aware: a literal containing `/*` or `//` can hide
  /// code after it, so keep such literals out of `lib/` or review them.
  String get code => text
      .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '')
      .replaceAll(RegExp(r'//[^\n]*'), '');
}

List<_Source> _libSources() =>
    Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        // Forward slashes, so path checks also work on Windows.
        .map((f) => _Source(f.path.replaceAll(r'\', '/'), f.readAsStringSync()))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));

/// Files that import [target], excluding [target] itself.
List<String> _importersOf(
  List<_Source> sources,
  bool Function(String) target,
) => [
  for (final s in sources)
    if (!target(s.path) && s.localImports.any(target)) s.path,
];

/// Every app file reachable by imports from files matching [roots].
Set<String> _reachableFrom(List<_Source> sources, bool Function(String) roots) {
  final byPath = {for (final s in sources) s.path: s};
  final seen = <String>{};
  final pending = [...byPath.keys.where(roots)];
  while (pending.isNotEmpty) {
    final path = pending.removeLast();
    if (!seen.add(path)) continue;
    pending.addAll(byPath[path]?.localImports ?? const <String>[]);
  }
  return seen;
}

void main() {
  // `flutter test` runs with the app root as the working directory.
  final sources = _libSources();

  test('lib/ has Dart files to check', () {
    expect(sources, isNotEmpty);
  });

  group('no networking (NF-4)', () {
    test('pubspec.yaml dependencies are exactly the reviewed set', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      final section = RegExp(
        r'^dependencies:\s*\n((?:[ \t]+.*\n|\s*\n)*)',
        multiLine: true,
      ).firstMatch(pubspec)!.group(1)!;
      final names = RegExp(
        r'^  ([a-z0-9_]+):',
        multiLine: true,
      ).allMatches(section).map((m) => m.group(1)!).toSet();
      expect(names, _allowedDependencies);
    });

    test('lib/ imports only reviewed packages', () {
      expect([
        for (final s in sources)
          for (final p in s.packages)
            if (p != 'posture_coach' && !_allowedDependencies.contains(p))
              '${s.path}: package:$p',
      ], isEmpty);
    });

    test('lib/ uses no socket or HTTP APIs and no web libraries', () {
      final violations = <String>[];
      for (final s in sources) {
        for (final m in _networkApi.allMatches(s.code)) {
          violations.add('${s.path}: ${m.group(0)}');
        }
        for (final uri in s.uris) {
          if (uri == 'dart:html' || uri == 'dart:js_interop') {
            violations.add('${s.path}: $uri');
          }
        }
      }
      expect(violations, isEmpty);
    });

    test('speech is recognised on the device only (D58)', () {
      // Only the listener uses the package, and every listen it starts
      // requires on-device recognition, so audio never goes to a server.
      expect([
        for (final s in sources)
          if (s.path != _speechListener &&
              s.packages.contains('speech_to_text'))
            s.path,
      ], isEmpty);
      final code = sources.firstWhere((s) => s.path == _speechListener).code;
      final listens = RegExp(r'\.listen\(').allMatches(code).length;
      final onDevice = RegExp(r'\bonDevice:\s*true\b').allMatches(code).length;
      expect(listens, greaterThan(0));
      expect(onDevice, listens);
      expect(code, isNot(contains(RegExp(r'\bonDevice:\s*false\b'))));
    });

    test('Android release manifest requests no INTERNET permission', () {
      // Debug and profile manifests add it for hot reload; the main
      // manifest is what a normal release build ships.
      final manifest = File(
        'android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync();
      expect(manifest, isNot(contains('android.permission.INTERNET')));
    });
  });

  group('no camera or landmark storage (NF-4, D10)', () {
    test('no conditional imports (they can hide dart:io or dart:ui)', () {
      expect([
        for (final s in sources)
          for (final d in s.directives)
            if (d.isConditional) '${s.path}: ${d.text}',
      ], isEmpty);
    });

    test('dart:io is imported only for Platform, except the fixture store', () {
      expect([
        for (final s in sources)
          for (final d in s.directives)
            if (d.uris.contains('dart:io') &&
                !RegExp(r"^'dart:io'\s+show\s+Platform$").hasMatch(d.text) &&
                !_fileWriteAllowList.contains(s.path))
              '${s.path}: ${d.text}',
      ], isEmpty);
    });

    test('lib/ uses no camera APIs that save images or video', () {
      expect([
        for (final s in sources)
          for (final m in _cameraSaveApi.allMatches(s.code))
            '${s.path}: ${m.group(0)}',
      ], isEmpty);
    });

    test('the coaching path never reaches concrete storage', () {
      // Transitive: a coaching file importing a provider that imports
      // storage fails too.
      final reachable = _reachableFrom(
        sources,
        (p) =>
            p.startsWith('lib/features/coaching/') ||
            p.startsWith('lib/platform/pose/'),
      );
      expect([
        for (final s in sources.where((s) => reachable.contains(s.path))) ...[
          if (_isStorage(s.path)) s.path,
          for (final p in s.packages)
            if (_storagePackages.contains(p)) '${s.path}: package:$p',
        ],
      ], isEmpty);
    });

    test('the fixture store is used only by recording mode', () {
      expect(
        _importersOf(sources, _fileWriteAllowList.contains),
        everyElement(startsWith('lib/features/recording/')),
      );
    });

    test('recording mode is reachable only through the dev tools screen', () {
      bool inRecording(String p) => p.startsWith('lib/features/recording/');
      expect(_importersOf(sources, inRecording), ['lib/app/dev_tools.dart']);
    });
  });
}
