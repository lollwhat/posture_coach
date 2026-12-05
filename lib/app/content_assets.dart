import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Reads one text asset by its full path.
typedef AssetReader = Future<String> Function(String path);

/// The app's content assets (RE-3). Tests override it to load the project
/// files or altered copies.
final assetReaderProvider = Provider<AssetReader>(
  (ref) => rootBundle.loadString,
);

/// True only in a debug build. Release and profile builds refuse placeholder
/// content (D19).
final allowPlaceholderContentProvider = Provider<bool>((ref) => kDebugMode);
