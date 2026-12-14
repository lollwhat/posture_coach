import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Xcode stages only an explicit opt-in and removes stale bank copies',
    () {
      final root = Directory.systemTemp.createTempSync('formly-voice-');
      addTearDown(() => root.deleteSync(recursive: true));
      final source = File('${root.path}/.build/heart/Heart.bank');
      final packaged = File('${root.path}/Runner.app/Heart.bank');
      Directory('${root.path}/ios').createSync();
      packaged.parent.createSync();
      source.parent.createSync(recursive: true);
      source.writeAsStringSync('fixture');

      void build(List<String> flags) {
        final result = Process.runSync(
          '/bin/sh',
          ['ios/scripts/heart_bank.sh'],
          environment: {
            'SRCROOT': '${root.path}/ios',
            'TARGET_BUILD_DIR': root.path,
            'UNLOCALIZED_RESOURCES_FOLDER_PATH': 'Runner.app',
            'DART_DEFINES': flags
                .map((f) => base64Encode(utf8.encode(f)))
                .join(','),
          },
        );
        expect(result.exitCode, 0, reason: result.stderr.toString());
      }

      build(['OTHER=true', 'HEART_VOICE=true']);
      expect(packaged.readAsStringSync(), 'fixture');
      build([]);
      expect(packaged.existsSync(), isFalse);
      build(['HEART_VOICE=false', 'NOT_HEART_VOICE=true']);
      expect(packaged.existsSync(), isFalse);
      for (final conflict in [
        ['HEART_VOICE=true', 'HEART_VOICE=false'],
        ['HEART_VOICE=false', 'HEART_VOICE=true'],
        ['HEART_VOICE=true', 'HEART_VOICE=1'],
      ]) {
        build(conflict);
        expect(packaged.existsSync(), isFalse, reason: conflict.toString());
      }
      expect(source.readAsStringSync(), 'fixture');
      source.deleteSync();
      build(['HEART_VOICE=true']);
      expect(packaged.existsSync(), isFalse);
    },
    skip: Platform.isWindows,
  );
}
