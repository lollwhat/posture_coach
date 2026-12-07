# Sprint spec: v0.5 final sprint (D49, D50, D51)

Written 7 Dec 2026. The final sprint runs until **13 Dec 2026**; submission is **16 Dec 2026** (D49). This spec turns the sprint scope agreed with the developer on 7 Dec into modules that sessions can build one at a time, in the style of `docs/implementation-spec-v0.4.md`. It adds three things to Formly:

1. **Levels** in place of the 1-set start and 2-set offer (D51).
2. **External data**: the REHAB24-6 dataset (10 adults, labelled reps) run through MediaPipe Pose offline, to test the existing cues on other people, to measure angle accuracy (O1), and to build new exercises without the developer recording them (D50).
3. **New exercises** tuned and tested on that dataset: squat, arm raise from a W to a V, standing hip abduction, incline push-up with hands on a table.

The developer's supervisor approved using REHAB24-6 (developer, 7 Dec).

**Order.** Modules are listed by what must come before what (the "Needs" column), then by priority. A module starts only when everything in its Needs is merged (or, for setup and gates, done and recorded). Modules in the same row can run at the same time in separate sessions, each in its own worktree.

**Priority.**
- **P0** must ship: without it the sprint has failed. Never cut.
- **P1** should ship.
- **P2** could ship.
- **P3** stretch: first to cut.

**Cut order** if 13 Dec gets close: S14 → S13 → S12 → the weekly count in S4 → S11. S0, S1, S2, S3, S4 (levels), S5, S6, S7, S8 and S16 are never cut (evaluation is never cut, section 11.2 of `requirements.md`).

**If anything here disagrees with the code, stop and ask the developer.** The spec was written from a read of the code at `f3ad72e`.

## Tracking

Status: ⬜ not started · 🟡 in progress · ✅ merged (and checked on the iPhone where the module says so) · ✂️ cut.

| Row | ID | Module | Needs | Pri | Lane | Status |
| --- | --- | --- | --- | --- | --- | --- |
| 0 | S0 | Decisions and pre-registration | – | P0 | docs | ⬜ |
| 0 | S1 | Dataset and Python environment (dev machine only) | – | P0 | data | ⬜ |
| 1 | S2 | Levels in `coach_core` | S0 (D51) | P0 | levels | ⬜ |
| 1 | S3 | Dataset converter | S0, S1 | P0 | data | ⬜ |
| 1 | S9 | App support for more exercises and the dataset credit | S0 | P1 | app | ⬜ |
| 2 | S4 | Levels in storage and the app | S2 | P0 | levels | ⬜ |
| 2 | S5 | `evaluate.dart` for dataset labels | S3 | P0 | data | ⬜ |
| 3 | S6 | Domain-gap check (gate for S10–S13) | S3, S5 | P0 | data | ⬜ |
| 3 | S8 | O1 angle accuracy against motion capture | S3 | P0 | data | ⬜ |
| 4 | S7 | Existing cues and rep levels tested on REHAB24-6 | S5, S6 | P0 | data | ⬜ |
| 4 | S10 | New exercise: squat | S2, S5, S6 (go), S9 | P1 | exercises | ⬜ |
| 5 | S11 | New exercise: arm raise from a W to a V | S10 | P1 | exercises | ⬜ |
| 6 | S12 | New exercise: standing hip abduction | S11 (and S9 part 4 if both sides are coached) | P2 | exercises | ⬜ |
| 7 | S13 | New exercise: incline push-up, hands on a table | S12 | P3 | exercises | ⬜ |
| any | S14 | Tempo cue and minimum rep duration | S0 (its own decision) | P3 | core | ⬜ |
| any | S15 | UI refactor | to be specced after the UI discussion | – | app | ⬜ |
| last | S16 | Close-out: docs, iPhone smoke check, freeze on 13 Dec | everything shipped | P0 | all | ⬜ |

**Lanes** (one session per lane, each in its own worktree; two sessions never edit the same files):
- **levels:** S2 → S4.
- **data:** S1 → S3 → S5 → S6, S8 → S7. Most of this lane is offline analysis plus `packages/coach_core/tool/`.
- **app:** S9, then S15 when specced.
- **exercises:** S10 → S11 → S12 → S13, one exercise per PR, after the S6 gate says go. S10 to S13 run one after another because they all edit `assets/programme/` and the home catalogue.

## How to hand a module to a session

Paste this, with the module ID:

> Read `CLAUDE.md`, then `docs/sprint-spec-v0.5.md` sections "Rules for every module" and "Module Sx". Implement Module Sx only. Ask me before deciding anything the module leaves open.

## Rules for every module

- Everything in "Rules for every module" of `docs/implementation-spec-v0.4.md` still applies: `CLAUDE.md` workflow (branch → implement → tests → pre-commit hook → `fyp-reviewer` → commit → PR), `Verified:` line, business logic in `coach_core`, no test edited to pass, every new guard or test shown failing on a planted bug, no new package dependency in the app, NF-4, copy guard, device-only behaviour checked by the developer, `docs/progress.md` updated on merge.
- **Dataset handling (D50).** The repository is public.
  - Dataset files (videos, joints, `Segmentation.csv`) and every landmark file derived from them stay in `~/Desktop/fyp-external-data/rehab24-6/`, outside the repository. Never commit them.
  - Commit only: scripts, summary numbers and tables, exercise files, and one demonstration clip per new exercise (a few seconds of stick-figure landmarks, credited in About).
  - Never put dataset video frames or anything that shows a face in the repository or the report. Use plotted landmarks or the app's skeleton instead.
  - Cite Černek, Sedmidubský, Budíková, *REHAB24-6: Physical Therapy Dataset for Analyzing Pose Estimation Methods*, SISAP 2024 (doi 10.1007/978-3-031-75823-2_2; data doi 10.5281/zenodo.13305826), CC BY-NC 4.0, wherever its data is used.
- **MediaPipe is dev tooling.** It runs only in the offline Python script, never in the app. ML Kit stays the app's only ML component (`CLAUDE.md`). No Python step joins CI or the pre-commit hook.
- **Held-out discipline (D26, D50).** Nothing is tuned on held-out subjects. Thresholds and rep levels are written into the exercise file and committed before any held-out subject is run, as with the developer's own takes (`docs/evaluation/analysis-tool.md`).
- **Levels never depend on form (D51, NF-6).** Only the user's own rating and whether the dose was done move a level. No XP, badges, streaks or scores (visual design principle 3).

---

## S0 Decisions and pre-registration

**Priority.** P0. **Needs.** Nothing. **Lane.** docs (straight to `main`, docs-only).

**Why.** D50 and D51 change hard rules and agreed decisions, so they are recorded before code depends on them. The pre-registration fixes the subject split, the candidate measurements and the pass criteria before any held-out data is analysed (the same discipline as D26, D31 and D33).

**Do.**
1. Add to the decision log in `docs/requirements.md` section 0:
   - **D50: REHAB24-6 as a data source.** (a) Held-out test data for the existing cues and rep levels (all 10 subjects held out, since those were tuned on the developer). (b) Tuning and held-out data for new exercises, split by subject as the pre-registration says. (c) Landmarks come from MediaPipe Pose run offline on the dataset videos; mocap joints are used only as the O1 reference. (d) Labels are correct or incorrect per rep, so a cue's "positive" reps are the incorrect ones and its catch rate is a lower bound (some incorrect reps have a different mistake); its false-cue rate on correct reps is reported as it is. (e) The developer spot-checks about 10 flagged reps per exercise against the video. (f) Dataset files and derived landmark streams never enter the repository. Amends D21 and D26 (thresholds from the developer only) and D43(i) (demonstrations from the developer's own rep) for the new exercises; amends D26's two-exercise list.
   - **D51: levels.** Replaces D30's 1-set start and 2-set offer and amends RE-6. Each exercise has a ladder of doses (sets × reps) from `docs/content/dosage-research.md`. A level-up is offered after two finished runs in a row at the current level, each with the full dose done and rated About right or Too easy (ACSM "2-for-2"); a step down is offered after two finished runs in a row rated Too hard. The user accepts or declines. Home shows how many days this week had a finished run, next to ACSM's 2–3 days a week. No XP, badges, streaks or scores; form cues never affect a level.
2. Change the hard rule in `CLAUDE.md` ("No invented clinical thresholds") so a cited public dataset (D50) is an allowed source, and update its "Open decisions" lines on the final exercise list and thresholds. **Developer approval** of the exact wording before it is committed.
3. Write `docs/evaluation/rehab24-6-plan.md`, committed before S6 looks at anything but metadata:
   - **Subject split.** Proposed: tuning = 5 subjects, held-out = 5 subjects, chosen from `Segmentation.csv` metadata only (person id, exercise, camera orientation, leg, lighting), so that each exercise has enough reps in the needed camera view in both halves. Reading the metadata is allowed; reading landmarks or computing anything per rep is not.
   - **Exclusions,** fixed now: recordings with `mocap_erroneous` (for S8 only), an extra person in the camera used, or no camera with the needed view.
   - **Candidate measurements** per new exercise (table in S10–S13); at most two per exercise, chosen before data.
   - **Pass criteria** for shipping a new exercise and for shipping its cue (developer's numbers; see "Ask").
   - **S6 gate rule** (developer's numbers; see S6).
4. Add rows 3a and D50/D51 references to `docs/progress.md`.

**Ask, do not decide.**
- The pass criteria. For example: an exercise ships if its rep levels count every held-out recording within ±1 rep on at least 8 of 10 recordings; its cue ships if it fires on at most 10% of held-out correct reps. The developer picks the numbers.
- Standing hip abduction: coach both legs from the front (needs S9 part 4) or coach the left and self-report the right (D29 pattern).
- The exact ladder for each exercise (S2 proposes them from `dosage-research.md`).

**Done when.** D50, D51 and the pre-registration are on `main`; `CLAUDE.md` changed with the developer's approval.

---

## S1 Dataset and Python environment

**Priority.** P0. **Needs.** Nothing. **Lane.** data. **Nothing in this module enters the repository.**

**Do.**
1. Download into `~/Desktop/fyp-external-data/rehab24-6/raw/` from Zenodo record 13305826 and check each file's MD5 against the record: `Segmentation.csv`, `Segmentation.txt`, `joints_names.txt`, `2d_joints.zip`, `3d_joints.zip`, `videos.zip` (about 3.9 GB in all). Not needed: `2d_markers.zip`, `3d_markers.zip`. (Approved by the developer, 7 Dec.)
2. Unzip next to `raw/`. Write `~/Desktop/fyp-external-data/rehab24-6/README.txt` with the citation, the licence and "do not copy into the repository".
3. Python environment `~/Desktop/fyp-external-data/venv` with `mediapipe` and `opencv-python-headless`; download the MediaPipe Pose Landmarker model (**full** model; record the file name and version). Record the versions in the README.
4. Smoke run: one video through MediaPipe, 33 landmarks per frame.

**Done when.** Every MD5 matches, the smoke run works, and the README lists versions. Record the result in `docs/progress.md` (no paths to data in the repo other than the folder name).

---

## S2 Levels in `coach_core`

**Priority.** P0. **Needs.** S0 (D51). **Lane.** levels.

**Why.** D51. The set offer stops at 2 sets; levels give a real, sourced progression that depends only on the user's rating and the dose done.

**Read first.** `packages/coach_core/lib/rules/set_progression.dart` (`SetProgression`, `SetLevel`, `setsToOffer`, `answerOffer`), `packages/coach_core/lib/content/exercise_catalogue.dart` (`Dosage`, `CatalogueExercise`), `packages/coach_core/lib/history/history_records.dart` (`ExerciseEntry`), `assets/programme/exercise_catalogue.json`, `docs/content/dosage-research.md` sections 2–3 and the progression rows of its table, and their tests.

**Do.**
1. **Ladder data.** Each catalogue exercise gets `levels`: an ordered list of doses (`sets`, and `reps` or `holdSeconds`; `perSide` stays on the exercise), with a `source`. Level 1 is today's start (1 × 10, D30). Proposed ladders, to be checked against `dosage-research.md` and approved by the developer:
   - Wall slide: 1 × 10 → 2 × 10 → 2 × 12 → 2 × 15 → 3 × 15 (reps first, then a third set; ACSM 2009, NCT registration in the research note).
   - Split squat, per leg: 1 × 10 → 2 × 10 → 2 × 12 → 3 × 12. The research note's next step (slower lowering) needs a tempo measure; it is not a level unless S14 ships.
   - New exercises get theirs in S10–S13.
   Parsing rejects an empty ladder, a level with no reps and no hold, and a level that is not more volume than the one before it. Bump `catalogueVersion`.
2. **Level rule** (replaces `setsToOffer`/`answerOffer`): a `LevelState` per exercise (current level index, and the entry the last offer was answered after). `levelOffer(state, ladder, entries)` returns an up offer, a down offer or none:
   - **Up:** the last two finished entries of this exercise were both at the current level, both had the full dose done (every set reached its target reps; for a per-side exercise, the coached side), and both were rated About right or Too easy, and the current level is not the top.
   - **Down:** the last two finished entries were both at the current level and both rated Too hard, and the level is not the bottom.
   - Never offered twice after the same entry. Unrated or unfinished entries break the run of two.
   - `answerLevelOffer` moves the level (accept) or keeps it (decline) and records the entry.
3. `ExerciseEntry` records the level it was done at (nullable for entries from before schema 9).
4. **Weekly count:** `daysThisWeek(entries, now)`: the number of distinct local days in the current Monday-to-Sunday week with at least one finished entry, any exercise.
5. Keep `SetProgression` and its functions until S4 removes their last app use (as M3 did), or land S2 and S4 together; say which in the PR.

**Do not.** Use form cues, clean reps or any camera result in the rule. Add XP, scores or streak logic.

**Tests.** Unit tests for every branch of the rule (up, down, top, bottom, unrated, unfinished, mixed levels, other exercises' entries, answered once). A property test against a small reference model over seeded random histories, shown failing on a planted bug. Ladder parsing tests (each rejection). `daysThisWeek` across week and day boundaries.

**Done when.** `dart test` passes; the ladders are approved by the developer in the PR.

---

## S3 Dataset converter

**Priority.** P0. **Needs.** S0 (split, exclusions), S1. **Lane.** data.

**Why.** Turn the dataset videos into the same landmark fixtures the app's tools already read, so `evaluate.dart`, `make_demo.dart` and the analysis tools work on other people unchanged.

**Read first.** `docs/content/external-reference-data.md` sections 1 and 2.2, `docs/requirements.md` 8.2 (fixture format, D11), `packages/coach_core/lib/fixtures/`, one recorded fixture in `packages/coach_core/test/fixtures/recorded/`, `lib/platform/pose/mlkit_pose_converter.dart` and `frame_geometry.dart` (image pixels, upright, mirroring, anatomical left), `Segmentation.txt`.

**Do.**
1. `tool/datasets/rehab24_6/convert.py` (in the repository; it only reads from and writes to `~/Desktop/fyp-external-data/`).
2. For each kept recording of Ex2 (Arm VW), Ex3 (push-ups), Ex4 (leg abduction), Ex5 (lunge) and Ex6 (squat): choose the camera with the view the app uses (front or side, from `cam17_orientation` and the cam17/cam18 mapping in `Segmentation.txt`); run MediaPipe Pose in video mode with the real frame timestamps; write one fixture per recording.
3. **Match the app's conventions exactly:** image pixels in upright orientation; the same joint names and order as `Joint`; anatomical left as the app's fixtures store it (check how the developer's front-camera fixtures are stored after the adapter and match them; the dataset videos are not mirrored); likelihood from MediaPipe's visibility, with the mapping written in the header; z kept only for the side-view plausibility check.
4. **Header and labels (D11):** exercise (the app exercise id it stands in for), camera view, `subject` as `rehab24-6:<person id>`, `set` (`tuning` or `held-out` from the pre-registration), source and licence, the leg used (`exercise_subtype`), and per rep its first and last frame times and `correct` or `incorrect`.
5. **Route A** for S8: the same recordings' mocap 2D joints (from `2d_joints.zip`) written as a second fixture with only the joints both skeletons share, and the mapping in the header.
6. A run report (in the data folder, not the repo): per recording, frames, share of frames with a pose, mean likelihood.

**Tests.** Every output file loads with `coach_core`'s fixture reader (a small Dart command or test run locally against the data folder, not in CI). One hand-checked frame per exercise: landmark positions overlaid on that video frame and looked at by the session (stored outside the repo).

**Done when.** All kept recordings are converted and load; the run report shows the pose found in most frames; the converter is merged.

---

## S9 App support for more exercises and the dataset credit

**Priority.** P1. **Needs.** S0. **Lane.** app.

**Do.**
1. Check home with 2–4 exercise cards per body part (expand, collapse, scroll, text scale 1–3 on 320 × 568), History with up to six sections, and the exercise screen with any exercise id from the catalogue. Fix what breaks; most of it should already work.
2. About: a credit for REHAB24-6 (citation, CC BY-NC 4.0, and that the demonstrations of the named exercises are stick figures drawn from its landmarks). Copy guard.
3. The demonstration loader and the content gate accept the new exercise ids without code changes (RE-3); prove it with a test that adds an exercise only in test data.
4. **Only if S0 chose "both sides" for hip abduction:** a per-side front-view exercise coaches the left side, then the right side with the camera, instead of D29's self-reported side. Needs its own small spec section written with the developer before building.

**Tests.** Widget tests for the cases in 1, the About credit, and 3. Accessibility checks from `test/support/accessibility.dart`.

**Done when.** `flutter test` passes; the developer has seen About on the iPhone.

---

## S4 Levels in storage and the app

**Priority.** P0 (the weekly count is the last thing in the cut order before S11). **Needs.** S2. **Lane.** levels.

**Read first.** `lib/platform/storage/sqlite_user_data_store.dart` (schema 8), `lib/features/history/exercise_history_repository.dart`, `user_data_store.dart`, `lib/features/exercise/exercise_screen.dart` and `set_offer.dart`, `lib/features/home/`, `lib/features/coaching/coaching_run.dart`, the contract tests.

**Do.**
1. **Schema 9:** `exercise_levels` (exercise id, level index, offer answered after) replaces `exercise_set_levels`; existing rows carry over (1 set → the ladder's 1-set level, 2 sets → its first 2-set level). `exercise_entries` gets a nullable `level` column. The in-memory fake follows. "Delete all my data" clears both.
2. The repository interfaces and providers move from set level to level; the coaching run uses the current level's dose (sets and reps).
3. **Exercise screen:** the set offer becomes the level offer, up or down, for example "Ready for level 3: 2 × 12?" and "Go back to level 1: 1 × 10?". Wording approved by the developer and passing the copy guard; no praise, no grading.
4. **Home card** dosage line: "Level 2 of 5 · 2 × 10". Its screen-reader label includes it.
5. **Weekly count** on home: the number of days this week with a finished run, next to the ACSM aim of 2–3 days (wording approved by the developer). It is a count: no streak, nothing lost when a week is missed.
6. Update RE-6 and HO-1 in `docs/requirements.md`; mark D30's set offer as replaced by D51.

**Tests.** Contract tests on both stores (levels, migration from schema 8, delete-all leaves nothing), widget tests (offer up, offer down, accept and decline stored, no offer twice, the card label, the weekly count across a week boundary, text scale 2 and 3, accessibility guidelines), each new test shown failing on a planted bug.

**Device check (developer).** Two runs rated About right at full dose → the up offer; accept → the next run uses the new dose; the card and weekly count update; an install with existing data keeps its level after the upgrade (install over the old build, do not uninstall).

**Done when.** `flutter analyze` and `flutter test` pass and the device check is done.

---

## S5 `evaluate.dart` for dataset labels

**Priority.** P0. **Needs.** S3. **Lane.** data.

**Read first.** `packages/coach_core/tool/evaluate.dart`, `screen_candidates.dart`, `docs/evaluation/analysis-tool.md`, `packages/coach_core/lib/evaluation/`.

**Do.**
1. Read the dataset fixtures' labels: reps as time ranges with correct or incorrect.
2. Match the app's counted reps to labelled reps by time overlap (not by script position); report reps missed, extra reps, and recordings where matching fails (listed, not guessed).
3. `tune` refuses held-out subjects and `evaluate` refuses tuning subjects, from the header's `set` (as today with take notes).
4. Positives for a cue are the incorrect reps (D50); report catch rate (as a lower bound), false-cue rate on correct reps, Cohen's kappa with a CI, per subject and pooled.
5. Rep counting per recording: counted vs labelled.
6. `screen` (candidate measurements) runs on tuning subjects only.

**Tests.** Hand-made fixtures for each new path (overlap matching, refusal of the wrong set, positives from `incorrect`), each shown failing on a planted bug. The developer's own takes still give the same numbers as before (regression).

**Done when.** `dart test` passes; the tool runs on the dataset fixtures.

---

## S6 Domain-gap check (gate)

**Priority.** P0. **Needs.** S3, S5. **Lane.** data.

**Why.** The dataset was filmed by fixed cameras in room corners, further away than a phone at 2–2.5 m, with people in mocap suits, and MediaPipe is not identical to ML Kit. New exercises are tuned on this data but run on ML Kit on a phone, so the gap is measured before building on it.

**Do.**
1. **MediaPipe vs mocap** on lunge (side view) and Arm VW (front view): differences in knee and elbow angle and in the app's shoulder-width measures (shares its numbers with S8).
2. **Dataset vs the developer** using **tuning subjects only**: standing and bottom knee angles of correct lunges against the developer's 28 Nov split squat fixtures; wrist and elbow heights of Arm VW against the developer's wall slide fixtures.
3. **Pipeline behaviour:** share of frames below the app's likelihood threshold, and what the side-view plausibility check does with MediaPipe's z.
4. Write `docs/evaluation/rehab24-6-domain-gap.md`.

**Gate (rule in the pre-registration, developer's numbers).** Go for S10–S13 if the pipeline keeps most frames and the angle differences are small enough that rep levels tuned on the dataset should transfer; the developer's iPhone check in each new exercise is the final word. Stop otherwise: S10–S13 are cut, and the time goes to S7, S8, S14 and S15.

**Done when.** The note is on `main` and the developer has recorded go or stop in it.

---

## S8 O1 angle accuracy against motion capture

**Priority.** P0. **Needs.** S3. **Lane.** data.

**Why.** O1 (NF-3) has not started. Motion capture is a stronger reference than a goniometer.

**Do.**
1. Per joint, mean absolute error and its spread of MediaPipe 2D angles against mocap joints projected into the same camera: knee (lunge, squat; side view) and elbow (Arm VW, push-up; front or side view).
2. The same against 3D mocap angles, to show the out-of-plane error of a 2D camera view.
3. Write `docs/evaluation/o1-rehab24-6.md`. Limitations: MediaPipe, not ML Kit; mocap joint centres sit inside the body while landmarks are estimated from its surface; dataset camera distance.
4. Update NF-3 and O1 in `docs/progress.md`.

**Done when.** The note and the progress rows are on `main`.

---

## S7 Existing cues and rep levels tested on REHAB24-6

**Priority.** P0. **Needs.** S5, S6. **Lane.** data.

**Do.**
1. **Split squat** (`assets/exercises/split_squat.json` unchanged) on the Ex5 lunges, side view, all 10 subjects held out: rep counting per recording, and `partial_depth` catch rate on incorrect reps (lower bound) and false-cue rate on correct reps.
2. Report separately the recordings where the leading leg is nearest the camera (the app's setup, D15) and where it is not, and the left and right leading leg. This is outside evidence for the right-leg question (M13) without new recordings; it does not change D29 by itself.
3. **Wall slide's elbow measure** on Ex2 Arm VW correct reps: how often `uneven_elbow_height` (0.19 shoulder widths, 200 ms) would fire. A similar movement, not the same exercise; the report says so.
4. Write `docs/evaluation/o3-rehab24-6.md`; update O3 and FC-2/FC-6 notes in `docs/progress.md`.

**Do not.** Change any threshold or rep level of the existing exercises because of these results. Any change is a separate decision for the developer, made after the sprint's evaluation is written.

**Done when.** The note and progress rows are on `main`.

---

## S10–S13 New exercises

One module per exercise, one PR each, in this order. Each follows the same steps; the table gives what differs.

| ID | Exercise (app id) | From | Body part | View | Rep driver (proposed) | Candidate cues (proposed, at most two, fixed in S0) | Per side | Pri |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| S10 | Squat (`squat`) | Ex6 | Hips and legs | Side | Near-side knee angle (hip–knee–ankle) | Partial depth: the rep's lowest knee angle (`repMinimum`); trunk lean at the bottom (torso tilt from vertical). D26 found trunk lean unusable in the split squat; S6 data decides here | No | P1 |
| S11 | Arm raise from a W to a V (`w_to_v_raise`) | Ex2 | Shoulders and upper back | Front | Wrists above the shoulders in shoulder widths (the wall slide's driver, new levels) | Uneven elbow height (the wall slide's measurement, new threshold); bent elbows at the top (the rep's largest elbow angle, `repMaximum`) | No | P1 |
| S12 | Standing hip abduction (`hip_abduction`) | Ex4 | Hips and legs | Front | Tilt of the moving leg (hip–ankle segment) from vertical | Trunk leaning sideways (shoulder-midpoint to hip-midpoint tilt); bent knee on the moving leg (knee angle) | Yes (S0 decides how) | P2 |
| S13 | Incline push-up, hands on a table (`incline_push_up`) | Ex3 | Shoulders and upper back | Side | Near-side elbow angle | Hips sagging or piking (shoulder–hip–ankle angle); partial depth (the rep's lowest elbow angle). About 50 reps per class only | No | P3 |

**Needs.** S2 (ladder format), S5, S6 (go), S9; and the exercise before it in the table.

**Read first.** `assets/exercises/wall_slide.json` and `split_squat.json`, `docs/evaluation/o3-split-squat.md` (how levels were set from takes), `docs/content/cue-wording-research.md`, `docs/content/exercise-evidence.md`, `docs/content/dosage-research.md`, `packages/coach_core/tool/make_demo.dart`, `assets/programme/`.

**Do (each exercise).**
1. **Screen** the candidate measurements on tuning subjects only (`screen`). If a measurement type is missing from `coach_core`'s fixed set (joint angle, segment tilt, vertical offset, left–right difference), stop and ask: a new type needs code and tests.
2. **Rep definition** (driver, top and bottom levels, `minExcursion` if needed) from the tuning subjects' reps, with margins stated as in the existing files; rep counting checked on the tuning subjects.
3. **Cue threshold** by Youden's J (D33, positives = incorrect reps, D50) on tuning subjects; minimum duration and cool-down fixed before tuning for frame rules. Write them into the exercise file with the tuning subjects named in `source`, and **commit before running held-out subjects**.
4. **Held-out** run (`evaluate`). The exercise ships if it meets the pre-registered criteria; its cue ships if the cue meets them, otherwise the rule stays with `threshold: null` and its note says why. If the exercise misses its criteria, it does not ship: stop and tell the developer.
5. **Developer spot-check:** about 10 reps the cue flagged and 10 it did not, watched against the video by the developer (outside the repo); record agreement in the evaluation note.
6. **Content:** setup steps for a phone upright at 2–2.5 m (which side faces the phone, what must be in the picture); cue texts in the house style ("Wait, …" full form, a short repeat, "That's it."); History labels; a learn note (what it works, from EMG studies found via Europe PMC and added to `docs/content/exercise-evidence.md`; the mistakes the enabled cues watch for; the stop note, D30); catalogue entry with level 1 at 1 set and a ladder from the literature (added to `dosage-research.md`); its place on the body part's home card; status `provisional`. Copy guard.
7. **Demonstration:** the cleanest correct tuning rep that passes the exercise's own rules, through `make_demo.dart`, into `assets/demos/<id>.json` with the dataset credit in its source; mirrored like the others (M12).
8. **Evidence note:** `docs/evaluation/o3-<id>-rehab24-6.md` with tuning and held-out numbers.
9. **Requirements:** add the exercise to section 7.1 of `docs/requirements.md`; progress rows.

**Tests.** The exercise file parses and passes the content checks; copy guard; rep counting on a short synthetic fixture built in the test (not dataset frames); home shows the card; the demonstration loads.

**Device check (developer, about 10 minutes).** Set up as the steps say; 10 ordinary reps count 10; doing the cue's mistake on purpose gets the cue; the demonstration matches the movement. A wrong count or a cue on ordinary reps stops the exercise from shipping until it is understood.

**Done when.** Merged, held-out numbers written, device check passed.

---

## S14 Tempo cue and minimum rep duration (stretch)

**Priority.** P3. **Needs.** Its own decision in the decision log first (developer). **Lane.** core.

**Do.** (1) A minimum rep duration as a rep-detection setting, from the developer's shortest real rep in the 28 Nov takes, aimed at the phantom split squat reps (0.1–0.9 s apart); check that no recorded fixture loses a real rep. (2) A per-rep tempo measure (time from top to top) and, if a source is confirmed (ACSM 2009 on movement speed for novices; check the paper), a "slow down" cue. (3) If (2) ships, the split squat ladder's "slower lowering" step can become a level.

**Done when.** Merged with fixture regression results, or cut.

---

## S15 UI refactor

To be specced after the UI discussion with the developer. It must not edit files another running lane is editing (S4: home card, exercise screen; S9: home, History, About) without coordinating, and it lands before S16.

---

## S16 Close-out

**Priority.** P0. **Needs.** Everything that ships. **Lane.** all.

**Do.**
1. Docs: `docs/requirements.md` (7.1, HO-1, RE-6, D-log entries made during the sprint), `docs/progress.md` (every row the sprint touched, stage 3a), `CLAUDE.md` (exercise list, open decisions), this spec's tracking table.
2. iPhone smoke check (release build, installed over the previous one with data kept): every exercise end to end, levels, weekly count, History, About, delete-all, large text. Record the result in `docs/progress.md`.
3. Freeze on 13 Dec. Ask the developer whether to tag the frozen commit (for example `sprint-final`).

**Done when.** All shipped modules are ✅ in the tracking table and the smoke check is recorded.
