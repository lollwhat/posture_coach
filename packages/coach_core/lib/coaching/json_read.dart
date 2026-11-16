// JSON readers shared by the data parsers. Not exported.

import 'dart:convert';

/// Decodes [source], which must hold a JSON map. [what] names it in errors.
Map<String, Object?> decodeJsonMap(String source, String what) {
  final Object? json;
  try {
    json = jsonDecode(source);
  } on FormatException catch (e) {
    throw FormatException('$what: not valid JSON: ${e.message}');
  }
  return switch (json) {
    final Map<String, Object?> m => m,
    _ => throw FormatException('$what: top level must be a map'),
  };
}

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

int readInt(Map<String, Object?> json, String key, String type) =>
    switch (json[key]) {
      final int v => v,
      _ => throw FormatException('$type: "$key" must be a whole number', json),
    };

int? readOptionalInt(Map<String, Object?> json, String key, String type) =>
    switch (json[key]) {
      null => null,
      final int v => v,
      _ => throw FormatException(
        '$type: "$key" must be a whole number or null',
        json,
      ),
    };

/// The maps in the list at [key].
List<Map<String, Object?>> readMaps(
  Map<String, Object?> json,
  String key,
  String type,
) => [
  for (final item in readList(json, key, type))
    switch (item) {
      final Map<String, Object?> m => m,
      _ => throw FormatException('$type: "$key" must hold maps', json),
    },
];

/// The strings in the list at [key].
List<String> readStrings(Map<String, Object?> json, String key, String type) =>
    [
      for (final item in readList(json, key, type))
        switch (item) {
          final String s => s,
          _ => throw FormatException('$type: "$key" must hold strings', json),
        },
    ];

/// A string at [key] that is not blank.
String readText(Map<String, Object?> json, String key, String type) {
  final text = readString(json, key, type);
  if (text.trim().isEmpty) {
    throw FormatException('$type: "$key" must not be empty', json);
  }
  return text;
}
