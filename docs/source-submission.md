# Formly source submission

Formly **1.0.0+1** was frozen on 15 December 2026 at [`4767851551baff1cf10a67b07147d5dac3818f01`](https://github.com/lollwhat/posture_coach/commit/4767851551baff1cf10a67b07147d5dac3818f01). The `v1.0.0` submission tag includes the submission documentation with the same app code.

## Get the frozen source

Download and extract the [v1.0.0 source ZIP](https://github.com/lollwhat/posture_coach/archive/refs/tags/v1.0.0.zip). Open the extracted folder containing `pubspec.yaml`.

Alternatively, clone the tag with Git. The last command should print `v1.0.0`.

```sh
git clone --branch v1.0.0 --single-branch https://github.com/lollwhat/posture_coach.git
cd posture_coach
git describe --tags --exact-match HEAD
```

## Prepare and test

Use Flutter **3.44.3** with Dart **3.12.2** to match [CI](../.github/workflows/ci.yml). The automated checks run without a phone. From the repository root, fetch dependencies for both the app and its local Dart package before analysis.

```sh
flutter doctor -v
flutter pub get
(cd packages/coach_core && dart pub get)
flutter analyze
flutter test
(cd packages/coach_core && dart analyze && dart test)
```

## Run on a phone

Use a physical device for live camera coaching. Set up the toolchain for your target and resolve any related issues reported by `flutter doctor`.

- **iOS 15.5 or later** — Use macOS with Xcode and CocoaPods. Open `ios/Runner.xcworkspace` in Xcode. Under **Runner → Signing & Capabilities**, select your own development team, enable automatic signing and choose a unique bundle identifier if required. For a compile check without installation or signing, run `flutter build ios --release --no-codesign`.
- **Android** — Install the Android SDK and JDK 17. Enable USB debugging and authorize the computer on the phone. The project uses debug signing for local release builds. Android hardware verification remains unconfirmed.

Connect the phone, run `flutter devices`, then replace `DEVICE_ID` with the listed identifier.

```sh
flutter run --release -d DEVICE_ID
```

## Quick smoke test

1. Complete the first-use screens if shown. Open **Exercises → Wall slide** and choose one short set.
2. Allow camera access, face the phone and follow the framing illustration. Start the set and follow the demonstration.
3. Check that the counter advances on a recognized rep and listen for spoken counts. Finish the set and check the rep total on the summary. Look for the saved exercise in **History → Exercises**.

## Voice in the demonstration

The standard build uses platform text-to-speech and needs no private files. Turning off voice commands stops listening while spoken coaching continues.

The private iOS demo uses prerecorded Heart clips and extra guidance. The source excludes `Heart.bank` pending rights review. Keep the bank and builds containing it private. Evaluators with authorized access can follow the [local iOS opt-in instructions](../tool/heart/README.md). Android always uses platform speech.
