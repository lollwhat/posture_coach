import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/content_assets.dart';
import 'package:posture_coach/features/home/home_content.dart';

/// Home content loading and its gate (D19, D40, D43(b)). Not used by a
/// screen until M8.
void main() {
  /// Reads the project files, with [overrides] by path; a null override
  /// makes that asset missing. Records every path read.
  AssetReader reader(
    List<String> read, [
    Map<String, String?> overrides = const {},
  ]) => (path) async {
    read.add(path);
    if (overrides.containsKey(path)) {
      return overrides[path] ?? (throw StateError('Missing asset $path'));
    }
    return File(path).readAsStringSync();
  };

  Map<String, Object?> shippedJson(String path) =>
      jsonDecode(File(path).readAsStringSync()) as Map<String, Object?>;

  Future<HomeContentGate> gateWith(
    AssetReader read, {
    required bool allowPlaceholder,
  }) {
    final container = ProviderContainer(
      overrides: [
        assetReaderProvider.overrideWithValue(read),
        allowPlaceholderContentProvider.overrideWithValue(allowPlaceholder),
      ],
    );
    addTearDown(container.dispose);
    return container.read(homeContentGateProvider.future);
  }

  test('the shipped content loads without the intake questionnaire', () async {
    final read = <String>[];
    final content = await loadHomeContent(reader(read));
    expect(
      [for (final p in content.home.bodyParts) p.label],
      ['Shoulders and upper back', 'Hips and legs'],
    );
    expect(read, isNot(contains(endsWith('intake_questions.json'))));
    expect(read, containsAll([homePath, programmeRulesPath]));
  });

  test(
    'the shipped content passes the release gate with no banner (D19)',
    () async {
      final gate = await gateWith(reader([]), allowPlaceholder: false);
      expect(gate, isA<HomeContentReady>());
      expect((gate as HomeContentReady).showPlaceholderBanner, isFalse);
    },
  );

  test('placeholder content is refused unless allowed, then shown with a '
      'banner (D19)', () async {
    final home = shippedJson(homePath)..['status'] = 'placeholder';
    final read = reader([], {homePath: jsonEncode(home)});
    expect(
      await gateWith(read, allowPlaceholder: false),
      isA<HomeContentNotReady>(),
    );
    final debug = await gateWith(read, allowPlaceholder: true);
    expect(debug, isA<HomeContentReady>());
    expect((debug as HomeContentReady).showPlaceholderBanner, isTrue);
  });

  test(
    'a placeholder learn note is refused in a release build (D19)',
    () async {
      const path = 'assets/exercises/wall_slide.json';
      final wallSlide = shippedJson(path);
      (wallSlide['learn']! as Map<String, Object?>)['status'] = 'placeholder';
      expect(
        await gateWith(
          reader([], {path: jsonEncode(wallSlide)}),
          allowPlaceholder: false,
        ),
        isA<HomeContentNotReady>(),
      );
    },
  );

  test('a missing or malformed file, or files that do not fit together, '
      'stop the flow (D19)', () async {
    final unknown = shippedJson(homePath);
    ((unknown['bodyParts']! as List).first
        as Map<String, Object?>)['exercises'] = [
      'push_up_plus',
    ];
    for (final overrides in <Map<String, String?>>[
      {homePath: null},
      {programmeRulesPath: null},
      {'assets/exercises/split_squat.json': null},
      {homePath: '{not json'},
      {homePath: jsonEncode(unknown)},
    ]) {
      for (final allow in [false, true]) {
        expect(
          await gateWith(reader([], overrides), allowPlaceholder: allow),
          isA<HomeContentLoadFailed>(),
          reason: '${overrides.keys.single} (allow placeholder: $allow)',
        );
      }
    }
  });
}
