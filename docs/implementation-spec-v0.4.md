# Implementation spec: v0.4 flow (D39–D43)

Written 3 Dec 2026. This turns decisions D39–D43 (`docs/requirements.md` section 0) into modules that separate Claude sessions can build one at a time. Each module says what to read first, what to change, what not to touch, how to test it and when it is done.

**Order.** Modules are numbered in build order: pure-Dart logic in `coach_core` first, then storage, then content, then screens, then the coaching extras. A module starts only when every module in its "Needs" line is merged. Modules on the same row of the map below can run at the same time, because they touch different files.

**If anything here disagrees with the code, stop and ask the developer.** The spec was written from a read of the code on 3 Dec (commit `8227d4f`); names and lines may have moved.

## How to hand a module to a session

Paste this, with the module number:

> Read `CLAUDE.md`, then `docs/implementation-spec-v0.4.md` sections "Rules for every module" and "Module Mx". Implement Module Mx only. Ask me before deciding anything the module leaves open.

## Rules for every module

- Follow `CLAUDE.md`: branch → implement → tests → pre-commit hook → `fyp-reviewer` → commit → PR, one module per PR (split a module into more PRs if it gets large). Commit messages end with a `Verified:` line.
- Business logic goes in `coach_core` (pure Dart, no Flutter). Widgets and providers stay thin.
- Do not edit a test to make it pass. Tests that only exist for removed features (intake, red flags, programme screen, posture check) are deleted with the feature; say so in the PR. Tests for kept behaviour are changed only where the behaviour changed on purpose, and the PR names each one.
- A new guard or test counts only if it can fail: show it failing on an injected violation in a scratch copy.
- No new package dependencies unless the module says so. The NF-4 allow-list in `test/architecture/on_device_only_test.dart` is not changed without the developer's agreement.
- Nothing stores or sends camera frames or landmark streams (NF-4). Stored values are numbers per rep or per set only.
- App strings pass `test/architecture/copy_guard_test.dart`. Never grade the user's posture or body, never claim to fix, treat or cure.
- Camera, ML Kit, speech and frame rate cannot be checked by tests. Each module lists what the developer must check on the iPhone; the PR says it is not yet checked until they confirm.
- Each PR updates `docs/progress.md` (and the requirement rows it names) when it merges.
- Things this spec calls **developer approval** are shown to the developer in the PR before merge.

## Module map

| Row | Module | Needs | Area |
| --- | --- | --- | --- |
| 0 | M0 Tag the posture code | – | git |
| 1 | M1 Remove the posture module from `coach_core`; keep the upside-down rule | M0 | core |
| – | ~~M2 Per-rep value~~ dropped (D44) | – | – |
| 1 | M4 Good-rep target and overlay geometry | – | core |
| 1 | M5 Demonstration clips | – | core + tool |
| 1 | M3 Exercise-centred history and set progression | – | core |
| 3 | M6 Storage | M3 | app platform |
| 3 | M7 Content | – (can start any time) | assets |
| 3 | V1 Theme and shared widgets (`docs/visual-design-spec.md` section 6, D45) | – | app |
| 4 | M8 App flow: remove old screens; disclaimer, home, exercise screen, routing | M1, M3, M6, M7, V1 | app |
| 5 | M9 Coaching run: sets, rest, set summary, saving | M8 | app |
| 6 | M10 History screen | M9 | app |
| 6 | M11 Coaching extras: privacy mode, target overlay, upside-down prompt | M4, M9 | app |
| 7 | M12 Demonstration player | M5, M8 | app |
| any | M13 Right-leg split squat coachability test | developer recordings | spike |
| any | M14 Split squat leg-swap repair and re-evaluation | PR #46 merged | core + docs |

M2 was dropped on 4 Dec (D44), so M3 no longer waits for it.

---

## M0 Tag the posture code

**Why.** D43: the report must be able to cite the code that produced the O6 result before it is deleted.

**Do.** On `main` at the commit before any removal, create an annotated tag `posture-check-final` ("Posture check and spike code before removal, D39, D43"). Ask the developer before pushing the tag.

**Done when.** `git show posture-check-final` points at a commit that still contains `packages/coach_core/lib/posture/`.

---

## M1 Remove the posture module from `coach_core`; keep the upside-down rule

**Needs.** M0.

**Read first.** `packages/coach_core/lib/posture/posture_orientation.dart`, `packages/coach_core/lib/coaching/live_coach.dart` (`FramingCheck`, `LiveCoach`), `docs/progress.md` known issue "An upside-down phone…" (28 Nov).

**Do.**
1. Move `headBelowHips` and `OrientationTally` from `posture/posture_orientation.dart` to `packages/coach_core/lib/pose/orientation.dart`, unchanged in behaviour, with their tests (`test/posture/posture_orientation_test.dart` → `test/pose/orientation_test.dart`).
2. Add an upside-down check to the coaching framing: `FramingCheck` gets a field (for example `upsideDown`) that is true when most measurable frames in a recent window had the head below the hips. Coaching must not leave framing, and must pause if already coaching, while it is true. Choose the window length from the existing framing timings in `LiveCoachSettings`; it is an engineering choice, not a clinical threshold, so comment it as such.
3. Delete the rest of `packages/coach_core/lib/posture/` and its exports from `coach_core.dart`: `posture_capture.dart`, `posture_check_content.dart`, `posture_check_run.dart`, `posture_measures.dart`, `saved_posture_check.dart`, and their tests in `test/posture/`. Check nothing outside the posture module and the app's posture screens imports them; if something does, stop and ask.
4. The app still compiles after this module only if the app-side posture code is removed in the same PR. So this PR also deletes: `lib/features/posture_check/`, `lib/features/posture_spike/`, the posture route and button (`Routes.postureCheck`, its `GoRoute`, `onOpenPostureCheck` on the programme screen), the posture spike entry in `lib/app/dev_tools.dart`, the posture tiles in `lib/features/history/history_screen.dart`, `PostureCheckRepository` and its methods in `lib/features/history/user_data_store.dart` and `lib/platform/storage/sqlite_user_data_store.dart` (leave the SQLite tables; M6 resets the schema), `assets/programme/posture_check.json` and its `pubspec.yaml` entry, and the tests `test/app/posture_check_flow_test.dart`, `test/features/posture_check/`, `test/features/posture_spike/`, `test/platform/storage/posture_check_store_contract_test.dart`, plus the posture parts of `test/app/history_flow_test.dart` and `test/app/set_progression_flow_test.dart`.

**Do not.** Touch `coaching/plausibility.dart` (the side-view depth check is coaching code, not posture code). Remove `docs/spikes/posture-repeatability.md`.

**Tests.** Orientation tests still pass after the move. New `LiveCoach` tests: frames with the head below the hips keep coaching in framing; turning back upright allows it; a run that goes upside down mid-set pauses. If a recorded upside-down fixture exists, use it; otherwise build frames by flipping y of a recorded fixture in the test, and say so.

**Done when.** `dart test` in `coach_core`, `flutter analyze` and `flutter test` pass; `grep -ri posture lib packages/coach_core/lib` finds only the word in comments or the rule's own docs; requirements row HE-5 already says cut (D39), and the known issue in `docs/progress.md` is marked fixed in logic, device check pending.

**Device check (developer).** Start coaching with the phone upside down: coaching does not start. The on-screen prompt comes in M11 (built in M11 PR 1, #54).

**Built (#39, merged 4 Dec; device check passed 4 Dec).** M0's tag `posture-check-final` is on `9b49ed7` (PR #38), developer's choice. Decisions and findings the spec did not cover:
- *Window:* `LiveCoachSettings.upsideDownWindow`, time-based, 1 s (same as `readyAfter`); a tie or an empty window counts as upright; frames where it cannot be told are not counted (developer's decision).
- *Mid-set:* coaching pauses on the first frame the window says upside down, with no `pauseAfter` grace, and that frame is not given to the session (developer's decision).
- *Single inverted frames:* any frame with the head below the hips goes to the session as "not measurable", even while the window still says upright. Without this a test counted a phantom rep during the turn (developer's decision).
- *Not in the spec's list:* `lib/features/history/delete_all_data.dart` also used the posture provider; that line was removed. `pubspec.yaml` lists the `assets/programme/` folder, not files, so it needed no change.
- *Kept on purpose:* SQLite migration 6 and the posture tables in `SqliteUserDataStore.tables` (delete-all still clears them) until M6; so the done-when grep still finds `posture_checks` and `posture_values` in `sqlite_user_data_store.dart`. The delete-all dialog still says "your posture checks" until M8 (developer's decision).
- *Coverage lost until M6:* no test now checks that delete-all clears posture rows (the posture store contract test went with the feature). The v1, v3 and v4 upgrade tests still run migration 6.
- *Known limits:* the check needs the head and a hip in view, so for the wall slide (front view, hips not required for framing) it is silent if the hips are not detected. If head or hips are unreadable for over 1 s while coaching, the window empties and one bad inverted frame pauses at once (resumes after `readyAfter`). On the iPhone one mid-set flip counted one extra rep; a simulation of the turn alone did not reproduce it (`docs/progress.md` known issues).
- `OrientationTally` has no production caller now (only its test); a candidate to remove.

---

## M2 Per-rep value (dropped, D44)

**Dropped 4 Dec (developer's decision, D44). Do not build.** On the 28 Nov wall slide takes the rep's peak reach could not tell half-range reps (1.61 to 1.82 shoulder widths) from good reps (1.52 to 1.86), as O3 found, and the developer judged a height chart not useful to users. M9's set summary shows a rep row of form cues instead. The original text is kept below for the record.

**Needs.** Nothing.

**Why.** The set summary chart (M9) and history (M10) show each rep's depth or reach.

**Read first.** `packages/coach_core/lib/coaching/coaching_session.dart` (`RepResult`, `CoachingSession`), `movement.dart` (rep phases, driver, `direction`), `form_rule_evaluator.dart` (how `repMinimum`/`repMaximum` track an extreme per rep), `packages/coach_core/lib/history/history_records.dart` (`CompletedSet`).

**Do.**
1. Add to `RepResult` the rep's driver extreme over the frames of that rep: the minimum when the movement's `direction` is `decreasing` (split squat knee angle), the maximum when `increasing` (wall slide reach). Same units as the driver (degrees or body-size units). Nullable: `null` if no frame of the rep had a measurable driver. Hold exercises have no reps and are unaffected.
2. Carry it into `CompletedSet` (it already holds `reps`), so it can be stored.

**Do not.** Change rep counting, phases, thresholds or cues.

**Tests.** Unit tests with hand-built driver sequences (decreasing and increasing). Fixture tests: on the recorded split squat and wall slide takes, every counted rep has a value, partial-range reps have a less extreme value than full reps of the same take (state which takes and reps in the test). Existing rep-count fixture tests unchanged.

**Done when.** `dart test` passes; no app change needed beyond compiling.

---

## M3 Exercise-centred history and set progression

**Needs.** Nothing (M2 dropped, D44).

**Why.** D40, D43(e): no programme; each exercise done is its own History entry, with 1 or 2 sets. D30 set progression becomes per exercise.

**Read first.** `packages/coach_core/lib/history/history_records.dart` (`SavedProgramme`, `CompletedSet`, `SessionRecord`, `NextStep`), `packages/coach_core/lib/rules/set_progression.dart` (`SetLevel`, `setsToOffer`, `answerOffer`, `FeelRating`), their tests.

**Do.**
1. Add an `ExerciseEntry` value class: `id` (0 until stored), `exerciseId`, `exerciseName`, `startedAt`, `finishedAt` (null until the run ends), `sets` (1 to `SetProgression.maxSets` `CompletedSet`s, in order), `feelRating` (nullable). Helpers the screens need: clean reps (reps with no flagged rule) and total reps across sets; whether a per-side set's other side was done or skipped (keep D29 behaviour in `CompletedSet` as it is).
2. Change set progression to be keyed by exercise:
   - `setsToOffer` takes the exercise's `SetLevel` and that exercise's latest finished `ExerciseEntry` (instead of a programme id and session). Offer `level.sets + 1` when the latest entry was rated `tooEasy` or `aboutRight`, the offer was not already answered after that entry, and `sets < maxSets`. No session-time `fits` check (there is no session time any more).
   - `answerOffer` records the entry id the offer followed.
3. Remove `SessionRecord`, `SavedProgramme`, `NextStep`, `DoSet`, `FinishSession` and other programme-session types **only if** nothing outside the app's programme/intake code uses them. The programme rule engine (`packages/coach_core/lib/rules/`) stays, with its tests (D43(c)); if the engine itself depends on one of these types, keep that type and say so in the PR.

**Tests.** `ExerciseEntry` construction rules (1–2 sets, ids, finished after started). Set progression: offer after Too easy and About right, none after Too hard or no rating, none once answered, none at 2 sets, accepting moves to 2, declining stays at 1; entries of other exercises never affect this one. Keep the property-style tests if they exist for the old rule, rewritten for the new inputs.

**Done when.** `dart test` passes. The app will not compile against the old types until M6 and M8; if this PR cannot compile the app, put M3 and the provider changes of M6 in one PR and say so, or keep the old types until M8 removes their last use. Ask the developer which.

**Decided (developer, 4 Dec; #41).**
- M3 landed alone and the old types stay until M8. `SessionRecord`, `SavedProgramme`, `NextStep`, `DoSet`, `FinishSession`, `continuesSession` and `coversProgramme` are still in `history_records.dart`. The session-keyed rule is renamed `sessionSetsToOffer` / `sessionAnswerOffer`; the app's old programme flow is its only user. M8 deletes all of them when it removes the programme flow. The rule engine does not use any of them.
- An entry must be stored before its offer is used. `setsToOffer` gives no offer for an entry with id 0, and `answerOffer` throws on `entryId <= 0`.
- The offer comes from the exercise's latest **finished** entry. A run abandoned after it does not hide the offer it earned. `setsToOffer` still returns null for an unfinished entry, as a safeguard.
- Choices made while building (not in the spec):
  - An entry rejects sets of another exercise and an empty `exerciseId`.
  - `setsToOffer` takes `exerciseId` and gives no offer for another exercise's entry.
  - The other-side helper is `ExerciseEntry.otherSides`, an `OtherSide` value per set: `notPerSide`, `done`, `skipped` or `notReported`.
  - A rating is allowed on an unfinished entry, so M9 can store it before the user leaves the final summary.
- Limits left for later modules:
  - `ExerciseEntry.copyWith` cannot set `finishedAt` or `feelRating` back to null.
  - `ExerciseEntry` has `toJson` (for tests) but no `fromJson`. M6 stores it in tables.
  - `CompletedSet` still allows `selfReported` without `coachedSide`; this predates M3. `otherSides` then shows the set as done or skipped, not as not per-side.

---

## M4 Good-rep target and overlay geometry

**Needs.** Nothing.

**Why.** D42 target-zone overlay; developer's choice 3 Dec: the overlay shows the **good-rep target**, the level a rep must reach to count without a depth cue. Since D44 (4 Dec) the target is used by the live overlay (M11) only; there is no per-rep chart.

**Read first.** `packages/coach_core/lib/coaching/exercise.dart`, `movement.dart`, `measurement.dart` (`VerticalOffset`, `JointAngle`, `MeasureContext.bodySize`), `form_rule.dart`, `assets/exercises/*.json`.

**Do.**
1. `goodRepTarget(ExerciseDefinition)` → the driver's `bottomLevel`, tightened by every **enabled** `repMinimum`/`repMaximum` rule whose measurement is the same as the driver (same type, points and side): for a `decreasing` driver take the smaller value, for `increasing` the larger. Returns `null` for hold exercises. With today's data: split squat 110 (rule `partial_depth`), wall slide 1.35 (no such rule). Test both from the shipped JSON.
2. `targetGuide(ExerciseDefinition, MeasureContext, PoseFrame)` → what to draw, in image pixel coordinates, or `null` when not measurable this frame:
   - `verticalOffset` driver: a horizontal line at the image y where the `to` point would sit at the target (for the wall slide: mean shoulder y minus target × body size; image y grows downwards), spanning the measured points' x range with some margin. Include whether the current value has reached the target.
   - `jointAngle` driver: the vertex point, the current angle and the target angle, and whether reached, so the UI can draw an arc at the joint.
   - Any other driver type: `null`, documented.

**Tests.** Hand-built frames with known geometry for both driver types, including front-camera mirroring not applied (landmarks are already un-mirrored by the adapter) and `null` cases (missing landmark, zero body size).

**Done when.** `dart test` passes.

**Decided (developer, 4 Dec; M4).**
- Only **depth rules** tighten the target: for a decreasing driver a `repMinimum` rule with `greaterThan`, for an increasing driver a `repMaximum` rule with `lessThan`, enabled, on the same measurement (type, points in order, side selector as written). Other per-rep rules on the driver are ignored. Shipped data: split squat 110, wall slide 1.35.
- `TargetLine` (`y`, `left`, `right`) extends `targetLineMargin` = 0.25 × body size beyond the measured points at each end (a display choice, not a threshold).
- `TargetArc` carries `vertex`, `from` and `to` (hip, knee, ankle for the split squat) so M11 can orient the arc.
- A `jointAngle` driver on `mean` gives `null` (no single joint to draw at).
- Choices made while building: both guides carry `current`, `target` and `reached`; exactly at the target counts as reached (the depth rule fires only past its threshold). Coordinates are the frame's image pixels; M11 applies the skeleton's display mirroring.
- More choices made while building (#42): a driver whose points have no side (e.g. `nose` only) reads as `left`, as `SidedMeasurement.measure` does, so `targetGuide` returns a guide or `null` and never throws on it (`fyp-reviewer` finding). A `near`/`far` driver given a front-view `MeasureContext` still throws `StateError`, as `Measurement.measure` does (a programming error, not a frame problem). New public names exported from `coach_core`: `goodRepTarget`, `targetGuide`, `TargetGuide`, `TargetLine`, `TargetArc`, `ImagePoint`, `targetLineMargin`.
- Finding: if the wall slide `partial_range` rule is ever enabled as it is written now (`repMaximum`, `lessThan`, same measurement as the driver), it counts as a depth rule and moves the wall slide target from 1.35 to its threshold. That follows the decision above, but changing that threshold will also move the overlay line.

---

## M5 Demonstration clips

**Needs.** Nothing.

**Why.** D42, D43(i): a stick-figure demonstration per exercise, from the developer's own recordings, called a "demonstration", never perfect or verified form.

**Read first.** `packages/coach_core/lib/fixtures/pose_fixture.dart`, `packages/coach_core/tool/trim_fixture.dart`, `tool/rep_trace.dart`, a recorded fixture header (`packages/coach_core/test/fixtures/recorded/`).

**Do.**
1. A `DemonstrationClip` format and loader in `coach_core`: exercise id, camera view, image width and height, source fixture file name and rep number, and frames with a relative timestamp and x, y per landmark (no z). Leave out landmarks below the likelihood the skeleton painter uses for drawing, and document that threshold in the format. Keep it small.
2. A tool `packages/coach_core/tool/make_demo.dart` that runs the shipped exercise definition over a fixture, finds rep *n*, checks that rep had no flagged rule, and writes the clip from just before the rep starts to just after it ends. It refuses a rep with a flag.
3. **Developer approval:** which fixture and rep to use for each exercise. Suggest the first unflagged rep of the first normal segment of a tuning take, and show the developer the chosen rep (take, rep number, no form cue) before generating. Output to `assets/demos/<exerciseId>.json`; the app registers the folder in M12.

**Tests.** Loader round-trip; the tool's rep finding on a recorded fixture; refusing a flagged rep.

**Done when.** `dart test` passes and the two clip files exist after the developer approves the reps.

**Decided (developer, 4 Dec; M5).**
- **Cleanest rep** (developer's definition, 4 Dec, after #43; D43(i)): of the reps on the **tuning** takes that the script labels normal and no form rule flagged, the one furthest from every enabled form rule's threshold. Each enabled rule's per-rep statistic (`ruleStatistics`, the value the rule compares) gives a margin to its threshold on the side where it does not fire, divided by the threshold's size: `(threshold − statistic) / |threshold|` for `greaterThan`, `(statistic − threshold) / |threshold|` for `lessThan`; a rep's margin is the smallest over its rules, and the largest margin wins. Code: `demonstrationCandidates` and `rankDemonstrationCandidates` (`lib/evaluation/demonstration_ranking.dart`, exported from `evaluation.dart`, not from the app's library); `dart run tool/make_demo.dart --rank <exercise.json> [left|right] <tuning fixtures...>`. Held-out takes are refused (D26), and a take whose count differs from the script gives no candidate.
- **Limits** (for the report): only enabled rules count. For the split squat that is `partial_depth` alone, so "cleanest" means "deepest"; trunk lean (not measurable from the side, D26) is not judged, and the top two reps differ by 1.4° (75.0° and 76.4°), with no known measurement error for the knee angle. For the wall slide it is `uneven_elbow_height` alone (most even elbows); reach (`partial_range`, disabled) is not judged. Wall slide take 1 rep 5 still reaches 1.63 shoulder widths (`partial_range` statistic), mid-range among take 1's good reps (1.52 to 1.69). Dividing by the threshold only loosely puts rules in different units on one scale (for an angle the margin is relative to 0°, not to the angle's range); with one enabled rule per exercise this changes nothing today, but it would matter if a second rule were enabled. It ranks distance from the app's own cues, not form quality as a physiotherapist would judge it (D21).
- Reps (developer approval, from the ranking over 28 Nov tuning takes 1, 3 and 5, with the tracking check below): wall slide `wall_slide_front_v1_front_developer_20261128T085543Z.json` (take 1) rep 5, uneven-elbow statistic 0.089 against 0.19 (margin 0.53; next 0.115 on take 5 rep 5, since take 5 rep 4 fails the tracking check); split squat `split_squat_side_v2_front_developer_20261128T093940Z.json` (take 1) rep 1, left side near, lowest knee angle 76.4° against 110° (margin 0.31; next 80.6° on take 1 rep 2). Every normal rep of split squat take 5, including the deepest (take 5 rep 5, 75.0°, chosen in #44), fails the tracking check. The wall slide rep is the last normal rep before the deliberate-fault reps; the next rep starts 1.5 s after it is counted, so the 0.5 s after it shows none of the fault. Clips: `assets/demos/wall_slide.json` (42 frames, 1.65 s) and `assets/demos/split_squat.json` (52 frames, 2.12 s). History: #43 used rep 1 of take 1 for both; #44 used the ranking without the tracking check (split squat take 5 rep 5, which had leg swaps).
- Padding: 0.5 s before the rep starts and after it ends (`demonstrationPadding`, a display choice, not a threshold).
- Frames hold the coaching session's **smoothed** landmarks (same smoother and plausibility check as live coaching), not raw ones.
- All 33 landmarks are kept when their likelihood is at least 0.5 (`PoseFrame.defaultMinLikelihood`, the skeleton painter's full-strength threshold); weaker ones are left out.
- Choices made while building: the rep starts on the frame that last left the `top` phase before the rep was counted (a dip below the top level and back does not start it) and ends on the frame that counts it. A frame the session could not measure, or with no landmark left, is left out (the player holds the previous frame). Times are microseconds from the clip's first frame; points are `[x, y]` rounded to 0.1 px; no z or likelihood. `DemonstrationFrame.toPoseFrame` gives a `PoseFrame` (likelihood 1) so M12 can reuse the skeleton painter. A hold exercise, a fixture of another exercise, rep < 1, a side view without a near side or a front view with one is an `ArgumentError` (the tool exits 64); a rep not counted or flagged is a `DemonstrationRefused`, and the tool exits 1. New public names exported from `coach_core`: `DemonstrationClip`, `DemonstrationFrame`, `makeDemonstration`, `DemonstrationRefused`, `demonstrationPadding`.
- **Tracking check** (developer's choice, 4 Dec, after the finding below): `makeDemonstration` refuses a rep whose clip has a landmark moving faster than `demonstrationMaxSpeed` = **10 body sizes per second** between two frames (`fastestMove`; body size is `MeasureContext.bodySize` of the later frame), and the ranking leaves such reps out; the tool exits 1 and `--rank` prints each candidate's fastest move. An engineering setting, not a clinical threshold: on every normal rep of the tuning takes, real movement peaked at 4.6 body sizes per second (wall slide take 5 rep 5) and glitches started at 15.3 (every normal split squat rep of take 5, 15.3 to 18.5, always a foot index (toe) landmark; wall slide take 5 rep 4, 24.0, right elbow). Any limit from about 5 to 15 picks the same reps. The gap was judged on normal, unflagged **tuning** reps only (D26); outside them it is narrower: split squat tuning take 1 rep 8 (trunk lean, never a candidate) peaks at 11.75 (left foot index), and held-out reps reach 9.37 (split squat take 4 rep 1) and 5.10 (wall slide take 6 rep 5), all with no limit applied. A clip whose tracking cannot be checked at all (no two consecutive frames with a body size) is refused too (`checkTracking`; developer's decision, 4 Dec: a rep that cannot be checked is not trusted. In `--rank` such a rep stops the ranking with this refusal instead of being skipped; no committed tuning take has one). Blind spots: a step whose later frame has no body size is skipped, and a landmark is compared only between consecutive frames that both have it, so a glitch next to a dropout can pass. The ranking makes each candidate's clip with no limit and applies the limit itself, so any other refusal there surfaces as a bug instead of hiding a rep. New public names: `demonstrationMaxSpeed`, `fastestMove`, `checkTracking` (from `coach_core`), `DemonstrationCandidate.speed` (evaluation library).
- **Finding that led to it (4 Dec):** the #44 split squat clip (take 5 rep 5) had **left/right leg label swaps**: ML Kit swapped the legs in 2 frames near 0.17 s and in the 13 frames from 1.29 s to 1.79 s, and the 80 ms smoother smeared each swap over a few frames (left ankle x 110 to 300 px in about 80 ms). The side-view plausibility check (depth order) did not drop them. **Still open:** whether such swaps affect live split squat coaching (rep counting or the depth cue) has not been checked; take 5 is a tuning take for the split squat rep levels and `partial_depth` (docs/evaluation/o3-split-squat.md), and its foot glitches were not known then. Take 1, the source of the shipped split squat clip, also has a foot glitch later (rep 8, 11.75 body sizes per second).
- A test ranks every committed tuning take of each exercise, checks that the shipped clip is the top candidate, and regenerates it to match the committed file; another pins the approved reps; another checks both shipped clips move no faster than the limit.
- From M5 for M12: the clip's points are un-mirrored (anatomical sides), so mirror for display as the live preview does; register `assets/demos/` in `pubspec.yaml` (not done in M5). The 0.5 s after the rep falls in the next rep's flag window (FC-7); rep 6 is unflagged on both takes.

---

## M6 Storage

**Needs.** M3.

**Why.** D43(e), D43(f): history is a list of exercise entries; start fresh, no data carried over. D43(h): privacy mode choice is remembered. D43(d): no age confirmation.

**Read first.** `lib/features/history/user_data_store.dart`, `lib/platform/storage/sqlite_user_data_store.dart` (migrations list, `schemaVersion`), `lib/features/history/history_providers.dart`, `lib/features/onboarding/settings_repository.dart`, `onboarding_record.dart`, `lib/platform/storage/shared_preferences_settings_repository.dart`, the storage contract tests in `test/platform/storage/`.

**Do.**
1. Replace `ProgrammeRepository` and `SessionRepository` with one interface for exercise history, for example `ExerciseHistoryRepository`: start an entry, add a set, add the other side of a per-side set (D29), finish an entry, rate an entry, list entries newest first, latest entry for an exercise, read and save an exercise's `SetLevel`. `deleteAll` stays (HE-3).
2. SQLite: add a migration that drops every old table (programmes, sessions, exercise results, reps, form events, self-reported sides, set levels, posture checks, posture values) and creates the new tables. Old data is not carried over (D43(f)). Keep earlier migrations in the list so the upgrade path still runs; check how the existing upgrade tests work and keep them meaningful.
3. In-memory fake behind the same interface; one contract test suite run on both, as now (D24).
4. Settings: add the privacy-mode flag (default off) to the settings repository and both implementations; `clear()` resets it. Remove `adultConfirmed` from `OnboardingRecord`; onboarding is complete when the disclaimer is accepted.
5. Providers in `history_providers.dart` expose the new repository; remove the programme ones.

**Do not.** Reach storage from coaching code except through the interface (the NF-4 guard checks this).

**Tests.** Contract suite on both stores (entries, sets, other side Done and Skip, ratings, set levels per exercise, delete all); upgrade from the current schema version leaves an empty, working new schema; settings round-trip for the privacy flag.

**From M1.** The posture tables (`posture_checks`, `posture_values`) still exist and are in `SqliteUserDataStore.tables`; nothing reads or writes them since #39. The drop migration must remove them, and the upgrade test should check they are gone (no test covers clearing them now).

**From M3 (#41).**
- **Latest entry:** "Latest entry for an exercise" must be the latest **finished** entry, since that is what `setsToOffer` expects (developer's decision). An abandoned run must not hide an earned offer. A query that returns the newest entry of any state breaks this, so the contract tests should cover it.
- **Entry with no sets yet:** `ExerciseEntry` needs 1 to 2 sets. M9 starts the entry when coaching starts, before any set exists, so a started run cannot be returned as an `ExerciseEntry` until its first set is added. Ask the developer how to handle a started entry with no sets. Options:
  - Store the entry row only when the first set ends.
  - Keep a zero-set row internal to the repository and leave it out of lists.
  - Relax the 1-set minimum in `coach_core`, which changes M3's rule.
- **Offer answers:** `answerOffer` needs a stored entry id. `SetLevel.offerAnsweredAfter` now holds an entry id per exercise, not a session id.

**Done when.** `flutter test test/platform` and `test/architecture` pass. Widget flow tests may still fail until M8; say which in the PR, or land M6 together with M8 if the developer prefers (ask).

**Decided (developer, 4 Dec; M6 PR).**
- A started entry is stored only when its first set ends: `ExerciseHistoryRepository.startEntry(firstSet)` creates the entry with that set and returns its id. A run left before any set ends leaves nothing. M3's 1-set minimum is unchanged.
- M6 lands **additively**, with every test green. Removing the old interfaces would stop the app compiling, and the pre-commit hook runs `flutter analyze` and `flutter test`. So `ProgrammeRepository`, `SessionRepository`, their providers and tables, and `OnboardingRecord.adultConfirmed` stay. **M8** removes them with the old flow, adds the migration that drops the old tables (programmes, sessions, exercise results, reps, form events, self-reported sides, set levels), removes `adultConfirmed` (onboarding complete on disclaimer acceptance), and simplifies `UserDataStore` to the exercise history plus `deleteAll`.
- Schema 7 drops the posture tables and adds `exercise_entries`, `entry_sets` (position 1–2), `entry_reps`, `entry_form_events`, `entry_other_sides` and `exercise_set_levels`.
- Choices made while building (not in the spec):
  - The repository is `UserDataStore.exerciseHistory`, not more methods on `UserDataStore`: its method names (`addSet`, `setLevel`, …) clash with the old session and programme ones. `deleteAll` stays on `UserDataStore`.
  - Rejected with `ArgumentError`: a set added to a finished entry, a third set, a set of another exercise, finishing twice or before the start, a set level whose answered offer is not a stored entry of that exercise, an empty exercise id. The other side may still be reported after finishing.
  - `entries()` lists unfinished entries too (newest first by start, then id); `latestFinishedEntry` orders by finish time, then id.
  - Privacy mode is `SettingsRepository.loadPrivacyMode` / `savePrivacyMode`, key `coaching.privacyMode`. No provider for it yet (M11). Provider added in M11 PR 1: `privacyModeProvider` in `lib/features/coaching/privacy_mode.dart`.
  - New providers: `exerciseHistoryRepositoryProvider`, `exerciseEntriesProvider` (invalidated by delete-all).
- Review fixes (fyp-reviewer, #47):
  - `exercise_set_levels.offer_answered_after` has no foreign key, so removing an entry can never reset a level. `saveSetLevel` checks the id in code. A test asserts the table has no foreign key.
  - Reads select entry ids with a subquery, not one bound variable per entry. Older Android SQLite allows only 999 bound variables, so History would have broken after about 1,000 runs (NF-12).
- Known, left as is:
  - After `deleteAll`, SQLite starts entry ids from 1 again (plain `INTEGER PRIMARY KEY`); the fake keeps counting. Harmless while nothing holds an id across a delete.
  - The two restart tests `return` early for the fake, so they report as passed rather than skipped (same pattern as the old contract file).
  - No test covers `deleteAllDataProvider` invalidating `exerciseEntriesProvider` (see M10 "From M6").

---

## M7 Content

**Needs.** Nothing (assets and their parsers only).

**Why.** D40, D43(b), D43(g); developer's choices 3 Dec: Learn notes drafted by Claude and approved by the developer; disclaimer used as drafted.

**Read first.** `assets/programme/programme_rules.json` (the `exercises` catalogue: name, region, dosage, `perSide`), `assets/programme/intake_questions.json`, `lib/features/intake/programme_content.dart` (content gate, D19), `docs/content/exercise-evidence.md`, `docs/content/dosage-research.md`, `docs/content/cue-wording-research.md`, the cue text in `assets/exercises/*.json`, `test/architecture/copy_guard_test.dart`.

**Do.**
1. **Home catalogue.** A content file listing the body parts in order with their labels and exercise ids: "Shoulders and upper back" → `wall_slide`; "Hips and legs" → `split_squat`. Put it where the developer agrees (suggest `assets/programme/home.json` with a version and status, like the other content files). Name, dosage and `perSide` keep coming from `programme_rules.json`; do not duplicate them.
2. **Learn notes.** Add to each exercise's data (suggest a `learn` object in `assets/exercises/<id>.json`, with a `source` field): what the exercise works, what the user should feel, and the common mistakes the cues watch for. Draft from `docs/content/` only. No posture-improvement or treatment claims (D32 wording rules). **Developer approval** of the wording in the PR.
3. **Disclaimer text** (D43(g), used as drafted):

   > **Before you start**
   > This app guides you through exercises and gives feedback on your form using your phone's camera. It does not diagnose or treat any condition, and it does not replace advice from a health professional.
   > • Check with a doctor or physiotherapist before starting any new exercise programme.
   > • Stop if an exercise causes pain, dizziness or feels wrong, and speak to a health professional.
   > • Go at your own pace and stay within what feels comfortable.
   > Button: **I understand**

   Keep it as app strings in the onboarding screen (M8) or as content, whichever matches how the welcome text is held today; the copy guard must cover it either way.
4. **Content gate (D19).** The gate keeps refusing placeholder content in release builds and stopping on a load failure, for the content that remains (home catalogue, programme catalogue, exercises). Find out whether parsing `programme_rules.json` needs `intake_questions.json`; if it does, keep loading it and tell the developer; if not, the app stops loading it. Do not delete `intake_questions.json` or the rule engine (D43(c)); ask the developer whether its red-flag questions should be removed from the file now.

**Tests.** Parser tests for the home catalogue (unknown exercise id, empty body part, missing label are errors). Learn notes parse and are non-empty for every catalogue exercise. Copy guard passes; show it failing on a planted claim in a learn note.

**Done when.** `dart test`, `flutter test test/architecture` and the content tests pass; the developer has approved the learn notes.

**Decided (developer, 5 Dec; M7, #48).**
- Home catalogue at `assets/programme/home.json` (version, status, source, `bodyParts` with `id`, `label`, `exercises`). Parsed by `HomeCatalogue` in `coach_core` (`content/home_content.dart`). `HomeContent` loads it with the programme catalogue and the exercise table and refuses, at load: an exercise missing from the programme catalogue, one with no coaching file (D16), one with no learn note, and a learn note naming a disabled rule. Also rejected: no body parts, a repeated body part, an exercise on two cards, an empty body part, a missing or blank label, a non-snake_case id.
- Content gate **additive**, as in M6: `loadHomeContent` and `homeContentGateProvider` (`lib/features/home/home_content.dart`) read `home.json`, `programme_rules.json` and the exercise files, **not** `intake_questions.json` (`ProgrammeRuleTable` parses on its own; only the rule engine needs the questionnaire). Placeholder content is refused in release and profile builds (home file, catalogue or any learn note), a load failure is a hard stop. The intake gate (`contentGateProvider`) stays until **M8** switches to the new gate and removes it. `AssetReader`, `assetReaderProvider` and `allowPlaceholderContentProvider` moved to `lib/app/content_assets.dart`; `programme_content.dart` re-exports them until M8.
- Red-flag questions stay in `intake_questions.json` for now; decide with "Not sure where to start?" (the questionnaire parser requires them and the kept rule engine needs the questionnaire). *Later: removed with the engine, D47.*
- Learn notes: a `learn` object in each exercise file with `works` (a list of short phrases: body part and muscle), `mistakes` (`rule`, short `text`), `stop` (D30 advice), `status`, `source`. Developer's choice (5 Dec, after a first draft with sentences and a "what you may feel" part): short phrases only, no "feel" part. Wall slide works "Shoulder blades, mainly the serratus anterior along the sides of your ribs" (EMG: serratus anterior is the main muscle; trapezius and deltoid low, so not "shoulders" in general); split squat "Front of your thighs (quadriceps)" and "Buttocks (glutes)" (Knoll et al. 2019, Mausehund et al. 2019, Neto et al. 2020; sources in each `source`). Mistakes "Uneven elbows" and "Shallow reps", only for enabled rules. **Approved by the developer, 5 Dec** (status stays provisional: no physiotherapist review, D21). The exercise parser checks that a mistake's rule exists; whether it is enabled is checked in `HomeContent`, so test variants with a rule switched off still parse.
- Disclaimer: the welcome text is app strings today, so the D43(g) text is app strings too, as constants in `lib/features/onboarding/disclaimer_copy.dart` (scanned by the copy guard; a test checks the three advice lines). Nothing shows it until M8.

- Choices made while building (not in the spec):
  - Body-part ids are `shoulders_upper_back` and `hips_legs` (use them for keys or routes). They are not tied to the rule engine's region ids (`shoulders`, `hips`) and `HomeContent` ignores `CatalogueExercise.region`.
  - That every catalogue exercise appears on a home card is checked only by a shipped-content test (`coach_core` `test/content/home_content_test.dart`), not at load: a catalogue exercise missing from `home.json` simply has no card.
  - A learn note's `status` counts for the gate: a placeholder learn note on a home exercise blocks release and profile builds (D19). Form-rule `ThresholdStatus` is not part of the gate (as before).
  - Learn mistake texts ("Uneven elbows", "Shallow reps") are separate from `historyLabels` ("Elbows uneven", "Shallow rep") on purpose; the history labels were not changed.
  - Split squat muscles come from two sources found in this module and not in `docs/content/`: Knoll et al. 2019 (doi:10.70252/avxz2000) and Mausehund et al. 2019 (doi:10.1519/jsc.0000000000002617), cited in `split_squat.json` `learn.source`. Hamstrings left out (only measured under a barbell load). The wall slide note says "Shoulder blades", not "shoulders": its deltoid and trapezius activity is low (Uysal 2022).

**From M7 (#48, for M8).** Show the disclaimer from `disclaimer_copy.dart`; switch the app to `homeContentGateProvider`, then delete `contentGateProvider` and the re-export in `programme_content.dart`. Name, dosage and `perSide` come from `HomeContent.catalogue`, learn notes from `HomeContent.exercises`. On the exercise screen show the learn note's `works` phrases, its `mistakes` texts and its `stop` line; `stop` is the exercise's D30 stop-and-see-a-professional note (CLAUDE.md hard rule), so it must stay visible. The split squat mistake says nothing about the right side, which has no cue (D29); keep any new wording that way. Test fixtures: `test/support/test_content.dart` has no home or learn data yet; `test/features/home/home_content_test.dart` reads the project files with per-path overrides, which may be the simpler pattern for M8's screen tests.

---

## M8 App flow: remove old screens; disclaimer, home, exercise screen, routing

**Needs.** M1, M3, M6, M7, V1 (theme and shared widgets, `docs/visual-design-spec.md`). Screens use the V1 theme and widgets; no colours hard-coded in feature code (D45).

**Read first.** `lib/app/router.dart` (`redirectFor`, routes), `lib/app/routes.dart`, `lib/features/onboarding/`, `lib/features/intake/`, `lib/features/programme/`, `test/app/router_test.dart`, `test/app/app_flow_test.dart`, `test/support/test_content.dart`, `test/support/accessibility.dart`.

**Do.**
1. **Remove** the intake questionnaire, red-flag and professional-advice screens, the under-age screen, the programme screen and the session-finished screen, with their controllers, providers, routes and tests (D40, D41, D43(d)). Keep `lib/features/intake/programme_content.dart` or move the content gate to a better-named file; keep `content_screens.dart` if the content stop screens are still used.
2. **Routes:** disclaimer (onboarding), home (`/`), exercise screen (`/exercise/:exerciseId`), coaching (`/coach/:exerciseId`), history, about, dev (debug and recording builds only, as now).
3. **Redirect rules** (`redirectFor`): until the disclaimer is accepted, only the disclaimer is reachable; after acceptance, onboarding routes go to home; the exercise and coaching routes open only for an exercise id that is in the home catalogue and has coaching data (D16); anything unknown goes home. Developer screens get no exemption.
4. **Disclaimer screen:** the M7 text, one button "I understand". Accepting stores the record (M6) and goes home.
5. **Home** (D43(b)): one page; one card per body part from the home catalogue; tapping a card expands it to show that body part's exercise cards (name, dosage such as "1 set of 10 reps" or "10 reps each leg", and the camera view needed); tapping it again collapses it. App bar: a History icon and an About (info) icon (developer's choice 3 Dec). No "Not sure where to start?" (on hold, D43(c)).
6. **Exercise screen:** name, instructions (the exercise's setup steps), the Learn note (M7), a space for the demonstration (filled by M12), the set-offer prompt when `setsToOffer` gives one ("Last time felt about right. Do 2 sets this time?", accept or decline, stored per exercise; developer's choice 3 Dec: shown here, before Start), and a Start button that opens coaching. The camera-privacy note (ON-3, D28) still shows before the first camera use, as now.
7. Accessibility as in NF-8 (#34): headings, labels, tap targets, large text, using `test/support/accessibility.dart`.

**From M1.** The delete-all dialog in `lib/features/history/delete_all_data.dart` still lists "your posture checks"; fix the wording here (developer's decision, 3 Dec). `Routes.postureCheck` and the programme screen's posture button are already gone. When rewriting `router_test.dart`, keep the checks from "the posture check is gone…" (no posture route, `/posture-check` opens no posture screen, no posture entry in developer tools); only its intake setup and programme-button check go.

**Tests.** Rewrite `router_test.dart` for the new rules (including an unknown exercise id and a placeholder content build). App flow test: first launch → disclaimer → home → expand a card → exercise screen → Start reaches the coaching route. Set offer shown and answered on the exercise screen. Accessibility checks on the disclaimer, home and exercise screens. Update `test/support/test_content.dart` for the new content.

**From M6 (#47).** M6 landed additively (developer's decision), so the old storage removal is M8's:
- Remove `ProgrammeRepository`, `SessionRepository`, `InMemoryUserDataStore`'s programme and session parts, `SqliteUserDataStore`'s programme and session methods, and `programmeRepositoryProvider`, `sessionRepositoryProvider`, `historyProvider` and the programme/session fields of `StoredAtStart`. `UserDataStore` keeps `exerciseHistory` and `deleteAll` (the repository's methods may then move onto it, or stay where they are).
- Add migration 8 that drops the old tables, children first: `set_levels`, `self_reported_sides`, `form_events`, `reps`, `exercise_results`, `sessions`, `programmes` (the D43(f) reset). Remove them from `SqliteUserDataStore.tables`. Add an upgrade test from schema 7 (old rows gone; exercise entries and set levels kept). The old upgrade tests in `user_data_store_contract_test.dart` (version 1, 3 and 4) read sessions, so they go with the old API; keep "schema version is the number of migrations" and the delete-all file check, rewritten for the exercise tables.
- Remove `OnboardingRecord.adultConfirmed` and its key `onboarding.adultConfirmed` in `SharedPreferencesSettingsRepository`; `isComplete` becomes `disclaimerAccepted`. A stored key from an older install is harmless (never read, and cleared by delete-all).
- Three test fakes implement `UserDataStore` (`_SlowStart` in `set_progression_flow_test.dart`; `_FlakyAddSet` and `_FailingSessions` in `history_flow_test.dart`). They go or change with those tests.

**Done when.** `flutter analyze` and `flutter test` pass, except the coaching-run tests that M9 rewrites; list those in the PR. Update requirements: ON-1 (new text), ON-2 removed (done), HE-2 (learn notes), and add rows for the home and exercise screens (new IDs agreed with the developer).

**Device check (developer).** First launch on the iPhone shows the disclaimer; home cards expand and collapse.

**Decided (developer, 5 Dec; M8).**
- Two PRs. PR 1: routes, redirect, disclaimer, home, exercise screen, set offer, History as a minimal entry list, and the old screens, controllers, providers and tests removed. PR 2: the old storage (`ProgrammeRepository`, `SessionRepository`, their store methods and providers, the programme/session fields of `StoredAtStart`) and migration 8.
- Coaching saves nothing until M9: the coaching route runs one set at the catalogue dosage (`reps`, `holdSeconds`, `perSide`) and returns to the exercise screen (pop, or go to it when there is nothing to pop).
- History lists `exerciseEntriesProvider` (name, date, each set, form cues, rating) with Delete all and About until M10.
- Requirement IDs HO-1 (home) and HO-2 (exercise screen).

**Built in PR 1 (notes for M9 to M12).**
- `adultConfirmed` and its stored key went in PR 1 (it is onboarding, not the database); `OnboardingState` has no `underAge`; `acceptDisclaimer()` replaces `acceptAsAdult()`. The acceptance is stored under `onboarding.disclaimerAccepted.v2` (developer's decision, 5 Dec), so an install that accepted the old welcome page sees the D43(g) text once.
- The exercise screen keeps the offer's buttons off until the offer has been read again after an answer (Riverpod keeps the old value while reloading).
- Routes: `Routes.disclaimer` (`/onboarding/disclaimer`), `Routes.home` (`/`), `Routes.exercise(id)`, `Routes.coach(id)`, history, about, dev. `redirectFor` takes the content gate (`HomeContentGate?`); `homeExercise(gate, id)` in `router.dart` gives the catalogue entry and coaching data of an exercise on a home card, or null. The router refreshes on the gate. Unknown paths, and `/dev` in a build without developer tools (`onException`), go home.
- Set offer: `exerciseSetLevelProvider(id)` and `exerciseSetOfferProvider(id)` (families, `lib/features/exercise/set_offer.dart`), `answerSetOfferProvider`. **M9:** after finishing or rating an entry, invalidate `exerciseSetOfferProvider(id)` (and `exerciseEntriesProvider`); the set count for the run is `exerciseSetLevelProvider(id)`. Delete-all invalidates both families.
- Text helpers: `dosageText`, `cameraViewText`, `setOfferText` in `lib/features/home/exercise_text.dart` (dosage "1 set of 10 reps", "1 set of 10 reps on each side"; developer can change the wording). `setText`, `completedSetText`, `feelRatingText`, `flaggedRepsText` now live in `history_screen.dart`.
- Content stop screens and the placeholder banner moved to `lib/features/home/content_screens.dart`. At accessibility text sizes the banner scrolls with the page.
- Shared widgets changed: `BodyPartCard` keeps its expanded state in `PageStorage` (give it a `PageStorageKey`); `ExerciseCard` hides its decorative arrow at accessibility text sizes.
- The demonstration slot (M12) is a comment in `exercise_screen.dart` between the setup steps and the learn note; nothing is drawn there yet.
- Home says so when the database could not be opened (`StoredAtStart.notSaved`); `main.dart` no longer reads the old programme or session.
- Back on the coaching summary does what Done does (O2 timing PR, developer's decision 28 Nov: save, don't ask), and the iOS edge swipe is off there. Coaching saves nothing in M8, so **M9** must keep that: Back on a summary saves the set as Done would.

**Built in PR 2 (notes for M9 to M12).**
- `UserDataStore` is `exerciseHistory` plus `deleteAll`; the repository methods stay on `ExerciseHistoryRepository` (`exerciseHistoryRepositoryProvider`). There is no programme or session storage left in the app.
- Schema 8 (`SqliteUserDataStore.schemaVersion`): migration 8 drops the old tables; `SqliteUserDataStore.tables` lists the exercise tables only. A new table needs a migration 9 and an entry in `tables` (the schema test compares them).
- `storedAtStartProvider` is a plain `Provider<StoredAtStart>` (only `notSaved`); delete-all no longer touches it.
- `coach_core` still has `SavedProgramme`, `SessionRecord` and `sessionSetsToOffer`/`sessionAnswerOffer`, unused by the app; they stay while the rule engine does (D43(c)). *Later: all removed, D47.*
- Device: `flutter install` uninstalls first and deletes the app's data; to check an upgrade on the iPhone, install over the old build (`docs/progress.md`, known issues).

---

## M9 Coaching run: sets, rest, set summary, saving

**Needs.** M8.

**Why.** Developer's choices 3 Dec: at 2 sets, a rest countdown then set 2, both saved as one History entry; the set summary shows a rep row of form cues (D44, 4 Dec); "How did that feel?" per exercise.

**Read first.** `lib/features/coaching/coaching_screen.dart` (steps, `_SummaryStep`, `_OtherSideStep`), `coaching_controller.dart`, `lib/features/programme/programme_run.dart` (deleted in M8; read it with `git show 89dcaeb^:lib/features/programme/programme_run.dart`) (how sets were saved, D29 other side), `test/app/coaching_flow_test.dart`, `test/support/coaching_fakes.dart`.

**Do.**
1. The coaching route takes the exercise id, reads name, reps or hold time and `perSide` from the catalogue, and the number of sets from the exercise's `SetLevel` (M3, M6).
2. **Run:** set 1 (with the D29 other-side step for the split squat, unchanged) → set summary → if 2 sets: a rest countdown using `timing.restSecondsBetweenSets` from `programme_rules.json` (30 s today), then the live step again for set 2 (framing check runs again) → final summary. Whether the rest screen has a "Start now" button and whether the camera stays on during rest: **ask the developer** before building.
3. **Set summary** after each set: reps or hold time; the **rep row** (D44): one marker per rep, in order, showing whether that rep had a form cue (colour is not the only difference: also a symbol or label, for colour-blind users), then a total line such as "8 of 10 reps without a form cue" and the cued reps with their `historyLabels` (e.g. "6, 7: Elbows uneven"). Wording is "without a form cue", never good or bad (copy guard, no grading). It uses the rep count and each rep's flagged rules; no new per-rep value. Hold exercises show hold time only. **Known limitation:** the wall slide cannot detect half reps (`partial_range` is disabled), so a half rep shows as having no form cue; say so in the PR and the report. Then the cue list as now. After the **last** set only: "How did that feel?" (Too easy, About right, Too hard) and the pain note (stop and see a professional if an exercise caused pain; existing wording, D30).
4. **Saving:** the entry starts when coaching starts, each set is added when it ends (a per-side set when its coached side ends, the other side when reported, as D29 does now), the entry is finished when the user leaves the final summary, and the rating is stored when given. Saving failures show a message and never lose the on-screen result, as now.
5. After the final summary, return to the exercise screen (or home: **ask the developer**).

**From M3 (#41).**
- **Offer timing:** the set offer (D30) may only use a stored, finished, rated entry: `setsToOffer` ignores id 0 and unfinished entries, and `answerOffer` throws on id 0. So the offer belongs to the **next** run of the exercise (exercise screen or run start), not the final summary of the run being rated.
- **Rating:** the rating may be stored before the entry is finished.
- **Starting the entry:** see M6 "From M3" on starting an entry before its first set exists.

**Do not.** Change the coaching engine, cues, rep counting, voice timing or D38 behaviour.

**Tests.** Widget tests with the existing fakes: 1-set run saves one entry with one set; 2-set run shows rest then set 2 and saves one entry with two sets; split squat Done and Skip still recorded as now; rating stored; pain note shown; rep row shows one marker per rep, cued reps marked and listed with their labels, and the total line; a failed save keeps the summary. Accessibility checks on the summary and rest screens.

**From M6 (#47).** Storage is `ref.watch(exerciseHistoryRepositoryProvider)` (`ExerciseHistoryRepository`):
- Call `startEntry(firstSet)` when the first set ends (for the split squat, when the left side ends, as now); it returns the entry id. The entry's start time is that set's `startedAt`. Nothing is stored before then, so a run left during the first set leaves no entry (developer's decision).
- The second set: `addSet(entryId, set)`. It throws on a finished entry, a third set or another exercise's set.
- Done or Skip on the right side: `addOtherSide(entryId, side)` on the last set; also allowed after `finishEntry`. **As built in M9:** only Done is stored; Skip stores nothing, as before M9 (developer's decision, 6 Dec). **Changed in M10:** Skip is stored too (`done: false`, developer's decision, 6 Dec).
- End of the run: `finishEntry(entryId, at)`, once only (a second call throws). Rating: `rateEntry(entryId, rating)`, before or after finishing.
- Offer: `setsToOffer(exerciseId:, level: await setLevel(id), lastEntry: await latestFinishedEntry(id))`; after the answer, `saveSetLevel(id, answerOffer(..., entryId:))`.
- Do not keep an entry id across delete-all: SQLite reuses ids after it.

**Done when.** `flutter test` passes. Requirements: FC-7 (summary), RE-6 (per exercise), HE-1 (entries) updated.

**Device check (developer).** A full 1-set and 2-set run of each exercise on the iPhone; the rest countdown; the rep row matches the reps done and the cues heard; History shows one entry per run.

**Built (M9, #52, merged 6 Dec; checked on the iPhone 6 Dec).**
- Developer's decisions (6 Dec): the rest has a Start now button; the camera is off during the rest (each set has its own `CoachingScreen`, controller and camera source; `CoachingArgs.setNumber`, and a set after the first skips the setup step and starts the camera at once); after the final summary the app returns to the exercise screen; Skip on the right side stores nothing; the live-screen widgets (`LiveTopBar`, `RepCounter`, `CueBanner`) moved to M11.
- Files: `lib/features/coaching/coaching_run.dart` (run state and saving queue), `coaching_run_screen.dart` (`CoachingRunScreen`, `RestStep`), the set summary in `coaching_screen.dart`, `RepRow` in `coach_core` (`lib/coaching/rep_row.dart`), shared `RepRowView` and `RestTimer` in `lib/app/widgets/`. Test driver for whole runs: `test/support/coaching_run_driver.dart`.
- Found while building: a quick second tap on "Rest before set 2" landed on Start now (same place), so Start now ignores taps for `RestStep.tapGuard` (0.6 s); the rest counts one-second ticks, so it waits while the app is suspended; set 1's start time is when its screen opened (includes the privacy and setup steps), as in the old flow; an unexpected error while saving is reported and never keeps the user on the final summary; `exerciseEntriesProvider` is invalidated after every save.
- Known limitation: a wall slide half rep shows as having no form cue (`partial_range` disabled, D44).

---

## M10 History screen

**Needs.** M9.

**Why.** Developer's choice 3 Dec: History grouped by exercise, each with a small chart of clean reps out of total over its past entries, then the list of entries.

**Read first.** `lib/features/history/history_screen.dart`, `history_providers.dart`.

**Do.**
1. One section per exercise that has entries, in home-catalogue order. Each section: a small chart of clean reps out of total reps per entry over time (oldest to newest, last N entries; choose N and say why), then the entries newest first: date, sets done, reps per set, how it felt, cues given, right side done or skipped for the split squat.
2. Keep "Delete all my data" (HE-3) and the empty and error states. About moves to the home app bar (M8); remove its link here unless the developer wants both.
3. The chart's wording describes form only ("8 of 10 reps without a form cue"), never posture or improvement claims.

**Tests.** Widget tests: empty state; one exercise with several entries shows the chart and list in order; two exercises in catalogue order; delete all empties it. Accessibility: the chart has a text alternative for screen readers.

**From M6 (#47).** Read entries from `exerciseEntriesProvider` (newest first by start time). It includes **unfinished** entries (`finishedAt` null: the app closed or the user left after at least one set); decide with the developer whether History shows them and how. Delete-all already invalidates this provider, but no test covers that yet: add one in the rewritten history flow test.

**From M9 (#52).**
- **Skipped and unanswered right sides look the same.** Skip stores nothing (developer's decision, 6 Dec), so a split squat set whose `selfReported` is null was either skipped or never answered (the app closed first); today's `completedSetText` shows both as "not recorded". Do item 1 asks for "done or skipped": ask the developer whether "not recorded" is enough or Skip should be stored after all (`addOtherSide` with `done: false` is allowed; it would be a change in `coaching_run.dart`, `otherSide`).
- **Unfinished entries** come from a run left during the rest or set 2 (a run left during set 1 stores nothing), or the app closing before the final summary is left. The entry then holds the sets done so far.
- **Rep row:** reuse `RepRowView` (`lib/app/widgets/rep_row.dart`, built with the History size in mind; markers differ by shape, one screen-reader label for the row) and the wording helpers `repRowTotalText` and `cuedRepsText`; build rows with `RepRow.of(set.reps, (ruleId) => table.historyLabelFor(exerciseId, ruleId))`.
- `exerciseEntriesProvider` is invalidated after every save during a run and when the run is left, so History is current without a restart.

**Done when.** `flutter test` passes; `test/app/history_flow_test.dart` rewritten for entries.

**Built (M10).**
- Developer's decisions (6 Dec): unfinished entries are listed with "Ended before the end of the run" and counted in the chart (their reps were done); Skip on the split squat right side is now stored (`addOtherSide` with `done: false` in `coaching_run.dart`), so History shows done, skipped or not recorded (never answered); the chart shows the last 10 entries (ten bars fit a 320 pt screen; about two weeks of near-daily runs); About is linked from home only.
- Files: `historySections` and `HistoryChartPoint` in `coach_core` (`lib/history/history_sections.dart`), `HistoryChart` in `lib/app/widgets/history_chart.dart`, the screen in `lib/features/history/history_screen.dart`.
- Found while building: the chart's scale label reads "N reps" (a bare number did not say what it counts); an entry with no reps reads "no reps counted" in the chart text, never "0 of 0"; the history helper for the right side is `historyOtherSideText`, because `coaching_screen.dart` already has a public `otherSideText` and a file importing both would not compile; `setText` no longer adds "with a form cue" (the rep row shows cues); the empty, error and loading states sit in one scrolling page so "Delete all my data" stays reachable at 3x text.
- Back on the other-side step counts as Skip (unchanged since D29), so since M10 it is stored as `done: false` too.
- No device check: VoiceOver checks were dropped from the project (developer, 6 Dec).
- Also decided (developer, 6 Dec): an exercise with entries but no longer in the home catalogue gets a section after the catalogue ones, by its newest entry, so no run is hidden; unfinished bars look the same as finished ones in the chart, and the text alternative and the entry card say the run ended early.

---

## M11 Coaching extras: privacy mode, target overlay, upside-down prompt

**Needs.** M4, M9. (M1 for the upside-down state.)

**Read first.** `lib/features/coaching/coaching_screen.dart` (`_LiveStep`), `lib/features/coaching/pose_spike/skeleton_painter.dart` (mirroring for display), `lib/platform/pose/live_pose_source.dart` (`buildPreview`, line 255), `camera_privacy_note.dart`.

**Do.**
1. **Privacy mode** (D42, D43(h)): a toggle in the live step's top area (chip or icon button with a text label, for example "Skeleton only"). On: a solid dark cover (`Color(0xFF121212)`) between the camera preview and the skeleton overlay, so only the skeleton shows; off: the preview as now. Off by default; the choice is read from and saved to the settings repository (M6). The camera and pose detection run the same either way. Any text describing it says it hides the camera picture on screen; it must not claim extra data protection.
2. **Target overlay:** draw `targetGuide` (M4) on top of the skeleton with the same display transform as `SkeletonPainter` (front camera mirrored): a horizontal line for the wall slide, an arc at the knee for the split squat; a clear change (colour plus thickness or a tick) when reached. Not drawn when `null`.
3. **Upside-down prompt:** when framing reports upside down (M1), show and speak "Turn the phone so the camera is at the top." using the existing framing-prompt timing (`CoachingUi.promptAfter`, `promptEvery`).

**From M4.** Call `targetGuide(exercise, context, frame)` with the same smoothed frame and `MeasureContext` the live coach measures on, so `reached` agrees with whether the rep gets the depth cue. Guide coordinates are un-mirrored image pixels: apply `SkeletonPainter`'s display transform (front camera mirrored). `TargetLine` is not clipped to the image; it can run past an edge (e.g. a wall slide line above the top of the picture when the user stands close), so clip it in the painter. `TargetArc` gives `vertex`, `from` (hip) and `to` (ankle); draw the target angle from the thigh side. `null` means draw nothing this frame. Only depth rules move the target (M4 "Decided").

**From M1.** `FramingCheck.upsideDown` exists, but `CoachingController._onFrame` maps framing to `FramingProblem` from `wrongSide` and `missing` only, so an upside-down phone shows "Hold still, starting…" today. Add an upside-down problem there (it has every required joint, so it must be checked before the `none` case). Coaching pauses at once on upside down mid-set, so the prompt should also show while paused. Add the prompt check to the two tests in `coaching_screen_test.dart` group "upside-down phone (PP-2, M1)".

**Tests.** Widget tests: toggle shows and hides the cover and persists across a new coaching run; the overlay painter receives the guide (painter unit test with a fake canvas or golden, your choice, say which); the upside-down prompt appears from a fake pose source.

**From M6 (#47).** The privacy-mode choice is stored: `SettingsRepository.loadPrivacyMode()` / `savePrivacyMode(bool)` (key `coaching.privacyMode`), off by default, reset by delete-all. There is no provider for it yet; add one here.

**From M9 (#52).**
- **Live widgets moved here** (developer's decision, 6 Dec): `LiveTopBar` (Stop and the privacy toggle), `RepCounter` and `CueBanner` from `docs/visual-design-spec.md` sections 4 and 5 were not built in M9; the live step's layout is still the pre-M9 one (`_LiveStep`, `_Panel`, `_Banner` in `coaching_screen.dart`). Building them here fits, since this module reworks the live step anyway; confirm with the developer whether in this PR or a second one.
- **Large text:** the setup step overflows on a small phone at text scale 2 and 3 (its `Column` in `coaching_screen.dart`, seen while writing M9's tests), and the live step was never checked. `test/app/coaching_run_accessibility_test.dart` reaches each M9 screen at normal size first to step around this; add the setup and live steps to it once fixed.
- **One screen per set:** `CoachingRunScreen` shows a new `CoachingScreen` (new controller and camera source) for each set, and set 2 starts in the live step without setup. The privacy toggle, overlay and upside-down prompt must work in set 2 too, and the privacy choice must carry from set 1 to set 2 (read it from the provider, not per-screen state).
- **Tests:** `test/support/coaching_run_driver.dart` drives a whole run through the app (open, start, play the recorded wall slide take, rest, set 2).

**Done when.** `flutter test` passes; the NF-4 guard still passes.

**From M10 (#53).**
- **Shared checkout.** On 6 Dec the M11 session switched the main checkout to `m11-coaching-extras` while M10's uncommitted files were in it; M10 moved its work to its own worktree and removed its files from the checkout, leaving M11's `coaching_controller.dart` alone. Tests run in the checkout during that window may have failed on M10's files (e.g. History tests). Rebase on `main` (M10 merged as `e016072`) before testing again.
- **`coaching_run.dart` changed:** `otherSide` now stores Skip (`done: false`); `coaching_flow_test.dart` expects it in two tests. Keep that if M11 touches the run.
- **Accessibility:** History is in `test/app/accessibility_test.dart` (with data); the coaching setup and live steps are the only screens left without large-text checks.

**Built in PR 1 (#54, merged as `cb92f09`, 6 Dec; checked on the iPhone 6 Dec). Notes for PR 2.**
- **Split** (developer's decision, 6 Dec): PR 1 built privacy mode, the target overlay, the upside-down prompt and the setup step at large text. **PR 2** builds `LiveTopBar` (Stop and the privacy toggle), `RepCounter` and `CueBanner` (visual design spec sections 4 and 5), and makes the live step usable at text scale 2 and 3 on a small phone. Item 3's "show" today uses the old white prompt card (`_Banner` with `_framingText`); PR 2 moves framing, paused and upside-down prompts into `CueBanner`.
- **Other developer's decisions (6 Dec):** the toggle is a labelled chip ("Skeleton only"), not a switch; the skeleton keeps its orange and light-blue side colours for now (the B3 restyle to a white skeleton with teal landmarks, and the FC-4 ring colour that goes with it, is still open: ask before doing it in PR 2); if the stored privacy choice cannot be read, the cover shows (as it does while loading).
- **Files:** `lib/features/coaching/privacy_mode.dart` (`privacyModeProvider`, a non-autoDispose `AsyncNotifier`, so the choice holds across sets and runs; `privacyCoverShown`; the `PrivacyToggle` widget, which `LiveTopBar` should reuse); `lib/features/coaching/target_guide_painter.dart` (`TargetGuidePainter`); `CoachingController.targetOverlay` (a `ValueNotifier<TargetGuide?>`, set only for frames the session measured, so the guide shows in the coaching stage only and is cleared on pause, interrupt and finish); `FramingProblem.upsideDown` (checked before wrong side and missing joints) with its text in `framingPrompt`; `toPreviewXY` beside `toPreview` in `skeleton_painter.dart`; delete-all invalidates `privacyModeProvider`.
- **Live step layout today:** a `Stack` keyed `live-overlay` inside `buildPreview`: the cover (`privacy-cover`, `camera` colour), then `SkeletonPainter`, then `TargetGuidePainter` (`target-guide`). The toggle sits right-aligned above the name and count panels. Keep the layer order in PR 2 (a test checks it).
- **Overlay display choices (not thresholds):** arc radius 0.45 of the on-screen thigh (`arcRadiusShare`), target ray 1.3 times the radius (`rayShare`), tick 18 px (`tickSize`); above 150° on screen (`nearlyStraightDegrees`) the arc's side comes from the near side and the mirroring, since jitter near a straight knee flipped it (fyp-reviewer). That rule assumes a person with the left side to the camera faces image left; confirmed on the iPhone.
- **Toggle styling:** off is an opaque `camera` fill with `onCamera` text and outline (opaque so it stays readable over a bright picture; the old 54 % panels are not); on is an `overlayLine` fill with `camera` text (new contrast pair `camera/overlayLine` in `tokens.dart`). Semantics: toggled state, label "Skeleton only", hint "Hides the camera picture on screen".
- **Tests PR 2 will meet:** `coaching_screen_test.dart` groups "privacy mode" and "target overlay" find the toggle by the text "Skeleton only" and use the keys above; the "upside-down phone" tests expect the prompt text exactly, also after "Paused. "; `privacy_mode_test.dart`, `privacy_mode_flow_test.dart` (set 1 → set 2 → next run, delete-all; `CoachingRunDriver.openExercise` takes `settings`), `target_guide_painter_test.dart` (recording fake canvas). The setup step is in `coaching_run_accessibility_test.dart`; the live step is the one screen left without large-text checks, and the tests there still reach later screens at normal size first because of it.
- **Lesson:** work in a worktree of your own. PR 1 created its branch in the shared checkout while M10 was using it (see "From M10").

**Built in PR 2 (#55, merged as `5bfcac3`, 6 Dec; checked on the iPhone 6 Dec). Notes for the next modules.**
- **Widgets:** `LiveTopBar` (`lib/features/coaching/live_top_bar.dart`: Stop pill keyed `live-stop`, text "Stop", same action as the old Finish, plus `PrivacyToggle`; a `Wrap`, so they go onto two rows when they do not fit); `RepCounterView` (`lib/app/widgets/rep_counter.dart`; the spec's `RepCounter`, renamed because `coach_core` has a `RepCounter`): `.reps` and `.hold` constructors, count Space Grotesk 56 pt not scaled with text, ring keyed `rep-counter` / `rep-counter-ring`, "of 10" (`rep-counter-sub`) inside the ring or under it when the ring would be wider than the screen less 48 pt; one screen-reader label ("4 of 10 reps"), a live region for reps only; `CueBanner` (`lib/app/widgets/cue_banner.dart`; `CueBannerKind.formCue` amber speaker dot, `.prompt` near-black info dot; also renamed from `CueKind` for the same clash); not a live region, since every cue and prompt is spoken.
- **Live step layout** (`_LiveStep`): top bar; then a `CustomScrollView` (`live-body`) with a screen-reader-only heading (exercise name), the framing prompt (`framing-prompt`) and the form cue (`form-cue`) as `CueBanner`s, a spacer and the opaque caption (phase `phase`, set line `live-set`: "Left side · Set 1 of 2", fps outside release builds); then the rep ring, pinned at the bottom (developer's decision, 6 Dec, after fyp-reviewer found a long cue could push it off screen at 3x text). Above about 1.4x text the top bar moves into the scroll view (`actionsScrollWithContent`). The overlay `Stack` (`live-overlay`: cover, skeleton, target guide) is unchanged. The count `Text` is still keyed `count`.
- **Skeleton:** `CoachColors.skeleton` is the B3 look (white bones, teal landmark rings on a `camera` fill, FC-4 ring amber `cueMarker` at 18 px against 6 px landmarks; developer's decision, 6 Dec). `SkeletonPalette` gained optional `landmark` and `landmarkFill`; `DevPalette.skeleton` keeps the side colours for the pose spike and recording mode. **For M12:** the B3 coaching palette is white and meant for the dark camera screen; the canvas draws the demonstration figure in ink on a white frame. Pass M12's own palette to `SkeletonPainter` (or ask the developer which look the figure takes) rather than `CoachColors.skeleton`. *Answered in M12 (developer, 6 Dec): the dark `camera` frame with `CoachColors.skeleton`, so the figure looks like the live skeleton; the canvas's white frame and ink figure were not taken.*
- **Tests:** `test/app/widgets/live_widgets_test.dart`, skeleton palette tests in `skeleton_painter_test.dart`, the live step in `coaching_run_accessibility_test.dart` (getting ready; a form cue in set 1 of 2; scale 1 to 3; count wholly on screen at both ends of the scroll). Every coaching screen now has large-text checks. The tests still reach each screen at normal size and then grow the text, because the home and exercise-screen helpers tap at normal size.
- **Bold Text:** the ring's size accounts for iOS Bold Text; untestable in widget tests (the test font is as wide in bold); checked on the iPhone.
- **Lesson:** `flutter install` uninstalls the app first, which wipes its data; use `flutter run --release` (as for PR 1) to keep it.
- **Test font (for M12 and any UI module):** `flutter test` draws every glyph as a square as wide as its font size, so text is far wider than on the phone and bold is no wider than regular. Width-dependent checks cannot fail or pass meaningfully in widget tests: PR 2 dropped a "Stop and the toggle on one row at normal size" check, and Bold Text sizing has no test. Leave those to the iPhone check; test structure (wraps without overflow, nothing clipped, reachable) instead.
- **No `LayoutBuilder` under the live step's scroll area:** it is a `SliverFillRemaining(hasScrollBody: false)`, which sizes its child from intrinsic heights, and `LayoutBuilder` has none (assertion). `RepCounterView` therefore takes its room from `MediaQuery.sizeOf(context).width` less 48 pt (`2 * Spacing.xl`); if the live step's padding changes, check that value.
- **Painter tests:** compare colours as `toARGB32()` (or RGB with alpha masked off), not `Color ==`: `Paint.color` rounds to 8 bits per channel and float `Color` equality then fails on the same colour (`skeleton_painter_test.dart`, `_rgb`).
- **Design canvas is readable from a session:** the B3 mockups are the claude.ai artifact "Posture Coach visual design directions" (slug `229ed05b-d92b-4588-81b5-e6ffb779ef63`); the B3 screens are `project/DayClean.dc.html` (read with the artifacts `read_file` tool). PR 2 took the live layout from it; M12's demonstration frame (white frame, ink figure, "Demonstration" chip top left, pause button bottom right) is drawn there too.
- **Not done, on purpose or left:** holds are never announced to a screen reader, not even on reaching the target (the count would announce every second); both v1 exercises count reps, so decide if a hold exercise is added. `CueBanner` keeps two literal display values (vertical padding 14, icon 18) rather than tokens (fyp-reviewer suggestion, cosmetic). The rep count is a live region while the app also speaks the counts, so with VoiceOver on a count may be heard twice; VoiceOver checks are out of the FYP (6 Dec), so not tested.

**Device check (developer).** Privacy mode on the iPhone: picture hidden, skeleton and overlay still track; overlay line and arc sit where expected on both exercises; upside-down prompt shows and is spoken; frame rate not visibly worse (NF-1).

---

## M12 Demonstration player

**Needs.** M5, M8.

**Do.** On the exercise screen, play the exercise's clip (M5) as a looping stick figure, drawn with the same skeleton style as coaching, mirrored like the live preview for front-camera exercises so it matches what the user will see. Title it "Demonstration". A pause control, and the animation respects the system's reduce-motion setting (show a still frame). Register `assets/demos/` in `pubspec.yaml`.

**Tests.** Widget test that the player loads the clip, loops, and shows a still frame with reduced motion; missing clip shows nothing and does not block Start.

**Done when.** `flutter test` passes. **Device check:** both demonstrations play smoothly on the iPhone and match the exercise.

**Built (#56, merged as `3ee8575`, 6–7 Dec; checked on the iPhone 7 Dec).**
- **Developer's choices (6 Dec):** crop the frame to the figure (box round every point of the whole clip, widened by `demonstrationMarginShare` = 0.06 of its longer side; the figure is at most `demonstrationMaxFigureHeight` = 300 pt tall; both display choices); with reduced motion a still at half the clip's length (`middleFrameIndex`; the padding is equal on both sides, so it is about halfway through the rep: the wall slide's top, one frame before the split squat's bottom) and a Play button the user may still press; the dark `camera` frame with the coaching `CoachColors.skeleton` figure (not the canvas's white frame and ink figure, so it looks like the live skeleton; answers M11 PR 2's "For M12" note); the "Demonstration" title plus the caption "A stick figure from one recorded rep." (screen reader: "Stick figure of one rep of <name>, playing/paused").
- **Files:** `coach_core` `lib/demo/demonstration_playback.dart` (`DemonstrationPlayback`: `frameIndexAt`, `loopLength`, `frameInterval`, `middleFrameIndex`, `croppedToFigure`); `lib/features/exercise/demonstration.dart` (`demonstrationProvider`, `demonstrationPath`); `lib/features/exercise/demonstration_player.dart` (`DemonstrationPlayer`, named so because `coach_core` already has `DemonstrationFrame`; in `lib/features/`, not `lib/app/widgets/`, since it uses the coaching `SkeletonPainter`).
- **Playback:** a `Ticker` (stops by itself when the route is covered); frames are held, never interpolated; the last frame is held one average frame interval before the loop restarts. Mirrored always, since coaching uses the front camera only (D14).
- **No clip:** a missing, unreadable or malformed clip, or one naming another exercise, gives `null` (logged with `debugPrint`) and the screen shows nothing there. The provider catches everything, `Error`s included, on purpose: the bundle reports a missing asset as a `FlutterError`, and the test asset reader as a `StateError` (fyp-reviewer suggested narrowing it; kept for that reason). The cost: a programming error in `croppedToFigure` would also only hide the player, so the shipped-clip widget tests are what catch it.
- **Reduced motion and the user's tap:** reduced motion decides only until the user taps Play or Pause; after a tap, their choice holds for as long as that exercise screen is open, whatever the system setting does later (a new exercise screen starts from the setting again). Raised by fyp-reviewer; **kept as built (developer's decision, 7 Dec)**.
- **Halfway still:** `middleFrameIndex` is a time (half the clip), not a measured turning point. On the shipped clips it lands on the wall slide's highest wrist (index 20 of 42) and one frame before the split squat's lowest hip (index 25 of 52). A regenerated clip with uneven padding (rep near the start or end of a take) could put it off the turning point; check the still if a clip changes.
- **Tests:** `pumpApp(demonstrations: false)` by default (developer's decision, 6 Dec): the loop never lets `pumpAndSettle` settle. So the flow, router and accessibility tests never draw the player; only `test/features/exercise/demonstration_player_test.dart` does. A test that turns it on routes to the exercise screen (`routerOf(container).push(...)`) and pumps by time, because `tapKey`, `tapText` and `openExerciseFromHome` call `pumpAndSettle`. Those helpers work again once the player is paused or reduced motion is on (no ticker). A test that overrides `demonstrationProvider` itself must pass `demonstrations: true`, or the two overrides clash.

**Test findings from M12 (for any UI module).**
- **`rootBundle` cache across tests:** without `rootBundle.clear()` at the start of each test, the second and later tests in a file that open coaching timed out in `pumpAndSettle` (the first passed). The bundle caches asset loads as futures, and a future started on an earlier test's fake clock never completes in the next. `app_flow_test.dart` clears it for the same reason. Clear it in any test that opens a screen loading bundle assets after another test did.
- **Opening coaching without camera or speech fakes:** pump with `OnboardingRecord(disclaimerAccepted: true)` (privacy not yet acknowledged). Start then opens coaching on its camera-privacy note (ON-3), so no camera, ML Kit or TTS runs. With `completedOnboarding` the coaching screen starts the camera and TTS, and the test fails with `MissingPluginException` (flutter_tts) unless the coaching fakes are overridden (`test/support/coaching_run_driver.dart`).
- **Default test view is 800 × 600:** a tap on a widget below the fold misses (a hit-test warning only) and can land on something else: here it probably hit the pinned Start and opened coaching (a flutter_tts error followed). Use `useScreen(tester, tallScreen)` or `ensureVisible` before tapping.
- **Tap-target guards cannot be failed by shrinking an `IconButton`:** with `constraints: BoxConstraints()`, no padding and a 16 px icon, the iOS and Android tap-target guidelines still passed, because Material pads the hit area to 48 pt on mobile (`materialTapTargetSize.padded`), so the real target never shrank. To plant a tap-target violation, change the hit area (for example a small `GestureDetector`), not the visual.
- **Semantics inside a `ListView` item merge:** the player's title, figure label and caption first merged into one node, and the title's header flag applied to all of it. Give each part `Semantics(container: true)`, as `_SectionHeading` does. `containsSemantics` is deprecated in this Flutter; use `isSemantics`.

---

## M13 Right-leg split squat coachability test (spike)

**On hold (developer's decision, 7 Dec).** Not started; the right side of the split squat stays self-reported (D29).

**Needs.** The developer's time on the iPhone (about 30 minutes). Independent of the other modules.

**Why.** D43(k): coach the right leg only if the existing logic works with the right side nearest the camera.

**Do.**
1. Write a recording script like `assets/recording_scripts/split_squat_side_v2.json` for the right side near and right foot forward, and add it to the recording mode (D10).
2. The developer records takes (suggest the same structure as the left-side v2 takes: normal and partial-depth reps). Commit them as fixtures with notes.
3. Run the existing rep levels and `partial_depth` cue on them with `nearSide` right (no threshold changes). Report rep counts against the script and cue catches and false cues, as in `docs/evaluation/o3-split-squat.md`.
4. Write the result to `docs/evaluation/` and stop. **The developer decides** whether right-leg coaching is built; if yes, that is a new module.

**Done when.** The result document is merged with counts and cue figures, and the decision is recorded in `docs/requirements.md`.

---

## M14 Split squat leg-swap repair and re-evaluation

**Needs.** PR #46 merged (the swap analysis, `tool/leg_swaps.dart` and the note below). Independent of M6 to M12: it touches `coach_core` coaching and the split squat evaluation only.

**Why.** ML Kit sometimes swaps the left and right leg labels in the split squat side view. The side-view plausibility check does not catch it. On the recordings it changed no setting and no result on the obvious takes, but on held-out take 6 it hid 2 real reps. The developer chose to repair swaps in code (option 2, 4 Dec). Background and figures: `docs/evaluation/split-squat-leg-swaps.md`, especially "A repair that could run live".

**Read first** (paths under `packages/coach_core/` unless they start with `docs/` or `assets/`). `docs/evaluation/split-squat-leg-swaps.md`; `tool/leg_swaps.dart` (`_stanceSwaps` and `_swapLegs` are the tested prototype; the "stance" copy is the rule built here); `lib/coaching/coaching_session.dart` (`addFrame`); `lib/coaching/live_coach.dart` (`addFrame`, which runs `FramingCheck` on the raw frame before the session); `lib/coaching/plausibility.dart`; `SetupGuide.leadingFoot` and `leadingFootFor` in `lib/coaching/exercise.dart`; `test/fixtures/recorded_split_squat_28nov_test.dart`; `test/coaching/coaching_session_test.dart` (the v1 takes and `knownMiscounts`); `test/demo/make_demonstration_test.dart` and `test/demo/demonstration_ranking_test.dart` (the tracking check); `docs/evaluation/o3-split-squat.md`; `assets/exercises/split_squat.json` (`source` strings).

**Do.**
1. **The repair, in `coach_core`** (pure Dart). A function that takes one raw `PoseFrame`, the near side and the leading foot, and returns the frame with the legs swapped back when they are swapped, else the same frame. The rule (the "stance" rule in the note), per frame, using no earlier or later frames:
   - Facing direction: the sum over both feet of toe x minus heel x (`footIndex` minus `heel`, each foot only when both landmarks pass the session's minimum likelihood). Using both feet makes it independent of the labels.
   - The leading ankle (from `leadingFootFor(nearSide)`; for the split squat that is the near side) should be ahead of the other ankle along the facing direction. If it is behind, swap left and right for hip, knee, ankle, heel and foot index (hips included; the note's "lower legs only" copy was worse).
   - If the facing sum is 0, the ankles are at the same x, or either ankle is not measurable, leave the frame alone (the prototype swaps only when the ankle order is strictly the wrong way).
   - A repaired frame is never swapped again, so the function is safe to apply more than once.
   - Upper body, face and arms are never touched.
2. **Where it runs.** On the raw frame **before** the plausibility check and the smoother, and only when the exercise's setup has a `leadingFoot` (so the wall slide, a front view, is unchanged). This is where the prototype ran it. Everything downstream (rep counter, form rules, `ruleStatistics`, `makeDemonstration`) then sees repaired frames. The platform adapter stays as it is.
   - **The framing check must see the same repaired frame.** `LiveCoach.addFrame` runs `FramingCheck` (which calls `isPlausibleSideView`) on the raw frame before `session.addFrame`. The plausibility check uses shoulder and hip depth, and the repair swaps the hips, so the two could disagree about one frame (on take 5 the repair makes the first frame implausible). Repair once in `LiveCoach.addFrame` and pass the repaired frame to both, or repair in both places (safe, see above); report on the recorded takes whether framing pauses change. The prototype ran `CoachingSession` only, so this is untested.
3. **No minimum size, for now.** The prototype decides from signs alone and matched on all recordings. Do not add a minimum foot length or ankle gap; leave `// TODO(threshold): source needed` where one would go (feet close together, stepping into position), and list it in the PR. Any value needs the developer's data first (CLAUDE.md).
4. **Settings unchanged.** Rep levels 129 and 125, minimum excursion **30°** (developer's decision, 4 Dec, kept although the midpoint rule now gives 30.7°; see the note), `partial_depth` threshold 110. Do not re-tune anything.
5. **Update the `source` strings in `assets/exercises/split_squat.json`, values unchanged.** They cite figures that were partly swap noise: `minExcursion` (smallest real rep 36.1°, midpoint 30; now 38.4° and 30.7°, kept at 30 by the developer's decision of 4 Dec), `topLevel` (take 5's 131.7° bounce, a swap artifact), `partial_depth` (good reps 75.0 to 92.2; now 76.4 to 92.2). Say what changed and point to `docs/evaluation/split-squat-leg-swaps.md`.
6. **Keep the old figures reproducible.** Before merging, tag the last `main` commit without the repair `split-squat-pre-repair` (as M0 tagged the posture code), and say in `tool/evaluate.dart`'s and `tool/leg_swaps.dart`'s header comments that the 28 Nov O3 figures and the swap note's "original" column come from that tag: with the repair in `CoachingSession`, the tools' "original" runs are repaired too.
7. **Re-evaluation, as a new result** (D26). Write `docs/evaluation/o3-split-squat-swap-repair.md`; do not edit the 28 Nov O3 figures. Report, with the repair:
   - FC-6 rep counts on all six 28 Nov takes, both 17 Nov takes and both still takes (expected 0).
   - **Wrong foot forward:** the two 26 Oct `split_squat_side_v1` takes are right side near with the **left** foot forward (the far foot leads; `coaching_session_test.dart` runs them with near side right). Under `leadingFoot: near` the repair will likely relabel most of their frames. Report what they count with and without the repair; this is the only recording of a wrong-foot stance.
   - O3 cue agreement on held-out takes 2 and 4 (`tool/evaluate.dart evaluate`): catch rate, false cues, kappa.
   - **Take 6 is not scored**, even if the app counts 11: with the repair it is expected to count 10 real dips plus the walk to the phone (rep 11 at 17.79 s, 41°), so matching reps to the script by position would be wrong. Report it as not alignable, with the dips found, and check by its rep times and knee angles that this is what happened.
   - O2 frame rate is unaffected (nothing new per frame beyond a few comparisons); say so, no re-run needed.
   - **Not blind:** state that the rule was chosen after its effect on the held-out takes was seen (`split-squat-leg-swaps.md`).
   - Expected from the prototype (check, do not assume): every v2 take's rep count, rep times, flags and per-rep knee angles equal the "stance" copy in `tool/leg_swaps.dart`.

**Tests.**
- Unit tests for the repair on built frames: facing either way (toes pointing left or right in the image), leading foot near and far, near side left and right, swapped and not swapped, hips swapped with the legs, upper body untouched, a missing toe, heel or ankle (no change), facing sum 0 (no change). Show at least one failing on an injected bug in a scratch copy.
- `CoachingSession`: an exercise without `leadingFoot` is unchanged frame for frame on a recorded wall slide take; a split squat take with known swaps (28 Nov take 5) gives rep 5's lowest knee angle as about 80.6° (was 75.0°).
- Recorded-take regressions. Takes 1 to 5: **counts and flags** must not change; rep times move by up to 0.13 s and take 5 rep 5's knee angle moves (75.0° → 80.6°), which is expected. Take 6 changes **on purpose**, and stays a known miscount:
  - `recorded_split_squat_28nov_test.dart`: the `_takes` entry (9 reps, flags 6 to 8) becomes 11 counted with flags 7 to 10; `_tailReps` for take 6 goes from 9 to 11 (rep 11 is the walk to the phone, 17.79 s, 41°); `handReps` stays 10; check the "no implausible frame in its window" test on the new reps; rewrite the doc comment.
  - `coaching_session_test.dart`: `knownMiscounts` keeps take 6, asserted at 11 (10 real dips plus the walk). Do **not** move it to the path that expects the script's 11: the count matches by coincidence.
  - The v1 takes there are skipped with reasons that quote their counts ("counts 10", "counts 8 of 11"); update the reasons to the repaired counts.
  - Name every changed test in the PR. Other tests that pin split squat counts or angles (`cue_evaluation_test`, `statistics_test`, `coaching_session_test`, `live_coach_test`, `form_rule_evaluator_test`, `demonstration_ranking_test`, `make_demonstration_test`, the app's `coaching_screen_test` and `every_rep_corrected_screen_test`, `recorded_still_test`) change only if the repair changes their figures; the PR lists each one that did and why.
- Demonstration clip and tracking check. The clips come from the session's smoothed frames, so the repair can change them.
  - `make_demonstration_test.dart` ("refuses a rep whose clip jumps", take 5 rep 5, left foot index about 18.5 body sizes per second) and `demonstration_ranking_test.dart` (take 5 gives no candidate) use take 5's swap glitches as their failing case. Do **not** relax them. If the repair removes the glitch, keep the tracking check shown failing on another real or a built violation, and ask the developer before changing either test.
  - The M5 test regenerates `assets/demos/split_squat.json` from take 1 rep 1 and compares. If the clip changes, or the ranking no longer picks take 1 rep 1, **stop and ask the developer** before regenerating anything.

**iPhone (developer).** A split squat set with the left side near: reps counted as done; any miscounts or framing pauses noted. Also try stepping into position, standing with feet close, and a few reps with the wrong foot forward, and say whether the counter does anything odd. **Passed (developer, 7 Dec):** nothing odd with the left side near, stepping in or feet close. With the wrong foot forward (left side near, right foot forward) a rep was still counted: the repair relabels the legs, as the evaluation predicts, so History names the wrong side (known limitation).

**Done when.** `dart test`, `flutter analyze` and `flutter test` pass; the new evaluation document is merged; `docs/progress.md` (FC-6, the known-issues row for leg swaps) and the note's Options section say the repair is built; the iPhone check is reported.

**Ask, do not decide.** Changing the rule (for example adding memory between frames, or a minimum size); applying it to any exercise other than the split squat; re-tuning any setting.

---

## Left open on purpose (ask, do not decide)

- ~~"Not sure where to start?" (D43(c)): on hold; no module.~~ Dropped (developer, 7 Dec, D47); the programme rule engine, intake parsing and red-flag content are removed, code at tag `programme-engine-final`.
- ~~M3: whether old programme types stay until M8 or M3 lands with M6's provider changes.~~ Decided: they stay until M8 (M3, #41).
- ~~M6: how to store a started entry before its first set.~~ Decided: stored when its first set ends (M6).
- ~~M6: whether M6 lands alone with failing flow tests or together with M8.~~ Decided: alone and additive; M8 removes the old storage (M6).
- ~~M7: where the home catalogue lives; whether to remove the red-flag questions from `intake_questions.json` now.~~ Decided: `assets/programme/home.json`; red-flag questions stay for now (M7).
- ~~M9: rest screen "Start now" button; camera on or off during rest; where the user lands after the final summary.~~ Decided (developer, 6 Dec): Start now, yes; camera off during the rest; back to the exercise screen. Also: the live-screen widgets (`LiveTopBar`, `RepCounter`, `CueBanner`) move to M11 (M9).
- ~~M10: whether About also stays linked from History.~~ Decided: home only (developer, 6 Dec).
- New requirement IDs for the home and exercise screens.
