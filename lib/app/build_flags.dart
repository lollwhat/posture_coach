/// Build-time flags, set with `--dart-define`.
library;

/// Enables the testing and evaluation recording mode (D10,
/// `docs/requirements.md` section 8.1):
///
/// ```bash
/// flutter run --profile --dart-define=RECORDING_MODE=true
/// ```
///
/// A compile-time constant, so in a normal build every code path guarded by
/// it is removed by the compiler and recording cannot be reached (NF-4).
const bool kRecordingMode = bool.fromEnvironment('RECORDING_MODE');

/// Enables the O2 timing log (frame rate, camera start and speech delay,
/// NF-1, NF-2): recording builds only, the one build allowed to write
/// files on the device (D10). A compile-time constant, so a normal build
/// has no timing log path at all (NF-4).
const bool kTimingLogEnabled = kRecordingMode;
