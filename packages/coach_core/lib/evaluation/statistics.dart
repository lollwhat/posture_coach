import 'dart:math' as math;

/// z for a two-sided 95% interval.
const double z95 = 1.959963984540054;

/// A count out of a total, with a Wilson score 95% interval, which behaves
/// well for the small counts here (Wilson, 1927; recommended over the
/// normal approximation by Brown, Cai and DasGupta, 2001).
final class Proportion {
  const Proportion(this.count, this.total)
    : assert(count >= 0 && count <= total);

  final int count;
  final int total;

  /// `null` when [total] is 0.
  double? get value => total == 0 ? null : count / total;

  /// The 95% Wilson interval, or `null` when [total] is 0.
  (double, double)? get wilson95 {
    if (total == 0) return null;
    final n = total.toDouble(), p = count / n, z2 = z95 * z95;
    final centre = (p + z2 / (2 * n)) / (1 + z2 / n);
    final half =
        z95 * math.sqrt(p * (1 - p) / n + z2 / (4 * n * n)) / (1 + z2 / n);
    return (math.max(0, centre - half), math.min(1, centre + half));
  }

  @override
  String toString() {
    final v = value;
    final ci = wilson95;
    if (v == null || ci == null) return '$count/$total (-)';
    String pct(double x) => '${(x * 100).round()}%';
    return '$count/$total (${pct(v)}, 95% CI ${pct(ci.$1)}–${pct(ci.$2)})';
  }
}

/// Cohen's kappa for two raters and two categories (Cohen, 1960), with the
/// large-sample standard error from the same paper,
/// `sqrt(po (1 - po) / (n (1 - pe)^2))`. With few reps the interval is
/// approximate; report it as such.
final class Kappa {
  const Kappa._(this.n, this.observed, this.expected);

  /// From the 2×2 table of label (rows) against app (columns).
  factory Kappa.binary({
    required int bothYes,
    required int labelOnly,
    required int appOnly,
    required int bothNo,
  }) {
    final n = bothYes + labelOnly + appOnly + bothNo;
    if (n == 0) return const Kappa._(0, 0, 0);
    final po = (bothYes + bothNo) / n;
    final labelYes = (bothYes + labelOnly) / n;
    final appYes = (bothYes + appOnly) / n;
    final pe = labelYes * appYes + (1 - labelYes) * (1 - appYes);
    return Kappa._(n, po, pe);
  }

  final int n;

  /// Observed agreement.
  final double observed;

  /// Agreement expected by chance.
  final double expected;

  /// `null` when undefined (no reps, or chance agreement is 1 because both
  /// raters gave the same single category throughout).
  double? get value =>
      n == 0 || expected >= 1 ? null : (observed - expected) / (1 - expected);

  double? get standardError => value == null
      ? null
      : math.sqrt(observed * (1 - observed) / (n * math.pow(1 - expected, 2)));

  (double, double)? get ci95 {
    final k = value, se = standardError;
    if (k == null || se == null) return null;
    return (math.max(-1, k - z95 * se), math.min(1, k + z95 * se));
  }

  @override
  String toString() {
    final k = value, ci = ci95;
    if (k == null || ci == null) return 'undefined (n = $n)';
    String f(double x) => x.toStringAsFixed(2);
    return '${f(k)} (95% CI ${f(ci.$1)} to ${f(ci.$2)}, n = $n)';
  }
}

/// Median of [values]; `null` when empty.
double? median(Iterable<double> values) {
  final s = values.toList()..sort();
  if (s.isEmpty) return null;
  final m = s.length ~/ 2;
  return s.length.isOdd ? s[m] : (s[m - 1] + s[m]) / 2;
}
