# CLAUDE.md

Guidance for Claude Code working in this repository. Read this before making changes.

## Project

Final Year Project (APU, solo developer: Lee). A Flutter app that coaches corrective exercises for people who already notice a minor postural concern (v1 regions: shoulders/upper back and hips). Flow (v0.4, D40, D43): disclaimer with safety advice → home page with one card per body part (shoulders and upper back; hips and legs), each expanding to its exercise cards → live on-device pose coaching (skeleton overlay + voice cues, reps, holds) → set summary → history, one entry per exercise. The user picks the exercise; there is no intake questionnaire, generated programme, red-flag routing or age check (D41, D43). The posture check was dropped after its multi-day repeatability run failed (D39) and its code is removed (D43, tag `posture-check-final`); only the head-below-hips rule moves into coaching.

The full requirements spec (IDs like ON-1, FC-3, NF-4) lives in [`docs/requirements.md`](docs/requirements.md). Its section 11.1 is the ordered list of remaining stages, with UAT last and no dated targets (D35; no feature freeze, D25), and section 0 lists the decisions (D1–D46). Current status per week and per requirement is in [`docs/progress.md`](docs/progress.md); update it when a PR merges. Read the relevant sections before building a feature. Reference requirement IDs in commits and PRs where relevant.

## Hard rules

- **No diagnosis or treatment claims.** The app never names a cause, condition or cure, and never grades the user's posture or body (no good/bad, no bands). It never outputs "you have X". Flag any copy, feature or code that drifts toward diagnosis.
- **Safety advice is always shown.** There are no red-flag questions (D41, developer's decision, superseding NF-7). The disclaimer must say the app does not diagnose or treat and does not replace a health professional, advise checking with a doctor or physiotherapist before starting any new exercise programme, and advise stopping if an exercise causes pain, dizziness or feels wrong (D43). Every exercise keeps its stop-and-see-a-professional note if it causes pain (D30). Do not remove or weaken that advice.
- **On-device only.** In normal builds, camera frames and landmark streams are never stored or sent anywhere (NF-4). No network calls during coaching. The one exception is the testing and evaluation recording mode in `docs/requirements.md` section 8.1 (D10): build-flag only, never reachable in a normal build, and never uploads anything.
- **Rule-based only.** Pose estimation (ML Kit) is the only ML component. Do not propose or add ML recommenders, classifiers or adaptive models.
- **No invented clinical thresholds.** Form-rule thresholds come from the developer's measured baseline or cited literature; no physiotherapist is available (D21). If a threshold is needed and unknown, leave it as a clearly marked placeholder (`// TODO(threshold): source needed`) and say so.

## Architecture

```
packages/coach_core/   # pure Dart: NO Flutter, NO plugin imports
  lib/pose/            # PoseFrame, Landmark, Joint, smoothing
  lib/geometry/        # angles, distances
  lib/coaching/        # rep state machines, form rule evaluation, CoachingSession
  lib/content/         # home catalogue and content gate
  lib/history/         # exercise entries and set records
  lib/rules/           # set progression (D30); old programme rule engine, unused by the app, kept until "Not sure where to start?" is decided (D43(c))
  lib/demo/, lib/fixtures/, lib/evaluation/, lib/timing/   # demonstration clips, landmark fixtures, evaluation and timing (dev and tests)
lib/                   # Flutter app
  app/                 # router (go_router), theme, shared widgets, root providers
  features/            # onboarding/, home/, exercise/, coaching/, history/, about/, recording/ (dev only) (UI + Riverpod providers)
  platform/            # camera, ML Kit adapter, TTS, storage implementations
```

- `coach_core` must stay pure Dart so it compiles and tests without a device. If a change needs Flutter or a plugin inside `coach_core`, stop and propose an alternative.
- ML Kit types never cross into `coach_core`. The adapter in `lib/platform/` converts ML Kit poses into `PoseFrame`.
- Storage sits behind repository interfaces (e.g. `SessionRepository`); providers depend on interfaces, never on a concrete database. v1 is local-only; cloud sync is future work.
- Exercises, form rules, red-flag questions and cue text are data (versioned JSON assets), not code (RE-3).

## Pose pipeline conventions

- Process camera frames with a busy flag: **drop** frames while the detector is busy, never queue them.
- Detector: `PoseDetectionMode.stream`, base model unless testing shows otherwise.
- Landmarks stay in **image pixel coordinates** (upright orientation). Never normalise x and y separately before computing angles.
- Angles and distances are **2D** (camera plane). z is used only as a near/far yes-no signal in the side-view plausibility check (D13); never in angles or distances.
- `Joint.leftX` always means the user's **anatomical** left. Handle front-camera mirroring once, in the adapter.
- Smooth landmarks with EMA before computing angles; the smoothing factor depends on elapsed time between frames, not a fixed per-frame value.
- Functions that cannot measure (missing or low-likelihood landmark, zero-length segment) return `null` rather than throwing. Callers treat `null` as "not measurable this frame".

## Code conventions

- Dart null safety throughout; prefer immutable value classes.
- Riverpod for state. Keep business logic out of widgets and providers; it belongs in `coach_core`.
- Every `coach_core` behaviour gets unit tests. Recorded landmark fixtures (JSON lists of `PoseFrame`) are the basis for testing smoothing, rep counting and form rules.
- When changing existing code, show the diff or the changed function, not whole files, unless asked.
- Small, focused commits with clear messages (e.g. `feat(core): add rep state machine for split squat (FC-6)`).

## Verification

- Workflow per change: branch → implement → tests → pre-commit hook → `fyp-reviewer` → commit → PR. Docs-only edits may go straight to `main`.
- Every commit message ends with a `Verified:` line saying how the change was checked, including what was not, e.g. `Verified: dart test, flutter test; device: not run`. Write `Verified: none` rather than leaving it out.
- A guard or test counts only if it can fail: when adding one, show it failing on an injected violation (in a scratch copy, not the real source).
- Device-only behaviour (camera, ML Kit, TTS, frame rate) is not verified by tests; say so and ask the developer to check on the iPhone.

## Commands

```bash
# core logic tests (fast, no device)
cd packages/coach_core && dart test

# app
flutter analyze
flutter test
flutter run            # physical iPhone needed for the camera; simulators have no camera feed

# pre-commit hook (once per clone): runs the CI checks before each commit
git config core.hooksPath .githooks
```

- Architecture guards are tests: `packages/coach_core/test/architecture/` (coach_core stays pure Dart) and `test/architecture/` (NF-4: an exact dependency allow-list, no network or camera-save APIs, the coaching path never reaches concrete storage, recording mode reachable only via dev tools) and `test/architecture/copy_guard_test.dart` (NF-6: no diagnosis, cause or cure wording in content assets or app strings; negated disclaimers and questions are allowed). If a guard fails, fix the code; change a guard only with the developer's agreement.
- Never bypass the hook with `--no-verify`. If it still fails after three fix attempts, stop and hand it to the developer.
- If an app is running under `flutter run`, hot reload via the Dart MCP server after UI-only edits in `lib/features/`. Ask before hot restart; never reload during a live coaching test.

## Out of scope (do not add)

Diagnosis or root-cause features; camera-based screening as a decision input (FMS or similar); equipment-based or heavily occluded floor exercises; accounts, cloud sync, clinician dashboard; multi-language; wearables; ML-based recommendation.

## Working style

- Prioritise risk-first work (pose accuracy, frame pipeline, coachability) over UI polish.
- For anything touching an open decision (below), propose options with trade-offs before building.
- Be direct about problems in the design or code.
- Don't edit the tests to make them pass.

## Open decisions

- Rep state machine and form-rule data format: decided, see `docs/requirements.md` 7.4 (D12)
- Fixture recording format: decided, see `docs/requirements.md` 8.2 (D11)
- Front vs rear camera: decided, front camera only for coaching in v1 (D14)
- Local storage package: decided, SQLite via `sqflite`, settings in `shared_preferences` (D24). The coaching path must reach storage only through a repository interface (the NF-4 guard enforces this)
- Final exercise list: decided, wall slide and split squat only (D26); split squat coaches the left leg, then a self-paced right side the user confirms with Done or Skip, recorded as self-reported (D29). Thresholds come from the developer's baseline and literature; no physiotherapist is available (D21)
- Posture check: dropped (D39) and its code removed (D43), except the head-below-hips rule, which moves into coaching. The multi-day run gave MDC95 6.4°, a fail under the rule fixed before data; results in `docs/spikes/posture-repeatability.md`. Do not bring back posture grading, bands or posture-driven exercise choice
- Product flow and features: decided 3 Dec (D40 flow, D41 no red flags, D42 coaching features). D43 amends all three. D42 items are confirmed with the developer one at a time before building; no chin tuck; the right leg of the split squat is coached only if its coachability test passes; "Not sure where to start?" is on hold, so the rule engine stays for now

## Test devices

- Physical iPhone (primary). Android support is required (NF-12); the developer has an Android phone, but Android work is deferred (D36): iOS first, keep shared code free of iOS-only APIs.
