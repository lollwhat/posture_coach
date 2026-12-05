/// Guard: colours come from the theme, not from literals (visual design
/// spec sections 3 and 6).
///
/// Every colour value lives in `lib/app/theme/tokens.dart`; widgets read
/// them through `Theme.of(context)` and `CoachColors`. A `Color(0x…)`,
/// `Color.fromARGB`/`fromRGBO` or `Colors.` literal anywhere else in `lib/`
/// fails this test. The spec asks this of `lib/features/`; the shared
/// widgets and the rest of `lib/` are held to it too.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The one file allowed to write colour values.
const _tokenFile = 'lib/app/theme/tokens.dart';

/// Files allowed a literal for now, with the reason. The spec allows the
/// privacy cover until M11 moves it to `camera`; no privacy cover exists
/// yet, so the list is empty.
const _allowed = <String, String>{};

final _literal = RegExp(
  r'\bColor\s*\(\s*(0x|\d)|\bColor\s*\.\s*from(ARGB|RGBO)?\s*\(|'
  r'(?<![\w.])(Cupertino)?Colors\s*\.|\bHS[LV]Color\s*\.\s*fromAHS[LV]',
);

/// Drops `//` comments (doc comments included) so prose about colours does
/// not trip the guard. Good enough for this code base: no `//` inside
/// strings in `lib/`.
String _code(String line) {
  final i = line.indexOf('//');
  return i < 0 ? line : line.substring(0, i);
}

List<String> literalsIn(Directory root) {
  final hits = <String>[];
  final files =
      root
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  for (final file in files) {
    final path = file.path.replaceAll(r'\', '/');
    if (path.endsWith(_tokenFile) || _allowed.keys.any(path.endsWith)) {
      continue;
    }
    final lines = file.readAsLinesSync();
    for (final (i, line) in lines.indexed) {
      if (_literal.hasMatch(_code(line))) {
        hits.add('$path:${i + 1}: ${line.trim()}');
      }
    }
  }
  return hits;
}

void main() {
  test('no colour literals in lib/ outside the token file', () {
    final hits = literalsIn(Directory('lib'));
    expect(
      hits,
      isEmpty,
      reason:
          'Use a role from Theme.of(context).colorScheme or '
          'CoachColors.of(context); add new values only to $_tokenFile.\n'
          '${hits.join('\n')}',
    );
  });

  test('the token file exists and holds the colour values', () {
    final tokens = File(_tokenFile).readAsStringSync();
    expect(_literal.hasMatch(tokens), isTrue);
  });

  test('the pattern catches each literal form and ignores theme reads', () {
    for (final bad in [
      'color: Color(0xFFFF0000),',
      'color: Color( 0xff000000 ),',
      'color: Colors.red,',
      'color: Colors.black54,',
      'Color.fromARGB(255, 0, 0, 0)',
      'Color.fromRGBO(0, 0, 0, 1)',
      'Color.from(alpha: 1, red: 1, green: 0, blue: 0)',
      'Color(4294901760)',
      'CupertinoColors.systemRed',
      'HSLColor.fromAHSL(1, 0, 1, 0.5).toColor()',
      'HSVColor.fromAHSV(1, 0, 1, 1).toColor()',
    ]) {
      expect(_literal.hasMatch(_code(bad)), isTrue, reason: bad);
    }
    for (final ok in [
      'color: colors.camera,',
      'final colors = CoachColors.of(context);',
      'CoachColors.of(context).onCamera',
      '// Colors.red would be wrong here',
      'scheme.onSurface.withValues(alpha: 0.5)',
      'HSVColor.fromColor(scheme.error)',
    ]) {
      expect(_literal.hasMatch(_code(ok)), isFalse, reason: ok);
    }
  });
}
