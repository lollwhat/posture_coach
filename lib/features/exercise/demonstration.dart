import 'package:coach_core/coach_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/content_assets.dart';

/// Where an exercise's demonstration clip is (M5, M12).
String demonstrationPath(String exerciseId) => 'assets/demos/$exerciseId.json';

/// How far the demonstration's frame reaches past the figure on each side,
/// as a share of the figure's longer side. A display choice, not a
/// threshold.
const demonstrationMarginShare = 0.06;

/// The demonstration of [exerciseId], cut down to the figure
/// ([DemonstrationPlayback.croppedToFigure]), or `null` if there is none.
///
/// A demonstration is extra: a missing, unreadable or malformed clip, or
/// one for another exercise, gives `null`, the exercise screen shows no
/// player, and Start still works (M12). Points only, from a bundled asset;
/// nothing is fetched or stored (NF-4).
final demonstrationProvider = FutureProvider.autoDispose
    .family<DemonstrationClip?, String>((ref, exerciseId) async {
      final read = ref.watch(assetReaderProvider);
      try {
        final clip = DemonstrationClip.decode(
          await read(demonstrationPath(exerciseId)),
        );
        if (clip.exercise != exerciseId) {
          debugPrint(
            'Demonstration for $exerciseId names ${clip.exercise}; not shown',
          );
          return null;
        }
        return clip.croppedToFigure(marginShare: demonstrationMarginShare);
      } catch (e) {
        // Everything, not only FormatException: a missing asset throws an
        // Error (FlutterError) from the bundle, and a demonstration must
        // never stop the exercise screen (M12).
        debugPrint('No demonstration for $exerciseId: $e');
        return null;
      }
    });
