import 'package:test/test.dart';

/// Matches a [FormatException] whose message contains [messagePart].
Matcher formatError(String messagePart) => isA<FormatException>().having(
  (e) => e.message,
  'message',
  contains(messagePart),
);
