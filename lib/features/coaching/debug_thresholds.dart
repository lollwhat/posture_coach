/// Debug-only form-rule thresholds, for exercising the cue path on a device
/// (FC-4, FC-5) while every shipped threshold is still `null`.
///
/// ```bash
/// flutter run --profile \
///   --dart-define=DEBUG_THRESHOLDS=wall_slide.partial_range=1.2,split_squat.partial_depth=100
/// ```
///
/// The values typed there are **made up for testing the plumbing**. They are
/// not sourced, are never written into `assets/exercises/`, and must not be
/// used to judge form.
library;

import 'package:flutter/foundation.dart';

/// Raw `exercise.rule=value` pairs, comma separated. Empty in normal builds.
const String kDebugThresholds = String.fromEnvironment('DEBUG_THRESHOLDS');

/// Whether debug thresholds apply. A compile-time constant: `false` in every
/// release build (even if the define is left over from an earlier run) and
/// in any build made without the define, so the override code is removed by
/// the compiler and shipped rules stay disabled.
const bool kDebugThresholdsEnabled = !kReleaseMode && kDebugThresholds != '';

/// Timing given to an overridden rule whose data has none yet. Debug-only
/// engineering values, not FC-3 or FC-5 settings.
const double debugMinDurationMs = 500;
const double debugCoolDownMs = 5000;

/// Parses `exercise.rule=value,...` into `{exercise: {rule: value}}`.
///
/// Throws [FormatException] on anything malformed, so a typo is loud.
Map<String, Map<String, double>> parseDebugThresholds(String source) {
  final out = <String, Map<String, double>>{};
  for (final part in source.split(',')) {
    if (part.trim().isEmpty) continue;
    final match = RegExp(
      r'^\s*([a-z][a-z0-9_]*)\.([a-zA-Z][a-zA-Z0-9_]*)=(\S+)\s*$',
    ).firstMatch(part);
    final value = match == null ? null : double.tryParse(match.group(3)!);
    if (match == null || value == null || !value.isFinite) {
      throw FormatException(
        'DEBUG_THRESHOLDS: expected exercise.rule=number, got "$part"',
      );
    }
    (out[match.group(1)!] ??= {})[match.group(2)!] = value;
  }
  return out;
}

/// Returns a copy of one exercise's JSON with [overrides] (rule id to
/// threshold) applied. Rules that are not named are untouched.
///
/// Throws [FormatException] if a named rule does not exist.
Map<String, Object?> applyDebugThresholds(
  Map<String, Object?> exercise,
  Map<String, double> overrides,
) {
  final rules = [
    for (final r in (exercise['rules'] as List<Object?>? ?? const []))
      Map<String, Object?>.of(r! as Map<String, Object?>),
  ];
  for (final MapEntry(key: id, value: threshold) in overrides.entries) {
    final rule = rules.firstWhere(
      (r) => r['id'] == id,
      orElse: () => throw FormatException(
        'DEBUG_THRESHOLDS: ${exercise['id']} has no rule "$id"',
      ),
    );
    rule['threshold'] = threshold;
    rule['minDurationMs'] ??= debugMinDurationMs;
    rule['coolDownMs'] ??= debugCoolDownMs;
    rule['source'] =
        'DEBUG OVERRIDE (DEBUG_THRESHOLDS build flag): made-up test value, '
        'not a sourced threshold. Was: ${rule['source']}';
  }
  return {...exercise, 'rules': rules};
}
