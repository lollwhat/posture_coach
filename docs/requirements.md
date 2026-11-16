# Requirements Specification — Posture Exercise Coaching App

Oct 6, 2026 · @Lee · updated Oct 23, 2026

## 0. Status and pending decisions

Draft v0.2. This spec reflects the pivot agreed on 6 Oct 2026: the app coaches corrective exercises for concerns the user already notices; it no longer screens or diagnoses. Items marked **Proposed** need confirmation before they are built on.

v0.2 (23 Oct 2026): increments reordered so the pose pipeline comes first (D8), and the plan compressed to the 8 weeks remaining (D9). Increment numbers throughout this document follow the new order.

| # | Decision | Status | Note |
| --- | --- | --- | --- |
| D1 | Pivot from FMS screening and root-cause diagnosis to exercise coaching | Agreed with Lee; supervisor sign-off needed | IR problem statement 1, section 2.2.7 and the IR's Increment 3 (old numbering) need updating |
| D2 | Two concern regions in v1: shoulders (upper back) and hips | Proposed | Matches the developer's own concerns; each region adds form-rule work per exercise; v1 targets 2 exercises per region (D9) |
| D3 | Offline-first local storage, no account, no cloud sync in v1 | Agreed | Resolves the IR's Supabase vs on-device inconsistency; Supabase sync moves to future work |
| D4 | Questions tune programme emphasis; they never name a cause | Agreed | Avoids diagnostic claims |
| D5 | Exercise list and form thresholds are provisional until physiotherapist review | Agreed | Literature gives exercise choice, not thresholds |
| D6 | Exportable session report ("take it to your physio") | Proposed, Could-have | Cheap bridge to professional care |
| D7 | Progress tracking snapshot (posture or reach angles) | Proposed, Could-have | First feature cut if time runs short |
| D8 | Build the pose pipeline first (was Increment 2), then intake and rule engine | Agreed 23 Oct | Pose accuracy and frame rate are the risks that can change the exercise list; intake and rule engine are pure Dart and low risk |
| D9 | Compress to 8 remaining weeks: about 4 exercises (2 per region) in v1; HE-4 and HE-5 deferred unless time allows; evaluation is never cut | Agreed 23 Oct | ~2.5 weeks of the original 10–11 went to the pivot and setup. Exercises that fail coachability testing are dropped first; push-up plus and W-pull are the likeliest (see 7.1 known risks) |
| D10 | Normal app builds never store camera frames or landmark streams; a separate recording mode, used only for testing and evaluation, may record landmarks and video with consent (section 8.1) | Agreed 26 Oct | Fixtures (PP-3, FC-2, FC-3, FC-6) need recorded landmarks, and O3 needs video so the physiotherapist can rate reps |
| D11 | Landmark fixture format: one JSON file per recording with a header, raw frames and script-based labels (section 8.2) | Agreed 26 Oct | Tests need to know what a recording contains and the expected answers; raw frames keep real timing so smoothing can be tested |
| D12 | Rep detection and form rules: a generic data-driven engine; reps follow one driver measurement through phases with hysteresis; side views use a fixed near side plus a plausibility check (section 7.4) | Agreed 27 Oct | Real-time, deterministic and explainable; RE-3 (new exercise = new data file). Fixtures showed likelihood stays high on left/right swaps and pixel distances depend on camera distance |
| D13 | Amendments to D12: (a) `repMinimum`/`repMaximum` rules, checked once per completed rep, for depth and range; (b) the side-view plausibility check uses ML Kit z as a near/far yes-no signal only; angles and distances stay 2D | Agreed 27 Oct | Depth and range are facts about the whole rep; a left/right swap renames landmarks without moving them, so x/y alone cannot detect it. z ordering is unverified on Android (NF-12) |
| D14 | Front camera only for coaching in v1 | Agreed 27 Oct | Spike and fixtures: front camera kept the pose in every frame; rear camera lost it and swapped sides, and its split squat take counted 8 of 11 reps. Rear camera is future work |
| D15 | Split squat setup: the leading (front) leg is the side nearest the camera; PP-1 guidance states both the near side and the leading foot. Re-record split squat this way and re-derive its rep levels | Agreed 27 Oct | Depth is judged at the front knee, and the near side is the reliably visible one. The first takes had the back leg nearest the camera |
| D16 | A programme only offers exercises that have coaching data (rep definition and form rules); the final v1 exercise list is set in the re-plan | Agreed 16 Nov | The programme catalogue has 7 entries but only wall slide and split squat can be coached so far; the app must not prescribe what it cannot coach |
| D17 | Session-time trimming order (RE-4): rule-added sets first, then mobility and stretching exercises, then sets down to each exercise's minimum, then strengthening exercises; the first base exercise per region always stays | Agreed 16 Nov, provisional | Follows "strengthening is core" (section 7); to be confirmed by the physiotherapist |
| D18 | Two content versions: the form-rule table version (`assets/exercises/`) and the programme rule-table version (`assets/programme/`); a programme records the latter (RE-5) | Agreed 16 Nov | They change for different reasons |
| D19 | Placeholder guard: release builds refuse to run intake on content marked `placeholder`, and a content load failure stops the flow; there is never a default programme | Agreed 16 Nov | Placeholder red-flag and rule content must never reach a user (NF-6, NF-7); built with the intake screens |

## 1. Introduction

The app helps sedentary people who already notice a postural concern do the right corrective exercises, correctly, at home. It asks a few questions, builds a short programme from a rule table to be reviewed by a physiotherapist, and coaches each exercise live with a skeleton overlay and voice cues.

**Positioning.** The app is a preventative self-management tool. It does not diagnose, treat, or replace a physiotherapist. Anyone reporting pain red flags is advised to see a professional and is not given a programme.

**Core contribution.** Transparent, rule-based, on-device form coaching on a standard smartphone, evaluated against a physiotherapist's judgement. Research question: *can single-camera, rule-based pose estimation judge corrective exercise form as reliably as a physiotherapist?*

### Definitions

| Term | Meaning |
| --- | --- |
| Concern region | A body area the user selects, e.g. shoulders or hips |
| Building block | A category of exercise within a region: mobility, strengthening, or stretching |
| Programme | The ordered list of exercises, sets, reps and holds generated for a user |
| Form rule | A deterministic condition on joint angles or landmark positions that flags a form error |
| Cue | The visual highlight and spoken message triggered by a form rule |
| Red flag | An intake answer that stops programme generation and advises professional help |
| Landmark | One of the 33 body points returned by the pose model |
| Rep | One completed movement cycle, detected from angle thresholds |

## 2. Scope

Version 1 covers two concern regions, intake with red-flag routing, a rule-based programme, and live coaching for a small exercise set.

**In scope**

- Onboarding with disclaimer, consent and camera-privacy explanation
- Intake questionnaire: concern selection, context, emphasis questions, red-flag questions
- Deterministic rule engine that builds a programme and explains each choice
- Live pose-based form coaching: skeleton overlay, joint highlight, text-to-speech cues, rep counting, hold timers
- Camera setup guidance and framing checks before each exercise
- Session history stored on the device
- Exercise instructions and a short "why this exercise" note
- Could-have: exportable session report; periodic tracking snapshot

**Out of scope**

- Diagnosis, root-cause identification, or claims of treating pain
- Camera-based screening (FMS or similar) as a decision input
- Users reporting red flags, acute injury, or post-surgical rehabilitation
- Exercises needing equipment (bands, weights, benches); floor exercises with heavy self-occlusion
- Machine-learning recommendation or adaptation
- Accounts, cloud sync, clinician dashboard, multi-language, wearables

**Future work**

- Physiotherapist dashboard that assigns programmes and reviews sessions
- Optional cloud sync (Supabase)
- More regions and exercises; two-way voice interaction
- Adaptive progression from session history

## 3. Users and operating environment

The primary user is a sedentary adult with a minor, self-noticed postural concern and no current pain red flags.

| User | Description | Served in v1? |
| --- | --- | --- |
| Desk-bound adult | 18+, sits for long periods, notices rounded shoulders or stiff hips; can do basic bodyweight movements | Yes, primary |
| Self-trained gym-goer | Trains without a coach, wants correct form on corrective work | Yes, secondary |
| Person with pain red flags, acute injury or post-surgery | Needs professional assessment | No: routed to a professional |
| Under 18 | Outside the ethics-approved population | No: blocked at onboarding |

**Operating environment**

- Android and iOS phones; reference floor of a 720p, 30 fps camera and about 4 GB RAM
- Indoors, phone propped at a stable height, user in frame from head to feet; exact distance and height set during Increment 1 testing
- Camera view (side or front) chosen per exercise and shown to the user before starting
- Works fully offline after installation

## 4. User flow

```mermaid
flowchart TD
    A[Onboarding: disclaimer, age, camera privacy] --> B[Intake: concern regions, context, emphasis]
    B --> C{Any red-flag answer?}
    C -- Yes --> X[See a professional: no programme]
    C -- No --> D[Programme with reasons]
    D --> E[Next exercise: camera view and placement guidance]
    E --> F{Required landmarks in frame?}
    F -- No --> E
    F -- Yes --> G[Live coaching: overlay, cues, reps or hold]
    G --> H{More exercises?}
    H -- Yes --> E
    H -- No --> I[Session saved to history]
```

A red-flag answer exits to professional advice with no programme; otherwise each exercise loops on camera setup until the body is fully in frame.

## 5. Functional requirements

Priorities use MoSCoW: M = Must, S = Should, C = Could. Every Must has a testable acceptance criterion.

### 5.1 Onboarding and safety (ON)

| ID | Requirement | Pri | Acceptance criterion |
| --- | --- | --- | --- |
| ON-1 | Show a disclaimer that the app is not diagnosis or treatment; user must accept before continuing | M | No screen past onboarding is reachable without acceptance |
| ON-2 | Confirm the user is 18 or older | M | Selecting under 18 ends onboarding with an explanation |
| ON-3 | Explain that camera frames are processed on the device and never stored or sent (true for every normal build; evaluation participants get a separate consent form, see 8.1) | M | Explanation shown before the camera permission request |
| ON-4 | Request camera permission only when first needed; handle denial gracefully | M | Denial shows how to enable it; app does not crash |

### 5.2 Intake questionnaire (IQ)

| ID | Requirement | Pri | Acceptance criterion |
| --- | --- | --- | --- |
| IQ-1 | User selects one or two concern regions (shoulders, hips) | M | Selection of 0 or 3+ regions is prevented |
| IQ-2 | Ask red-flag questions before any programme is shown | M | Any red-flag answer routes to the professional-help screen and generates no programme |
| IQ-3 | Ask context questions: daily sitting time, time available per session | M | Answers stored and used by the rule engine |
| IQ-4 | Ask per-region emphasis questions (e.g. overhead reach feels stiff; upper back tires by day's end) | M | Each answer maps to at least one rule in the rule table |
| IQ-5 | Allow the user to retake intake | S | Retaking replaces the active programme; history is kept |

Red-flag questions and their wording are drafted by the developer and confirmed by a physiotherapist (D5).

### 5.3 Rule engine and programme (RE)

| ID | Requirement | Pri | Acceptance criterion |
| --- | --- | --- | --- |
| RE-1 | Generate a programme deterministically from intake answers and the rule table | M | Identical answers always yield an identical programme (unit tested) |
| RE-2 | Show the reason for each exercise in plain words ("because you said…") | M | Every exercise in a generated programme has a non-empty reason |
| RE-3 | Store rules and exercise content as data, separate from code | M | Adding an exercise needs no change to engine code |
| RE-4 | Respect session time available | S | Programme duration does not exceed the user's stated time |
| RE-5 | Version the rule table and record the version used for each programme | S | Programme record holds a rule-table version |

### 5.4 Camera setup and pose pipeline (PP)

| ID | Requirement | Pri | Acceptance criterion |
| --- | --- | --- | --- |
| PP-1 | Before each exercise, show the required camera view (side or front) and placement guidance | M | Guidance screen appears for every exercise |
| PP-2 | Start coaching only when all landmarks the exercise needs are visible with sufficient confidence | M | Coaching does not start while a required landmark is below the confidence threshold |
| PP-3 | Smooth landmarks over time (EMA) before computing angles | M | Unit tests show reduced frame-to-frame angle variance on recorded fixtures |
| PP-4 | Compute joint angles from landmark triples | M | Angle function matches hand-calculated values on test vectors |
| PP-5 | Pause coaching and prompt the user when they leave the frame | M | Leaving the frame for longer than a set time pauses rep counting and cues |
| PP-6 | Warn when conditions are poor (low light, low average confidence) | S | Warning shown when average confidence stays low for a set period |

### 5.5 Live form coaching (FC)

| ID | Requirement | Pri | Acceptance criterion |
| --- | --- | --- | --- |
| FC-1 | Draw a skeleton overlay on the live camera view | M | Overlay aligned with the body in both orientations |
| FC-2 | Evaluate each exercise's form rules every frame | M | Rules fire on recorded fixtures that contain the target error |
| FC-3 | Require a rule to hold for a minimum duration before cueing, to avoid flicker | M | No cue fires from a single-frame spike in fixtures |
| FC-4 | On a form error, highlight the offending joint and speak a short corrective cue | M | Visual and audio cue both triggered for each fired rule |
| FC-5 | Limit cue repetition (cool-down per rule) and speak only the highest-priority cue at a time | M | No more than one cue spoken at once; same cue not repeated within its cool-down |
| FC-6 | Count reps for dynamic exercises and time holds for static ones | M | Rep count matches manual count on fixtures |
| FC-7 | Record per-rep whether any form rule fired | M | Session record holds rep-level correctness |
| FC-8 | Allow audio cues to be muted | S | Toggle persists across sessions |

### 5.6 History, education and extras (HE)

| ID | Requirement | Pri | Acceptance criterion |
| --- | --- | --- | --- |
| HE-1 | Save each session: date, exercises, sets, reps, holds, form errors | M | Completed session appears in history after app restart |
| HE-2 | Show instructions and a "why this exercise" note for every exercise | M | Each exercise in content has both fields filled |
| HE-3 | Let the user delete all their data | M | After deletion, history and intake are empty |
| HE-4 | Export a session or weekly summary as a shareable file | C | File opens on another device and lists sessions and flagged errors |
| HE-5 | Periodic tracking snapshot (e.g. overhead reach angle) with a trend view | C | Two snapshots show a trend line; wording makes no diagnostic claim |

## 6. Non-functional requirements

Numeric targets marked *provisional* are engineering targets, set before measurement; they are revised after the Increment 1 baseline, not treated as clinical thresholds.

| ID | Category | Requirement | Target / check |
| --- | --- | --- | --- |
| NF-1 | Performance | Pose processing rate on the reference device during coaching | ≥ 20 fps sustained (*provisional*) |
| NF-2 | Performance | Delay from a form error held for its minimum duration to the cue starting | ≤ 500 ms (*provisional*) |
| NF-3 | Accuracy | In-plane joint angle error against a reference (goniometer or annotated video) | Mean absolute error reported per joint; ≤ 10° (*provisional*) |
| NF-4 | Privacy | No camera frames stored or transmitted; all pose processing on device. Only the recording mode in 8.1 may store data, and it is absent from normal builds | Verified by code review, no network permission use during coaching, and a check that a normal build contains no recording code path |
| NF-5 | Privacy | All user data stored locally and deletable by the user | HE-3 passes |
| NF-6 | Safety | No screen, cue or report claims a diagnosis, cause or cure | Copy review checklist before each release |
| NF-7 | Safety | Red-flag routing cannot be bypassed | No path from a red-flag answer to a programme (test) |
| NF-8 | Usability | Usable by a first-time user without help | System Usability Scale mean ≥ 68 in evaluation |
| NF-9 | Usability | Coaching usable without looking at the screen | Every cue has an audio form |
| NF-10 | Maintainability | Pure Dart logic (angles, smoothing, rules, rep detection) is unit tested | Tests run in CI on every push |
| NF-11 | Maintainability | Rules and content editable without code changes | RE-3 passes |
| NF-12 | Portability | Runs on Android and iOS from one Flutter codebase | Smoke test on one device per platform |
| NF-13 | Reliability | App recovers from camera interruption (call, backgrounding) without losing the session in progress | Manual test |

## 7. Rule and content model

Each region has a base programme built from building blocks; intake answers shift the emphasis between blocks and pick exercises within them. Strengthening is the core block and mobility or stretching supplements it, following the literature review.

### 7.1 Provisional exercise list (pending physiotherapist review)

Chosen for evidence and for camera coachability: standing or side-on, bodyweight, with visible joint angles.

| Exercise | Region | Block | Camera view | Main things tracked | Known risk |
| --- | --- | --- | --- | --- | --- |
| Incline or wall push-up plus | Shoulders | Strengthening | Side | Elbow angle, shoulder–hip–ankle line, extra protraction at top | Protraction is subtle from landmarks |
| Wall slide | Shoulders | Strengthening / mobility | Front or side (TBD) | Arm elevation angle, elbow height symmetry | Wall contact not visible |
| Standing scapular retraction (W-pull) | Shoulders | Strengthening | Front | Elbow height and symmetry, shoulder shrug (ear–shoulder distance) | Retraction itself not directly visible |
| Half-kneeling hip flexor stretch with pelvic tuck | Hips | Stretching | Side | Knee angles, trunk upright, hip extension | Pelvic tilt not measurable from landmarks |
| Glute bridge, progressing to single-leg | Hips | Strengthening | Side | Hip extension at top, knee angle, pelvis level (single-leg) | Floor position; check occlusion |
| Split squat | Hips | Strengthening | Side | Front knee angle, trunk lean, depth | Low |

### 7.2 Example emphasis rules (illustrative only)

| If the user says… | Then |
| --- | --- |
| Reaching overhead feels stiff | Add a mobility exercise for the shoulders |
| Upper back tires by the end of the day | Increase strengthening volume for the shoulders |
| Sits 6+ hours a day | Add a short desk-break routine |
| Has 10 minutes or less | Use the shortest programme variant |

### 7.3 Form rule schema

Each form rule is one data record: exercise id, movement phase, measurement (angle or landmark relation), comparator, threshold, minimum duration, cue text, priority, and source (literature reference or physiotherapist review). Thresholds stay empty until set from the Increment 1 baseline and physiotherapist input; none are invented in this spec.

### 7.4 Rep detection and rule engine (D12)

- **Driver measurement and phases.** Each exercise names one driver measurement (e.g. the near-side knee angle for split squat). A rep is one pass through the phases top → descending → bottom → ascending → top. Hold exercises instead run a timer while an "in position" condition holds.
- **Hysteresis.** Separate top and bottom levels with a gap, applied to EMA-smoothed values, so jitter cannot double-count a rep.
- **Rep thresholds** only decide when a rep happened, not whether it was correct. They are engineering settings taken from the Increment 1 baseline fixtures, marked provisional, with a source field.
- **Measurement types in code, combinations in data.** Code provides a fixed set: joint angle, segment tilt from vertical, vertical offset between two joints, and left–right difference. Exercise files combine them; only a new kind of measurement needs code.
- **Scale-free distances.** Distances are divided by a body-size reference (shoulder width in front view, torso length in side view), never used as raw pixels.
- **Side views.** The near side is fixed at setup (PP-1 tells the user which side faces the camera, and for split stances which foot leads), and rules refer to the near side. A plausibility check marks implausible frames as not measurable, because likelihood does not catch left/right swaps. A swap only renames landmarks, so the check uses ML Kit's relative depth: the near shoulder and hip must be closer than the far ones. z is used only for this check; angles and distances stay 2D. (A facing-direction check was tried first; it cannot see swaps and rejected many good frames.)
- **Form rule record** (extends 7.3): id, exercise, evaluation, active phases, measurement, comparator, threshold, minimum duration (FC-3), cool-down (FC-5), priority, cue id, joints to highlight (FC-4), status (`provisional`, `reviewed` or `not_measurable_in_view`) and source. A rule with no threshold is disabled; it is never given a guessed value.
- **Evaluation.** `frame` rules are checked every frame in their active phases and fire after the minimum duration. `repMinimum` and `repMaximum` rules check the lowest or highest value over a rep's active frames once, when the rep completes; this is for depth and range, which are facts about the whole rep.
- **Per-rep correctness (FC-7).** A rep is flagged if any rule fired during it, recording which rules.
- **Files.** One JSON file per exercise (rep definition and rules), all under one form-rule table version. Programme rules have their own version, which is the one a programme records (RE-5, D18).

## 8. Data requirements and storage

All data lives on the device (D3, agreed). In normal builds no camera frames or landmark streams are persisted; only session summaries are kept (recording for testing and evaluation: 8.1).

| Entity | Key fields | Notes |
| --- | --- | --- |
| IntakeResponse | date, selected regions, answers, red-flag result | Latest one drives the active programme |
| Programme | id, created date, rule-table version, ordered exercises with sets/reps/holds and reasons | Regenerated on retake |
| Session | id, date, programme id, duration, completed flag | One per workout |
| ExerciseResult | session id, exercise id, reps or hold time, reps flagged | Per exercise in a session |
| FormEvent | exercise result id, rep number, rule id, timestamp | Supports rep-level correctness and the report |
| Snapshot (Could) | date, measurement name, value | For HE-5 tracking |
| Settings | audio on/off, speech rate, disclaimer accepted | Single record |

### 8.1 Recording for testing and evaluation (D10)

The rules above apply to every normal build. A separate recording mode exists only for development and evaluation:

- **Off in normal builds.** Enabled only by a build-time flag; a normal build has no way to turn it on. A visible indicator shows whenever recording is active.
- **Landmark fixtures.** Landmark streams (no images) recorded from the developer, or from consenting participants, as JSON lists of `PoseFrame` for automated tests.
- **Evaluation video (O3).** Video of evaluation participants doing the exercises, recorded only with written informed consent under the ethics approval, so the physiotherapist can rate each rep. Whether the app records the video itself or a second camera films alongside it is decided in Increment 4.
- **No network.** The app never uploads recordings. Files are moved off the device manually and stored, shared (with the physiotherapist rater only) and deleted as the ethics approval specifies.
- **Separate from user data.** Recordings are not session history, and HE-3 (delete all data) and the normal privacy statement (ON-3) do not describe them; the participant consent form does.

### 8.2 Landmark fixture format (D11)

- **One JSON file per recording**: a header, the frames, and labels.
- **Header**: format version, exercise, camera view, front or rear camera, device and OS, recording date, subject (`developer` or an anonymous participant code), image size, notes.
- **Frames**: raw landmarks before smoothing, in the existing `PoseFrame` JSON form, with real capture timestamps.
- **Labels**: the script followed while recording (e.g. 5 good reps, then 3 with trunk lean), giving the expected rep count and which reps contain which error, plus marker timestamps the recorder tapped at each rep.
- **Encoding**: readable JSON; compress only if files become large.
- **Location**: the developer's own recordings are committed under `packages/coach_core/test/fixtures/` for tests and CI. Participant recordings are never committed to the repository (8.1).
- **Transfer**: saved to the app's folder in the Files app and copied off manually; the app never sends them.

**Static content** (exercises, rules, red-flag questions, cue text) ships as versioned JSON assets.

**Storage option to confirm.** SQLite via a Dart wrapper suits the relational history queries; Hive is simpler for key–value settings. A reasonable split is SQLite for sessions and Hive or shared preferences for settings.

**Designed for later sync.** All storage sits behind repository interfaces (e.g. `SessionRepository`, `ProgrammeRepository`) with local implementations. Riverpod providers depend on the interfaces only, so optional Supabase sync can be added later as a new implementation without changing app logic. If the evaluation needs participants' session data, it is collected through a minimal export (the evaluation-only part of HE-4, built in Increment 4 even if the rest of HE-4 is deferred), not cloud sync.

## 9. Constraints, assumptions and dependencies

**Constraints**

- Solo developer, no funding; as of 23 Oct 2026, about 8 weeks remain for development and report writing combined (deadline around 18 Dec 2026)
- Single monocular phone camera; depth is estimated, so out-of-plane angles are less reliable
- Pose landmarks give no spine, scapula or pelvis-orientation points
- Must stay within the ethics approval: adult university students, convenience sample

**Assumptions**

- Users have minor, self-manageable concerns and answer red-flag questions honestly
- Users can set up a phone so their whole body is in frame
- At least one physiotherapist reviews the content and rates recorded reps; if not, rules rest on published literature and the limitation is stated
- Supervisor accepts the pivot (D1)

**Dependencies**

- Flutter and Dart; Riverpod for state
- `google_mlkit_pose_detection` (on-device pose model, 33 landmarks)
- `camera` for the live feed; `flutter_tts` for spoken cues
- A local storage package (section 8)

## 10. Evaluation and measurable objectives

These objectives replace the IR's non-measurable ones. Each maps to requirements above.

| Obj | Objective | Method | Measure and target |
| --- | --- | --- | --- |
| O1 | Joint angles are accurate enough to coach | Compare app angles with a goniometer or manually annotated video on fixed poses | Mean absolute error per joint; ≤ 10° in-plane (*provisional*) (NF-3) |
| O2 | Coaching runs in real time on a mid-range phone | Log frame rate and cue latency during sessions | ≥ 20 fps; cue latency ≤ 500 ms (*provisional*) (NF-1, NF-2) |
| O3 | The app judges rep form like a physiotherapist | Physiotherapist and app independently label recorded reps correct or incorrect | Cohen's kappa per exercise; moderate agreement or better (κ ≥ 0.41) |
| O4 | Users find the app usable | 30+ students use it, then complete the System Usability Scale | Mean SUS ≥ 68 (NF-8) |
| O5 | The rule engine is correct and safe | Unit tests over every rule-table entry and every red-flag path | 100% pass (RE-1, NF-7) |

O3 follows the design of a published validation of a commercial motion coach, where physiotherapists and the system rated the same exercises. If no physiotherapist is available, O3 becomes agreement with the developer's own labels and is reported as a limitation.

## 11. Increments, risks and open items

### 11.1 Requirements by increment

Weeks are counted from Mon 26 Oct 2026 (D8, D9). Setup (repo scaffold, CLAUDE.md, `coach_core` pose types) was done before week 1.

| Increment | Weeks | Requirements | Exit criterion |
| --- | --- | --- | --- |
| 1. Pose pipeline, risk-first | 1–2 | PP-1–6, FC-1–3, FC-6 for one shoulder and one hip exercise; form rules use `TODO(threshold)` placeholders until the baseline is measured; NF-10 (CI) | O1 baseline measured; O2 met on reference device |
| 2. Onboarding, intake, rule engine | 3 | ON-1–4, IQ-1–5, RE-1–5 | Rule engine tests pass; red-flag paths blocked |
| 3. Coaching for remaining exercises | 4–5 | FC-1–8 for all v1 exercises (about 4), HE-2; FC-7 and FC-8 held in memory until storage lands in Increment 4 | Every exercise has working rules and cues on fixtures |
| 4. History and evaluation | 6 | HE-1, HE-3, minimal evaluation export, O3, O4 (rest of HE-4 and HE-5 only if time allows) | Evaluation data collected |

Weeks 7–8 are for report writing and the presentation; bug fixes only, no new features. Supervisor, physiotherapist and ethics actions start in week 1 because O3 and O4 depend on them.

### 11.2 Key risks

| Risk | Effect | Mitigation |
| --- | --- | --- |
| Some exercises cannot be coached reliably by camera | Fewer exercises in v1 | Test coachability in Increment 1; drop or replace weak exercises early |
| No physiotherapist available | Weaker validity claim | Contact several early; fall back to literature and state the limitation |
| Pelvic tilt and scapular motion not visible | Some cues unavailable | Cue only what landmarks support; give those cues as instructions instead |
| Supervisor rejects the pivot | Rework | Raise it by 30 Oct 2026 with the feasibility and survey evidence |
| Timeline slips | Unfinished features | Cut Could-haves first; never cut evaluation |

### 11.3 Open items

- [ ] Supervisor approval of the pivot (D1)
- [ ] Choose the local storage package (section 8)
- [ ] Physiotherapist review of exercises, red-flag questions and form cues
- [ ] Set form-rule thresholds after the Increment 1 baseline
- [x] Decide wall slide camera view: front view (spike, 26 Oct)
- [ ] Update IR problem statements and objectives to match this spec
- [ ] Confirm ethics approval covers O3 video recording of participants (consent form, storage, physiotherapist access, deletion) and O4 (30+ students), or apply now
- [ ] Draft red-flag questions from a published source for physiotherapist confirmation
- [ ] Replace the placeholder programme content in `assets/programme/` (red-flag questions, hips emphasis question, dosage, base programmes, rules, reason wording) with reviewed content; the list is in PR #6
- [ ] Build the placeholder guard with the intake screens (D19)
- [ ] Re-plan the remaining weeks and set the final v1 exercise list (D16)
- [ ] Set up CI to run `coach_core` tests on every push (NF-10)
