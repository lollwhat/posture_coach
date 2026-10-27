// JSON readers shared by the exercise data parsers. Not exported.

Map<String, Object?> readMap(
  Map<String, Object?> json,
  String key,
  String type,
) => switch (json[key]) {
  final Map<String, Object?> m => m,
  _ => throw FormatException('$type: "$key" must be a map', json),
};

String readString(Map<String, Object?> json, String key, String type) =>
    switch (json[key]) {
      final String v => v,
      _ => throw FormatException('$type: "$key" must be a string', json),
    };

double readDouble(Map<String, Object?> json, String key, String type) =>
    switch (json[key]) {
      final num v => v.toDouble(),
      _ => throw FormatException('$type: "$key" must be a number', json),
    };

double? readOptionalDouble(
  Map<String, Object?> json,
  String key,
  String type,
) => switch (json[key]) {
  null => null,
  final num v => v.toDouble(),
  _ => throw FormatException('$type: "$key" must be a number or null', json),
};

List<Object?> readList(Map<String, Object?> json, String key, String type) =>
    switch (json[key]) {
      final List<Object?> l => l,
      _ => throw FormatException('$type: "$key" must be a list', json),
    };
