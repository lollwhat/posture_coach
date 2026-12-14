# Formly

The repository, Dart package and database file keep the working name `posture_coach` (D48).

[![CI](https://github.com/lollwhat/posture_coach/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/lollwhat/posture_coach/actions/workflows/ci.yml)

Formly is a Flutter exercise coach built as an APU Final Year Project. Users pick a wall slide or split squat and set their own dose. They can do one exercise, build a routine or start a preset.

After the first-use disclaimer and intro, Home shows routines and weekly activity. Exercises opens the library. Live coaching uses the phone camera to count tracked reps and give spoken feedback. Set summaries compare consecutive sets. History shows saved routines, exercise trends and recurring cues.

Formly does not diagnose or treat conditions. In normal use, pose processing and voice commands stay on the device. The app saves exercise results locally and discards camera frames.

Voice commands control listening only. Spoken coaching continues when they are off. Standard builds use system speech. [Offline Heart playback and additional guidance](docs/sprint-spec-v0.5.md#speech-and-guidance) are opt-in on iOS. The recordings stay private. All builds use silhouette demonstrations and illustrated camera setup.

## Source release

The developer froze Formly on 15 December 2026 (Malaysia time). The `v1.0.0` source tag includes documentation updates after app commit [`4767851`](https://github.com/lollwhat/posture_coach/commit/4767851551baff1cf10a67b07147d5dac3818f01) (#126). See the [source submission guide](docs/source-submission.md) for build instructions and the [verification record](docs/progress.md#december-release-verification) for test coverage.

The iPhone preview used private Heart audio. The public source builds with system speech. The [evaluation](docs/progress.md#objectives-section-10) covers a research prototype. The developer labelled their own exercise recordings, and external dataset movements differ from the exercises in the app.

## Development

```bash
flutter pub get
(cd packages/coach_core && dart pub get)
git config core.hooksPath .githooks   # once: run the CI checks before each commit
flutter analyze
flutter test
(cd packages/coach_core && dart analyze && dart test)
flutter run    # use a physical phone for live camera coaching
```

See [CLAUDE.md](CLAUDE.md) for architecture, conventions and project rules.
