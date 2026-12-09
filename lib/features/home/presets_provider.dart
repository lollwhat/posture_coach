import 'package:coach_core/coach_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/content_assets.dart';
import 'home_content.dart';

const presetsPath = 'assets/routines/presets.json';

/// The preset file (RO-3), parsed. Fails if it is missing or malformed;
/// the shipped file is checked by a test against the real asset.
final presetCatalogueProvider = FutureProvider<PresetCatalogue>(
  (ref) async =>
      PresetCatalogue.parse(await ref.watch(assetReaderProvider)(presetsPath)),
);

/// The presets Home and the builder offer, in order
/// ([PresetCatalogue.available]): none until the content gate lets the app
/// run and the file is read, and none if it cannot be read. A placeholder
/// preset file is offered only where placeholder content is (D19).
final availablePresetsProvider = Provider<List<Preset>>((ref) {
  final gate = ref.watch(homeContentGateProvider).value;
  if (gate is! HomeContentReady) return const [];
  final catalogue = ref.watch(presetCatalogueProvider).value;
  if (catalogue == null) return const [];
  if (catalogue.isPlaceholder && !ref.watch(allowPlaceholderContentProvider)) {
    return const [];
  }
  return catalogue.available(gate.content);
});
