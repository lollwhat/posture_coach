import 'dart:io' show Platform;

import 'package:device_info_plus/device_info_plus.dart';

/// Hardware model and OS version, for fixture headers.
///
/// Uses the model identifier only (e.g. `iPhone17,4`), never the device's
/// user-chosen name, which often contains the owner's name.
typedef DeviceDescription = ({String device, String os});

Future<DeviceDescription> describeDevice() async {
  final info = DeviceInfoPlugin();
  if (Platform.isIOS) {
    final ios = await info.iosInfo;
    return (
      device: '${ios.utsname.machine} (${ios.modelName})',
      os: '${ios.systemName} ${ios.systemVersion}',
    );
  }
  if (Platform.isAndroid) {
    final android = await info.androidInfo;
    return (
      device: '${android.manufacturer} ${android.model}',
      os: 'Android ${android.version.release}',
    );
  }
  return (device: 'unknown', os: Platform.operatingSystemVersion);
}
