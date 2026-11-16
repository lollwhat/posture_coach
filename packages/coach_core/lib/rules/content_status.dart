/// How far a piece of programme or intake content has been reviewed (D5).
enum ContentStatus {
  /// Stand-in content so the engine can be built and tested, including any
  /// figure with no source yet. It must not reach users.
  placeholder,

  /// Drafted from the spec or literature (with the source named), awaiting
  /// physiotherapist review.
  provisional,

  /// Confirmed by physiotherapist review.
  reviewed;

  /// Throws [FormatException] for an unknown name.
  static ContentStatus fromName(String name) =>
      values.asNameMap()[name] ??
      (throw FormatException('Unknown content status "$name"'));
}

/// Identifiers in the intake and programme data: snake_case ASCII.
final idPattern = RegExp(r'^[a-z][a-z0-9_]*$');

/// Throws [FormatException] unless [id] is snake_case.
void checkId(String id, String type) {
  if (!idPattern.hasMatch(id)) {
    throw FormatException('$type: id "$id" must be snake_case');
  }
}
