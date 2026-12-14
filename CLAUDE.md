# CLAUDE.md

Guidance for Claude Code working in this repository. Read this before making changes.

## Project

Start with [release status and device evidence](docs/progress.md#december-release-verification) and the [December PR map](docs/sprint-spec-v0.5.md#december-release-changes). The [release handoff](docs/session-handoff.md) summarises the frozen scope and evaluation limits.

Final Year Project (APU, solo developer: Lee). A Flutter app, Formly (D48), that coaches the form of people who already know which exercises to do, from a physiotherapist, a coach or their own plan (D51). Flow (v0.5, D51, D52, D62): disclaimer with safety advice → a three-card intro, once → tab bar (Home, Exercises, History) → a single exercise, a custom routine or a preset routine, each run as a routine → live on-device pose coaching (skeleton overlay + voice cues, reps, holds) → set summary with adjacent set comparison when applicable → routine summary for routines and presets → History (routine runs and exercise trends). The user picks the exercises and sets the dose; the app never chooses for them (D51, D52). There is no intake questionnaire, generated programme, red-flag routing or age check (D41, D43, D47). The posture check was dropped after its multi-day repeatability run failed (D39) and its code is removed (D43, tag `posture-check-final`); only the head-below-hips rule moves into coaching.

The full requirements spec (IDs like ON-1, FC-3, NF-4) lives in [`docs/requirements.md`](docs/requirements.md). Section 11.1 lists the remaining stages. The developer froze `v1.0.0` on 15 December 2026 (Malaysia time) with app code through #126. Three participants are scheduled for UAT on 16 December, also submission day (D49). Section 0 records the decisions (D1–D62). The final sprint's modules are in [`docs/sprint-spec-v0.5.md`](docs/sprint-spec-v0.5.md). Current status per week and per requirement is in [`docs/progress.md`](docs/progress.md); update it when a PR merges. Read the relevant sections before building a feature. Reference requirement IDs in commits and PRs where relevant.

## Hard rules

- **No diagnosis or treatment claims.** The app never names a cause, condition or cure, and never grades the user's posture or body (no good/bad, no bands). It never outputs "you have X". Flag any copy, feature or code that drifts toward diagnosis.
- **Safety advice is always shown.** There are no red-flag questions (D41, developer's decision, superseding NF-7). The disclaimer must say the app does not diagnose or treat and does not replace a health professional, advise checking with a doctor or physiotherapist before starting any new exercise programme, and advise stopping if an exercise causes pain, dizziness or feels wrong (D43). Every exercise keeps its stop-and-see-a-professional note if it causes pain (D30). Do not remove or weaken that advice.
- **On-device only.** In normal builds, camera frames, landmark streams and microphone audio are never stored or sent anywhere (NF-4). Speech for voice commands is recognised on the device only (D58). No network calls during coaching. The one exception is the testing and evaluation recording mode in `docs/requirements.md` section 8.1 (D10): build-flag only, never reachable in a normal build, and never uploads anything.
- **Rule-based only.** Pose estimation (ML Kit) is the only ML component that looks at the user. The OS's on-device speech recognizer is allowed as an input method only, turning voice commands into words (D58); it never judges form, changes a dose or recommends. Do not propose or add ML recommenders, classifiers or adaptive models.
- **No invented clinical thresholds.** Form-rule thresholds come from the developer's measured baseline, cited literature, or a cited public dataset tuned and held-out tested (D50); no physiotherapist is available (D21). If a threshold is needed and unknown, leave it as a clearly marked placeholder (`// TODO(threshold): source needed`) and say so.

## Architecture

```
packages/coach_core/   # pure Dart: NO Flutter, NO plugin imports
  lib/pose/            # PoseFrame, Landmark, Joint, smoothing
  lib/geometry/        # angles, distances
  lib/coaching/        # rep state machines, form rule evaluation, CoachingSession
  lib/content/         # home catalogue, exercise catalogue and content gate
  lib/history/         # exercise entries and set records
  lib/routines/        # routine model and run rules (D51)
  lib/voice/           # voice command phrase rules (D58)
  lib/rules/           # legacy feel ratings and content status
  lib/demo/, lib/fixtures/, lib/evaluation/, lib/timing/   # demonstration clips, landmark fixtures, evaluation and timing (dev and tests)
lib/                   # Flutter app
  app/                 # router (go_router), theme, shared widgets, root providers
  features/            # onboarding/, home/, exercises/, exercise/, routines/, coaching/, history/, about/, voice/, recording/ (dev only) (UI + Riverpod providers)
  platform/            # camera, ML Kit adapter, TTS, storage implementations
```

- `coach_core` must stay pure Dart so it compiles and tests without a device. If a change needs Flutter or a plugin inside `coach_core`, stop and propose an alternative.
- ML Kit types never cross into `coach_core`. The adapter in `lib/platform/` converts ML Kit poses into `PoseFrame`.
- Storage sits behind repository interfaces (e.g. `ExerciseHistoryRepository`); providers depend on interfaces, never on a concrete database. v1 is local-only; cloud sync is future work.
- Exercises, form rules and cue text are data (versioned JSON assets), not code (RE-3).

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

Diagnosis or root-cause features; camera-based screening as a decision input (FMS or similar); equipment-based exercises, and any exercise that cannot be coached from one camera view (D53); accounts, cloud sync, clinician dashboard; multi-language; wearables; ML-based recommendation.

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
- Exercise scope: decided (D53, amended by D60). v1 ships two exercises, the wall slide and the split squat; the new-exercise modules E1–E4 were cut (D60) and the squat's work is kept at tag `e1-squat-final`, with its evaluation in `docs/evaluation/o3-squat.md`. Any future exercise must be coachable from one camera view at 2–2.5 m with ML Kit landmarks; equipment-based exercises stay out. Each is tuned and held-out tested on the developer's takes and, if the module D6 domain-gap gate passes, on REHAB24-6 (D50, pre-registration in `docs/evaluation/rehab24-6-plan.md`) before it ships. The chin tuck stays dropped (D43(j)). Per-side exercises are coached on both sides, except the split squat's right leg, which stays self-paced and self-reported (D29) until its coachability test passes
- Posture check: dropped (D39) and its code removed (D43), except the head-below-hips rule, which moves into coaching. The multi-day run gave MDC95 6.4°, a fail under the rule fixed before data; results in `docs/spikes/posture-repeatability.md`. Do not bring back posture grading, bands or posture-driven exercise choice
- Product flow: decided (D51, superseding D40 and D43(b)). Everything is a routine; a single exercise is a one-step routine. During a run the user can skip, end early and pause; closing the app ends the run as unfinished. No red flags (D41); no recommendation of what to do (D47; code at tag `programme-engine-final`)
- Dose: decided (D52). The user sets sets, reps or hold, and rest within input limits (sets 1–5, reps 1–30, hold 5–60 s, rest 0–180 s in 15 s steps); defaults come from the catalogue. D30's set offer and the "How did that feel?" question are dropped; the stop note stays. Form cues and camera results never change a dose
- Visual design: decided (D54, amended by D55 and D56), mockups in `docs/design/v0.5-mockups/`
- Voice commands: decided (D58). "I'm ready", "pause" and "add N seconds" during a run, recognised on the device, asked once; the rest between sets runs on the set summary. Skip and end stay buttons
- Standard builds use `flutter_tts`. Voice commands control listening only (D58). The frozen app includes silhouettes, illustrated setup and [opt-in iOS Heart playback and guidance](docs/sprint-spec-v0.5.md#speech-and-guidance). Keep the audio bank and builds containing it private. Standard builds need no recordings.

## Test devices

- Physical iPhone (primary). Android support is required (NF-12); the developer has an Android phone, but Android work is deferred (D36): iOS first, keep shared code free of iOS-only APIs.
