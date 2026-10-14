# posture_coach

Final Year Project (APU). A Flutter app that coaches corrective exercises for people who already notice a minor postural concern (v1 regions: shoulders/upper back and hips).

Flow: onboarding → intake questionnaire with red-flag routing → rule-based programme with visible reasons → live on-device pose coaching (skeleton overlay, voice cues, reps and holds) → session history stored on the device.

The app does not diagnose or treat any condition. All pose processing happens on the device; camera frames are never stored or sent anywhere.

## Development

```bash
flutter pub get
flutter analyze
flutter test
flutter run    # a physical iPhone is needed for the camera
```

See [CLAUDE.md](CLAUDE.md) for architecture, conventions and project rules.
