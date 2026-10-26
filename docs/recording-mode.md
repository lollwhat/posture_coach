# Recording mode (D10) and landmark fixtures (D11)

Recording mode records raw landmark streams as fixtures for automated tests (`docs/requirements.md` sections 8.1 and 8.2). It exists only in builds made with a flag:

```bash
flutter run --profile --dart-define=RECORDING_MODE=true
```

## How the flag keeps it out of normal builds (NF-4)

- `kRecordingMode` (`lib/app/build_flags.dart`) is a compile-time constant. The only entry point, the "Record fixture" button on the dev home, sits behind it, so a normal build compiles the recording screen out. A widget test checks that a normal build shows no entry.
- The Files-app keys (`UIFileSharingEnabled`, `LSSupportsOpeningDocumentsInPlace`) are added to the built `Info.plist` only when the flag is set, by the Xcode build phase `ios/scripts/recording_file_sharing.sh`. Normal builds do not expose the app's Documents folder.
- No network and no video: only the landmarks that the adapter produces (before smoothing) are written, to `Documents/fixtures/`.

Flutter stores the last `--dart-define`s in `ios/Flutter/Generated.xcconfig`, and Xcode reuses them. After a recording-mode run, make release or demo builds with `flutter build ipa` (no flag), never by archiving straight from Xcode. The build phase prints a warning if a Release build has the flag on.

## Recording

1. Pick a script (`assets/recording_scripts/`). Scripts say what to do (good reps, then reps with a deliberate fault). Fault names are labels of what the person did, not thresholds.
2. Pick the camera, the countdown and the auto-stop length (45 to 120 s, long enough for the whole script), then start the countdown. The phone speaks the countdown, "Go" and "Stop", so the rear camera works without watching the screen.
3. While recording (red banner and border), a helper taps anywhere on the screen once per rep to add a marker. With no helper, leave markers empty: walking to the phone to tap puts unscripted movement into the stream. Choose an auto-stop long enough for every rep in the script (45 s fits 11 reps at about 2 to 3 s each, with stillness at both ends). Stopping early needs a long press on "Hold to stop".
4. Review, set the subject (`developer`, or an anonymous code like `P01`; names are rejected), add notes (light, distance, anything off-script) and save.

## Copying fixtures off the phone

Either use the Files app (On My iPhone → Posture Coach → fixtures) and AirDrop, or copy from a Mac:

```bash
xcrun devicectl device copy from --device <UDID> --domain-type appDataContainer --domain-identifier com.leechenwei.posturecoach --source Documents/fixtures --destination ./fixtures-from-phone
```

Only the developer's own recordings are committed, under `packages/coach_core/test/fixtures/recorded/`. Participant recordings are never committed (8.1). `recorded_fixtures_test.dart` checks every committed fixture loads, is the developer, and is at least 1 s long per scripted rep (the developer's reps take 1 to 2 s).

If a take ends with you walking to the phone, cut that tail before committing. Trim only movement after the script ends, never frames from the middle of a take; the cut is written into the header notes and the remaining frames are unchanged:

```bash
cd packages/coach_core && dart run tool/trim_fixture.dart <in.json> <out.json> <end-ms> "<reason>"
```

Visibility report for fixtures (same levels as the pose spike):

```bash
cd packages/coach_core && dart run tool/fixture_report.dart test/fixtures/recorded/*.json
```
