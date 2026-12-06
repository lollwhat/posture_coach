# Formly

The repository, Dart package and database file keep the working name `posture_coach` (D48).

[![CI](https://github.com/lollwhat/posture_coach/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/lollwhat/posture_coach/actions/workflows/ci.yml)

Final Year Project (APU). A Flutter app that coaches corrective exercises for people who already notice a minor postural concern (v1 regions: shoulders/upper back and hips).

Flow: disclaimer with safety advice → home page with one card per body part, each expanding to its exercises → live on-device pose coaching (skeleton overlay, voice cues, reps and holds) → set summary → history stored on the device, one entry per exercise. The user picks the exercise; there is no questionnaire or generated programme.

The app does not diagnose or treat any condition. All pose processing happens on the device; camera frames are never stored or sent anywhere.

## Development

```bash
flutter pub get
git config core.hooksPath .githooks   # once: run the CI checks before each commit
flutter analyze
flutter test
flutter run    # a physical iPhone is needed for the camera
```

See [CLAUDE.md](CLAUDE.md) for architecture, conventions and project rules.
