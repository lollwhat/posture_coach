/// The user's answer to "How did that feel?" after an exercise (D30). The
/// question is gone (D52); entries stored before then keep their answer,
/// and History still shows it. The user's own rating, never a measurement.
enum FeelRating {
  tooEasy,
  aboutRight,
  tooHard;

  /// The rating stored as [name]. Throws [FormatException] for any other
  /// text.
  static FeelRating fromName(String name) => values.firstWhere(
    (r) => r.name == name,
    orElse: () => throw FormatException('Unknown feel rating "$name"'),
  );
}
