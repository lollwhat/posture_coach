import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:path_provider/path_provider.dart';

/// Saves landmark fixtures to `Documents/fixtures/` (D11).
///
/// Recording-mode builds expose the Documents folder in the iOS Files app
/// (see `ios/scripts/recording_file_sharing.sh`), so fixtures are copied
/// off the phone by hand. Nothing here touches the network (D10).
class FixtureFileStore {
  Future<Directory> _dir() async {
    final docs = await getApplicationDocumentsDirectory();
    return Directory('${docs.path}/fixtures').create(recursive: true);
  }

  /// Writes [fixture] as `<fileName>.json` and returns the file.
  Future<File> save(PoseFixture fixture, String fileName) async {
    final file = File('${(await _dir()).path}/$fileName.json');
    return file.writeAsString(fixture.encode(), flush: true);
  }

  /// Number of fixtures saved on this device so far.
  Future<int> count() async => (await _dir())
      .listSync()
      .where((e) => e is File && e.path.endsWith('.json'))
      .length;
}
