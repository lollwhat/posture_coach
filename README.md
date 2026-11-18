# posture_coach

[![CI](https://github.com/lollwhat/posture_coach/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/lollwhat/posture_coach/actions/workflows/ci.yml)

Final Year Project (APU). A Flutter app that coaches corrective exercises for people who already notice a minor postural concern (v1 regions: shoulders/upper back and hips).

Flow: onboarding → intake questionnaire with red-flag routing → rule-based programme with visible reasons → live on-device pose coaching (skeleton overlay, voice cues, reps and holds) → session history stored on the device.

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
