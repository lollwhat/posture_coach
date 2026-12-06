import 'dart:convert';
import 'dart:io';

/// The shipped home and catalogue data at the app root (RE-3).
const programmeAssetDir = '../../assets/programme';

String shippedCatalogueSource() =>
    File('$programmeAssetDir/exercise_catalogue.json').readAsStringSync();

/// The shipped catalogue as plain decoded JSON that can be edited freely.
Map<String, Object?> shippedCatalogueJson() =>
    jsonDecode(shippedCatalogueSource()) as Map<String, Object?>;
