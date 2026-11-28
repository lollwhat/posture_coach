import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../platform/device/device_description.dart';
import '../../platform/storage/fixture_file_store.dart';
import '../coaching/coaching_providers.dart';

/// Saves O2 timing logs next to the recorded fixtures, in the Documents
/// folder recording builds share with the Files app (D10). Adds the device
/// model and OS to the log. Nothing is sent anywhere; files are copied off
/// the phone by hand.
///
/// Created only through `devTimingLogSink` in `lib/app/dev_tools.dart`,
/// which returns `null` in a normal build.
class TimingLogFile implements TimingLogSink {
  final _store = FixtureFileStore();

  @override
  Future<void> save(String fileName, String json) async {
    final log = jsonDecode(json) as Map<String, Object?>;
    final device = await describeDevice();
    log
      ..['device'] = device.device
      ..['os'] = device.os;
    final file = await _store.saveTimingLog(fileName, jsonEncode(log));
    // A path on the device only (NF-4).
    debugPrint('Timing log saved: ${file.path}');
  }
}
