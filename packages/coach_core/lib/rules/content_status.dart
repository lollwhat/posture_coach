/// How far a piece of programme or intake content has been sourced or
/// reviewed (D5, D21).
enum ContentStatus {
  /// Stand-in content so the engine can be built and tested, including any
  /// figure with no source yet. It must not reach users.
  placeholder,

  /// Drafted from the spec or literature, with the source named. With no
  /// physiotherapist available (D21), this is the highest status v1 content
  /// reaches; the placeholder guard (D19) lets it through.
  provisional,

  /// Confirmed by physiotherapist review. Not reachable in v1 (D21); kept
  /// for future work.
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
