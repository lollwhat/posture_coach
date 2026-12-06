/// How far a piece of content (home catalogue, exercise catalogue, learn
/// note) has been sourced or reviewed (D5, D21).
enum ContentStatus {
  /// Stand-in content so the app can be built and tested. It must not
  /// reach users. Any clinical figure (dosage, form threshold) with no
  /// published source is placeholder.
  placeholder,

  /// Drafted from the spec or literature, with the source named. With no
  /// physiotherapist available (D21), this is the highest status v1 content
  /// reaches; the placeholder guard (D19) lets it through. Labelled,
  /// non-clinical engineering or UX estimates (for example the setup time
  /// per exercise, or the session-time options) count as provisional when
  /// their source note says they are the developer's estimate. Clinical
  /// content still needs a published source to be provisional (D21).
  provisional,

  /// Confirmed by physiotherapist review. Not reachable in v1 (D21); kept
  /// for future work.
  reviewed;

  /// Throws [FormatException] for an unknown name.
  static ContentStatus fromName(String name) =>
      values.asNameMap()[name] ??
      (throw FormatException('Unknown content status "$name"'));
}

/// Identifiers in the home and catalogue data: snake_case ASCII.
final idPattern = RegExp(r'^[a-z][a-z0-9_]*$');

/// Throws [FormatException] unless [id] is snake_case.
void checkId(String id, String type) {
  if (!idPattern.hasMatch(id)) {
    throw FormatException('$type: id "$id" must be snake_case');
  }
}
