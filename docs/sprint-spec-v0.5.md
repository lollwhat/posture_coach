# Sprint spec: v0.5 final sprint, routines (D49–D54)

Written 7 Dec 2026, replacing the earlier v0.5 spec of the same day (levels, REHAB24-6, new exercises; in the git history at `6e07994`). The developer dropped that direction after starting it. The developer froze `v1.0.0` on **15 December 2026 (Malaysia time)** after #126 (D49). UAT and submission are scheduled for 16 December. The module plans below retain their original context. E1–E4 were cut (D60).

**The new direction (agreed with the developer, 7 Dec).** Formly is for **people who already know which exercises they need to do**: a plan from a physiotherapist, a coach or themselves. The app keeps a library of exercises it can coach with the phone's camera. Each exercise can be used three ways:

1. **Single exercise.** Pick one exercise and be coached on it.
2. **Custom routine.** Build a routine from library exercises, set each one's dose, and be coached through it.
3. **Preset routine.** Start one of 2–3 ready-made routines.

Under the hood everything is a routine: a single exercise is a one-step routine, and one runner coaches all three. The library grows with new exercises, tuned and held-out tested on the REHAB24-6 dataset and the developer's own iPhone takes. The UI is redone in the style the developer approved on the design canvas (D54, mockups in [`design/v0.5-mockups/`](design/v0.5-mockups/index.html)).

**Three lanes.**
- **Routines** (R modules): routine model, storage, runner, builder, presets, Home and History.
- **UI** (U modules): theme, shared widgets, tab bar, restyled screens. They run partly in parallel with the routines lane: the theme and untouched screens can be done alongside it, while Home, History and the exercise screen are built by the routines lane using the UI lane's widgets.
- **Data and exercises** (D and E modules): REHAB24-6 setup, evaluation, then one new exercise per PR, squat first.

**Order.** A module starts only when everything in its Needs is merged (or, for setup and gates, done and recorded). Modules in the same row can run at the same time in separate sessions, each in its own worktree. There are no dates per module (D35); the only fixed dates are 13 and 16 Dec.

**Priority.**
- **P0** must ship. Never cut.
- **P1** should ship.
- **P2** could ship.
- **P3** stretch: first to cut.

**Original cut order** (agreed with the developer): E4 → E3 → E2 (the last new exercises first) → R5 (History toggle) → R7 (reorder before start) → R6 (second side coached on camera) → U3. Never cut: R0–R4, U1, U2, D1, D3, D5–D8 and C1. Evaluation is never cut (`requirements.md` 11.2).

**Current scope.** The wall slide and split squat are the only two exercises for submission.

**If anything here disagrees with the code, stop and ask the developer.** The spec was written from a read of the code at `6e07994`.

## Tracking

Status: ⬜ not started · 🟡 in progress · ✅ merged (and checked on the iPhone where the module says so) · ✂️ cut.

| Row  | ID  | Module                                                                 | Needs              | Pri | Lane      | Status                          |
| ---- | --- | ---------------------------------------------------------------------- | ------------------ | --- | --------- | ------------------------------- |
| 0    | R0  | Decisions, requirements, `CLAUDE.md` and pre-registration              | –                  | P0  | docs      | ✅                               |
| 0    | D1  | Dataset and Python environment (dev machine only)                      | –                  | P0  | data      | ✅                              |
| 1    | R1  | Routine model and run rules in `coach_core`                            | R0                 | P0  | routines  | ✅ #62                           |
| 1    | U1  | Theme v2, fonts, shared widgets, pose figures                          | R0 (D54)           | P0  | UI        | ✅ #63                           |
| 1    | D3  | Dataset converter                                                      | R0, D1             | P0  | data      | ✅ #65                           |
| 2    | R2  | Routine storage (schema 9)                                             | R1                 | P0  | routines  | ✅ #64                           |
| 2    | U2  | App shell: tab bar, Exercises tab, exercise screen with the dose sheet | U1                 | P0  | UI        | ✅ #66                           |
| 2    | D5  | `evaluate.dart` for dataset labels                                     | D3                 | P0  | data      | ✅ #67                           |
| 3    | R3  | Routine runner, change-over, pause, routine summary                    | R1, R2, U1         | P0  | routines  | ✅ #68                            |
| 3    | D6  | Domain-gap check (gate for E1–E4 on dataset data)                      | D3, D5             | P0  | data      | ✅ #70 go                        |
| 3    | D8  | O1 angle accuracy against motion capture                               | D3                 | P0  | data      | ✅ #69                           |
| 4    | R4  | Home, routine builder and presets                                      | R2, R3, U2         | P0  | routines  | ✅ #74                           |
| 4    | D7  | Existing cues and rep levels tested on REHAB24-6                       | D5, D6             | P0  | data      | ✅ #73                           |
| 4    | E1  | New exercise: squat                                                    | R0, D5, D6         | P1  | exercises | ✂️ D60 (tag `e1-squat-final`)    |
| 4    | U3  | Restyle the remaining screens                                          | U2                 | P2  | UI        | ✅ #72                           |
| 5    | R5  | History: Routines and Exercises views                                  | R2, R3, U1         | P1  | routines  | ✅ #77 (iPhone checked)          |
| 5    | R6  | Second side of a per-side exercise coached on camera                   | R3                 | P1  | routines  | ✅ #78 (iPhone check: no exercise, D60) |
| 5    | R7  | Reorder before start                                                   | R4                 | P1  | routines  | ✅ #76                           |
| 5    | E2  | New exercise: arm raise from a W to a V                                | E1                 | P1  | exercises | ✂️ D60                          |
| 6    | E3  | New exercise: push-up, front view                                      | E2                 | P2  | exercises | ✂️ D60                          |
| 7    | E4  | New exercise: standing hip abduction                                   | E3, R6             | P2  | exercises | ✂️ D60                          |
| 5    | H1  | Hands-free voice commands (D58)                                        | R3, R6             | P1  | routines  | ✅ #87                           |
| 5    | T1  | Target mode: game target and burst on a hit (D61)                      | M4, M11, H1        | P2  | routines  | Merged #93, see C1         |
| 5    | P1  | Flow polish before UAT: intro, empty states, preset tap (D62)          | R4, R5, R7, U3     | P1  | UI        | Merged #94, see C1     |
| last | C1  | Close-out, iPhone checks and freeze                  | everything shipped | P0  | all       | Frozen 15 Dec, see C1          |

**Lanes** (one session per lane, each in its own worktree; two sessions never edit the same files at the same time):
- **routines:** R1 → R2 → R3 → R4 → R5, R6, R7. R5, R6 and R7 touch different files and can run in parallel sessions once R4 is merged; R6 can start after R3.
- **UI:** U1 → U2 → U3. U1 runs alongside R1 and R2. Screens the routines lane builds (Home, builder, change-over, routine summary, History) are not restyled by the UI lane; the routines lane builds them with U1's widgets.
- **data:** D1 → D3 → D5 → D6, D8 → D7. Mostly offline analysis plus `packages/coach_core/tool/`.
- **exercises:** E1 → E2 → E3 → E4, one exercise per PR, one after another, because they all edit `assets/programme/`, the presets and the home catalogue.

**Who owns which files** (to keep parallel sessions apart):

| Area | Owner |
| --- | --- |
| `lib/app/theme/`, `lib/app/widgets/`, `assets/fonts/`, font entries in `pubspec.yaml` | U1 |
| `lib/app/router.dart`, the tab bar shell, `lib/features/exercise/`, the Exercises tab | U2 (R4 adds its routes after U2 merges) |
| `packages/coach_core/lib/routines/`, `ExerciseEntry` set limit | R1 |
| `lib/platform/storage/`, `lib/features/history/*repository*`, `user_data_store.dart` | R2 |
| `lib/features/coaching/`, `lib/features/routines/run*` | R3, then R6 |
| `lib/features/home/`, `lib/features/routines/builder*`, `assets/routines/` | R4, then R7 |
| `lib/features/history/` screens | R5 |
| `lib/features/onboarding/`, `lib/features/about/` | U3 (the first E module adds the REHAB24-6 credit to About; not at the same time as U3) |
| `assets/exercises/`, `assets/demos/`, `assets/programme/`, new exercises' preset slots | E modules |

## December release changes

The following changes shipped after target mode (#93, D61) and the intro, empty states and preset actions (#94, D62). The table describes the merged implementation where older module notes differ. See [device evidence](progress.md#december-release-verification) for what was actually checked.

| PR | Behaviour on main | Code or regression test |
| --- | --- | --- |
| [#95](https://github.com/lollwhat/posture_coach/pull/95) | Delete all my data resets saved and in-memory voice consent. Ask again on the next run. | `test/features/voice/voice_reset_test.dart` |
| [#96](https://github.com/lollwhat/posture_coach/pull/96) | Setup resolves the configured camera side and shows the split-squat stance. | `lib/features/exercise/exercise_screen.dart` |
| [#97](https://github.com/lollwhat/posture_coach/pull/97) | Home counts finished runs with a saved set, including standalone exercises. History retains its own filters. | `lib/features/home/home_screen.dart` |
| [#98](https://github.com/lollwhat/posture_coach/pull/98) | Starting or resuming by voice requires an affirmative command. Questions and unrelated speech are rejected. | `packages/coach_core/lib/voice/voice_command.dart` |
| [#99](https://github.com/lollwhat/posture_coach/pull/99) | Updated workout screens, figure framing, controls, typography and small-screen layouts. Fixed the About Privacy link contrast during CI. | `lib/app/widgets/movement_frame.dart`, `test/app/u3_screens_test.dart` |
| [#100](https://github.com/lollwhat/posture_coach/pull/100) | Empty routine history links to the Exercises view when standalone work exists. | `lib/features/history/history_empty.dart` |
| [#101](https://github.com/lollwhat/posture_coach/pull/101) | Hands-free starts show positioning, camera view and relevant foot or side guidance. | `lib/features/routines/run_change_over.dart` |
| [#102](https://github.com/lollwhat/posture_coach/pull/102) | Routine summaries distinguish recorded, skipped and unrecorded opposite-side work. Self-reported work stays separate from tracked reps. | `lib/features/routines/run_text.dart` |
| [#103](https://github.com/lollwhat/posture_coach/pull/103) | Spoken counts include occasional halfway and two-to-go cues and rest guidance. Corrections take priority. Speech still uses platform TTS. | `lib/features/coaching/coaching_controller.dart` |
| [#104](https://github.com/lollwhat/posture_coach/pull/104) | Completion distinguishes tracked reps from saved sets, highlights a frequent cue and respects reduced motion. | `lib/features/routines/run_summary_view.dart` |
| [#105](https://github.com/lollwhat/posture_coach/pull/105) | Rest before another set of the same exercise can show a single focus and the affected rep count. | `lib/features/coaching/set_cue_reminder.dart` |
| [#106](https://github.com/lollwhat/posture_coach/pull/106) | Next-set and next-workout reminders use the same short correction. Live attention prompts and comfort conditions are preserved. | `test/features/coaching/set_cue_reminder_test.dart` |
| [#107](https://github.com/lollwhat/posture_coach/pull/107) | Replaced the iOS and Android launcher artwork with the Formly F. | [Vector master](../design/formly.svg) |
| [#108](https://github.com/lollwhat/posture_coach/pull/108) | Exercise History shows dated Latest and Previous totals, unfinished entries and a recurring cue. A rule counts once per tracked entry in the chart window and must recur in at least two entries. | [Trend logic](../lib/features/history/exercise_trend.dart), [tests](../test/features/history/exercise_trend_test.dart) |
| [#109](https://github.com/lollwhat/posture_coach/pull/109) | On the set summary, compare adjacent sets within the same exercise step by matched tracked side. Exclude holds, self-reports and zero-rep results. Show each denominator and occurrences of the previous focus when applicable. | [Comparison logic](../lib/features/coaching/set_comparison.dart), [tests](../test/features/coaching/set_comparison_test.dart) |
| [#110](https://github.com/lollwhat/posture_coach/pull/110) | Test Done in a fresh bottom sheet at each of 2× and 3× text size. Scroll it into view and verify dismissal. This change only affects tests. | `test/app/widgets/d54_widgets_test.dart` |
| [#111](https://github.com/lollwhat/posture_coach/pull/111) | Leaving a standalone exercise during rest waits for the pending first save to link to the run. History refreshes after queued writes. | `lib/features/routines/run_controller.dart`, `test/app/coaching_flow_test.dart` |
| [#112](https://github.com/lollwhat/posture_coach/pull/112) | If the app backgrounds while another set loads, the camera stays off behind Pause until the user resumes. | `lib/features/coaching/coaching_screen.dart`, `test/features/routines/run_flow_test.dart` |
| [#113](https://github.com/lollwhat/posture_coach/pull/113) | Queue microphone sharing changes in order and retain the latest request while setup is pending. | `lib/platform/speech/speaker.dart` |
| [#114](https://github.com/lollwhat/posture_coach/pull/114) | Call the shared-session auto-stop API only on iOS. Android retains platform TTS. | `lib/platform/speech/speaker.dart` |
| [#115](https://github.com/lollwhat/posture_coach/pull/115) | Home says “Last run”. Multi-step History counts exercises with saved sets, including partial work. One-step routines retain rep or hold detail. | `lib/features/history/routines_history.dart` |
| [#116](https://github.com/lollwhat/posture_coach/pull/116) | Back pauses standalone work with unsaved reps. Pause and End warn about losing those reps. Saved sets remain. | `lib/features/routines/run_screen.dart` |
| [#117](https://github.com/lollwhat/posture_coach/pull/117) | Rest labels follow step order and set count. A later exercise uses its own rest before it starts and between sets. | `lib/features/exercise/dose_text.dart` |
| [#118](https://github.com/lollwhat/posture_coach/pull/118) | Split squat uses “If comfortable, lower your back knee.” then “If comfortable, go lower.” | `assets/exercises/split_squat.json` |
| [#119](https://github.com/lollwhat/posture_coach/pull/119) | Wall slide uses “Keep your elbows level.” then “Elbows level.” Both exercises omit “Wait”. | `assets/exercises/wall_slide.json` |
| [#120](https://github.com/lollwhat/posture_coach/pull/120) | Use silhouettes for exercise figures and demos. Trim the split squat loop to frames 11–43. | `lib/features/exercise/demonstration_circle.dart` |
| [#121](https://github.com/lollwhat/posture_coach/pull/121) | Add opt-in local Heart playback on iOS with system speech fallback. | `ios/Runner/HeartPlayer.swift` |
| [#122](https://github.com/lollwhat/posture_coach/pull/122) | After a startup settings failure, reopen the persistent store for Delete all. Surface removal failures. | `lib/features/onboarding/settings_repository.dart` |
| [#123](https://github.com/lollwhat/posture_coach/pull/123) | If starting an entry fails, the next eligible set can start one. The failed set remains unsaved. | `lib/features/coaching/coaching_run.dart` |
| [#124](https://github.com/lollwhat/posture_coach/pull/124) | Add exercise and view announcements, a five-second reminder and final summary speech in Heart mode. | `lib/features/routines/run_screen.dart` |
| [#125](https://github.com/lollwhat/posture_coach/pull/125) | Illustrate camera framing for both exercises while preserving setup text and live tracking. | `lib/features/coaching/setup_illustration.dart` |
| [#126](https://github.com/lollwhat/posture_coach/pull/126) | Lock portrait for the workout, including set changes and resume. Restore normal rotation on exit. | `lib/features/routines/run_screen.dart`, `test/app/coaching_orientation_test.dart` |

The comparisons use existing tracked results. They add no storage migration, clinical thresholds, scores or dose changes. The earlier visual target and speech milestones do not independently award reps.

### Speech and guidance

Standard builds use system speech. Voice commands control listening only. The [silhouettes and setup art](visual-design-spec.md#silhouettes-and-setup) appear in both configurations and leave the live skeleton unchanged.

- **Heart playback.** Only the opt-in iOS build (`HEART_VOICE=true`) packages the private bank of 260 local audio segments. Heart uses prerecorded audio without an on-device Heart synthesis model. Default builds omit the bank. Android uses system speech. A missing bank, unknown segment or failure before playback starts sends the whole line to system speech. Once audio starts, an error releases listening suppression without replay. A 15-second timeout releases suppression if the fallback callback never arrives.
- **Guidance.** In that same iOS mode, a later routine step announces the exercise and view once after rest, before setup. The first step keeps its usual greeting. Wall slides prompt “Next up, wall slides. Face the phone.” Split squats prompt “Next up, split squats. Turn so your left side faces the phone.” “Five seconds left.” gets one attempt per rest even after extension. Both prompts yield to busy speech. The timer continues. Manual Stop cancels the current set’s greeting or correction. Done or Skip ends the right-side explanation before summary speech.
- **Last summary.** “Workout complete. Nicely done.” requires every planned set, each coached side reaching its prescribed dose and Done on every self-reported side. It replaces “Done.” alongside the last tracked count and any correction. Incomplete work reaching the final summary gets “Check your summary.” Ending early or skipping the last exercise gives no completion announcement. The overview never repeats it. Speech does not determine what gets saved.

Keep clips and builds containing them local pending distribution review. The [iPhone preview](progress.md#december-release-verification) used Heart.

## How to hand a module to a session

Paste this, with the module ID:

> Read `CLAUDE.md`, then `docs/sprint-spec-v0.5.md` sections "Rules for every module" and "Module X". Implement Module X only. Ask me before deciding anything the module leaves open.

## Rules for every module

- Everything in "Rules for every module" of `docs/implementation-spec-v0.4.md` still applies:
  - the `CLAUDE.md` workflow (branch → implement → tests → pre-commit hook → `fyp-reviewer` → commit → PR) and the `Verified:` line;
  - business logic in `coach_core`; no test edited to pass; every new guard or test shown failing on a planted bug;
  - no new package dependency in the app; NF-4; the copy guard;
  - device-only behaviour checked by the developer; `docs/progress.md` updated on merge.
- **Screens follow the mockups** in `docs/design/v0.5-mockups/` (D54), at 390 × 844 points. Only list pages scroll: Exercises, History, and Home's My routines list. Every other screen fits without scrolling on a 390 × 844 phone at the default text size. At larger text sizes and on a 375 × 667 phone it may scroll; it must never clip or overflow.
- **The mockups' data and figures are placeholders.** Exercise names, doses and "Last time" lines come from the catalogue and History. Figures are drawn from the demonstration clips (U1), not the hand-drawn paths in the mockups.
- **Doses come from the user, within limits (D52).** Form cues, clean reps and camera results never change a dose, a routine or anything shown as progress (NF-6). No XP, badges, streaks or scores.
- **Dataset handling (D50).** The repository is public.
  - Dataset files (videos, joints, `Segmentation.csv`) and every landmark file derived from them stay in `~/Desktop/fyp-external-data/rehab24-6/`, outside the repository. Never commit them.
  - Commit only: scripts, summary numbers and tables, exercise files, and one demonstration clip per new exercise (a few seconds of stick-figure landmarks, credited in About).
  - Never put dataset video frames or anything that shows a face in the repository or the report. Use plotted landmarks or the app's skeleton instead.
  - Cite Černek, Sedmidubský, Budíková, *REHAB24-6: Physical Therapy Dataset for Analyzing Pose Estimation Methods*, SISAP 2024 (doi 10.1007/978-3-031-75823-2_2; data doi 10.5281/zenodo.13305826), CC BY-NC 4.0, wherever its data is used.
- **MediaPipe is dev tooling.** It runs only in the offline Python script, never in the app. ML Kit stays the app's only ML component. No Python step joins CI or the pre-commit hook.
- **Held-out discipline (D26, D50).** Nothing is tuned on held-out subjects or held-out takes. Thresholds and rep levels are written into the exercise file and committed before any held-out data is run (`docs/evaluation/analysis-tool.md`).

---

## R0 Decisions, requirements, `CLAUDE.md` and pre-registration

**Priority.** P0. **Needs.** Nothing. **Lane.** docs (straight to `main`, docs-only).

**Why.** D50–D54 change agreed decisions, the target user and hard rules, so they are recorded before code depends on them. The pre-registration fixes the data split and pass criteria before any held-out data is looked at (as D26, D31 and D33 did).

**Do.**
1. **Decision log** (`docs/requirements.md` section 0). Add these, worded as below unless the developer changes them:
   - **D50: REHAB24-6 and the developer's takes as data for new exercises.**
     - (a) Held-out test data for the existing cues and rep levels: all 10 subjects are held out, since those cues were tuned on the developer.
     - (b) Tuning and held-out data for new exercises, split by subject as the pre-registration says, together with the developer's own iPhone takes recorded in recording mode (D10).
     - (c) Landmarks come from MediaPipe Pose run offline on the dataset videos. Mocap joints are used only as the O1 reference.
     - (d) Labels are correct or incorrect per rep, so a cue's "positive" reps are the incorrect ones. Its catch rate is a lower bound, because some incorrect reps have a different mistake. Its false-cue rate on correct reps is reported as it is.
     - (e) The developer spot-checks about 10 flagged reps per exercise against the video.
     - (f) Dataset files and derived landmark streams never enter the repository.
     - Amends D21 and D26 (thresholds from the developer only) and D43(i) (demonstrations from the developer's own rep) for the new exercises. The supervisor approved using REHAB24-6 (developer, 7 Dec).
   - **D51: Formly is for people with a plan; everything is a routine.**
     - **Target user:** an adult who already knows which exercises to do, from a physiotherapist, a coach or their own plan, and wants the app to coach their form. The app does not choose exercises for anyone.
     - **Library:** coached exercises only, filterable by body part. There are no uncoached or self-paced items, apart from the split squat's right leg (D29, D53).
     - **Three ways to use it:** a single exercise, a custom routine (built from library exercises, each with its own dose), or a preset routine (2–3, drafted by Claude and approved by the developer).
     - **One runner:** a single exercise is run as a one-step routine.
     - **During a run** the user can skip an exercise, end the routine early, and pause (a pause button, or leaving the app). Closing the app ends the run as unfinished. The order can be changed before starting.
     - **Change-over:** a screen between exercises shows what is next, the rest countdown and, when the camera view changes, how to turn. *(D58, 10 Dec: the rest now counts down on the set summary; the change-over has no countdown.)*
     - **History** has two views with a toggle: routine runs, and exercises.
     - **Navigation:** a bottom tab bar (Home, Exercises, History).
     - Supersedes D40 and D43(b) (home by body part, the user picks one exercise at a time) and the target user in section 3. Trade-off for the report: the app now serves people who already have a plan, not people looking for what to do; this follows D47 (no recommendation). **The supervisor is told about the change of target user.**
   - **D52: the user sets the dose; levels and the set offer are dropped.**
     - **Dose:** each exercise in a routine has a dose set by the user: sets; reps per set, or hold time for a hold; and rest between sets. Defaults come from the catalogue.
     - **Limits:** sets 1–5, reps 1–30, hold 5–60 s, rest 0–180 s in 15 s steps. These are input limits to stop mistakes, not clinical advice. They sit within the ranges in `docs/content/dosage-research.md` (ACSM 2009: 8–15 reps, 1–3 sets for novices). The developer approves the numbers.
     - **Rest between exercises** in a routine is the next exercise's rest time.
     - **Dropped:** D30's 1-set start and 2-set offer, RE-6, and the dropped spec's levels (old D51). The "How did that feel?" question is removed from the set summary, since nothing uses it any more; ratings already stored stay readable.
     - **Kept:** the per-exercise stop note (D30).
   - **D53: exercise scope.**
     - New exercises are added if they can be coached from one camera view at 2–2.5 m with ML Kit landmarks, including floor exercises (for example a push-up from the front, using shoulder drop as the rep driver and a left–right shoulder-height difference for leaning). Equipment-based exercises stay out of scope.
     - **Order:** squat first, then exercises from REHAB24-6 and other common coachable exercises as time allows (arm raise from a W to a V, push-up, standing hip abduction).
     - Each new exercise is tuned and held-out tested (D50) before it ships.
     - **Per-side exercises** are coached on camera on both sides, except the split squat's right leg, which stays self-paced (D29) until its coachability test passes (D43(k), M13).
     - Amends D26 (two exercises only) and the out-of-scope line on floor exercises.
   - **D54: visual design v2** (replaces D45's B3).
     - **Palette:** monochrome (white pages, soft grey rows, near-black ink), with one blue accent (#2B59D6) for progress, selection and today, and a pale blue tint (#EAF0FD) behind the main figure and the Home routine card. Main buttons are black.
     - **Type:** Inter for the interface; Newsreader (OFL) for exercise and routine names, notes and the safety text. Space Grotesk is dropped.
     - **Layout:** a floating black tab bar; borderless grey rounded rows; figures drawn from the demonstration clips (silhouettes since #120); phone-size screens where only lists scroll.
     - **Kept from before:** amber still marks a rep with a form cue, by shape as well as colour; there is no red or green for form (NF-6, NF-8); the live coaching screen stays dark. NF-14 still applies (contrast at least 4.5:1, one theme).
     - Mockups approved by the developer on 7 Dec (`docs/design/v0.5-mockups/`). Style reference: the Dribbble shot "Nutrition App UI – DailyMe", style only.
2. **Requirements** (`docs/requirements.md`):
   - Section 3: the new target user (D51).
   - Section 4: a new flow diagram (tab bar → single exercise or routine → change-over → live coaching → set summary → routine summary → History).
   - Section 2: the out-of-scope line on floor exercises (D53).
   - HO-1 and HO-2: rewrite for the tab bar, the Exercises tab and the exercise screen with its dose.
   - RE-6: mark it replaced by D52.
   - Add a new section 5.1b, **Routines (RO)**, with this table:

| ID | Requirement | Pri | Acceptance criterion |
| --- | --- | --- | --- |
| RO-1 | Any library exercise can be started on its own with a dose the user sets (D51, D52) | M | Start on the exercise screen coaches that exercise at the dose shown; the dose stays within the D52 limits |
| RO-2 | The user can create, rename, edit and delete routines: add library exercises, set each one's dose, remove them and change their order | M | A saved routine reopens with the same exercises, order and doses; deleting it removes it and keeps its past runs in History |
| RO-3 | 2–3 preset routines ship with the app as data (RE-3) and can be started like a custom routine | M | Each preset lists only exercises that ship; one with a missing exercise is not shown |
| RO-4 | A routine run coaches each exercise in order at its dose, with a change-over screen between exercises (what is next, rest countdown, how to turn when the camera view changes); the user can skip an exercise, end the run early and pause; leaving the app pauses; closing the app ends the run as unfinished | M | Each case is reached in a widget test and on the iPhone; the run is stored with each exercise marked done, partly done or skipped |
| RO-5 | A routine summary shows exercises done out of the total, sets and reps, the reps without a form cue per exercise, and the stop note | M | Counts match the stored run; no grade or score (NF-6) |
| RO-6 | History shows routine runs and exercises, with a toggle between the two views | S | Both views show the same stored runs; "Delete all my data" empties both |
| RO-7 | The order of a routine can be changed just before it starts | S | A changed order is used for that run and can be saved to the routine |

3. **Objectives** (section 10).
   - **O1:** the method becomes "against motion capture on REHAB24-6" (D8).
   - **O3:** add "held-out dataset subjects and held-out takes" for new exercises (D50).
   - **O4:** the UAT task list becomes: read the disclaimer, start a single exercise, build a routine and run it, run a preset, find the run in History. Plan UAT for 16 Dec on the frozen build (stage 5).
4. **Plan** (section 11.1 and `docs/progress.md`): row 3a points to this spec and D50–D54.
5. **`CLAUDE.md`.** Proposed changes; the **developer approves the exact wording** before it is committed.
   - *Project:* the flow line becomes "disclaimer with safety advice → tab bar (Home, Exercises, History) → a single exercise, a custom routine or a preset routine, each run as a routine → live on-device pose coaching → set summary → routine summary → History (routine runs and exercises)". The user picks the exercises and sets the dose; the app never chooses for them (D51, D52).
   - *Hard rule "No invented clinical thresholds":* add "or a cited public dataset tuned and held-out tested (D50)".
   - *Out of scope:* "equipment-based or heavily occluded floor exercises" becomes "equipment-based exercises, and any exercise that cannot be coached from one camera view (D53)".
   - *Architecture:* add `lib/routines/` to `coach_core` and `routines/` to `lib/features/`.
   - *Open decisions:* replace the "Final exercise list" and "Product flow" lines with D51–D53, and note the visual design is D54.
   - Unchanged: no diagnosis or grading; safety advice always shown; on-device only; rule-based only.
6. **Pre-registration** `docs/evaluation/rehab24-6-plan.md`, committed before D6 looks at anything but metadata:
   - **Subject split.** Proposed: tuning = 5 subjects, held-out = 5. They are chosen from `Segmentation.csv` metadata only (person id, exercise, camera orientation, leg, lighting), so that each exercise has enough reps in the needed camera view in both halves. Reading the metadata is allowed; reading landmarks or computing anything per rep is not.
   - **Developer's takes:** for each new exercise, tuning takes and held-out takes are named before recording, as in the 28 Nov protocol.
   - **Exclusions,** fixed now: recordings with `mocap_erroneous` (for D8 only), an extra person in the camera used, or no camera with the needed view.
   - **Candidate measurements:** at most two per new exercise (the table in E1–E4), fixed before data.
   - **Pass criteria** for shipping a new exercise and for shipping its cue (the developer's numbers; see "Ask").
   - **D6 gate rule** (the developer's numbers).

**Ask, do not decide.**
- **Dose limits** in D52.
- **Pass criteria.** For example: an exercise ships if its rep levels count every held-out recording within ±1 rep on at least 8 of 10 recordings, and its cue ships if it fires on at most 10% of held-out correct reps.
- **UAT timing.**
- **The `CLAUDE.md` wording.**

**Done when.** D50–D54, the requirement changes and the pre-registration are on `main`, and `CLAUDE.md` is changed with the developer's approval.

---

## R1 Routine model and run rules in `coach_core`

**Priority.** P0. **Needs.** R0. **Lane.** routines.

**Read first.**
- `packages/coach_core/lib/content/exercise_catalogue.dart` (`Dosage`, `CatalogueExercise`)
- `packages/coach_core/lib/rules/set_progression.dart` (`FeelRating`, `SetProgression.maxSets` = 2)
- `packages/coach_core/lib/history/history_records.dart` (`CompletedSet`, `ExerciseEntry`, `SelfReportedSide`)
- `CameraView` (used by `demonstration_clip.dart`) and `cameraView` in `assets/exercises/*.json`
- `assets/programme/exercise_catalogue.json` and their tests

**Do.**
1. **`lib/routines/dose.dart`.**
   - `Dose` holds sets, reps or hold seconds (never both), and rest seconds. It is built from the catalogue default.
   - `DoseLimits` holds the D52 numbers in one place. Building a dose outside them throws `ArgumentError`. Steppers in the app use `DoseLimits` to grey out − and +.
2. **`lib/routines/routine.dart`.**
   - `Routine`: an id (0 until stored), a name (1–40 characters, trimmed), a preset flag, and an ordered list of `RoutineStep`.
   - `RoutineStep`: an exercise id and a `Dose`.
   - A routine has 1–12 steps. The same exercise may appear twice.
   - `Routine.single(exercise, dose)` makes the one-step routine for a single exercise.
3. **View changes.** `viewChanges(routine, viewOf)` returns the step indexes where the camera view differs from the step before. The builder uses it for its "Then turn side-on" dividers, and the runner for its turn card.
4. **`lib/routines/presets.dart`.** Parses `assets/routines/presets.json` (id, name, steps with exercise id and dose). Exercises are checked against the catalogue and the home content gate. A preset with an unknown or gated exercise is left out, not shown broken. The content is written in R4.
5. **`lib/routines/routine_run.dart`.** A pure state machine for one run:
   - **States:** `changeOver(step)`, `exercising(step)`, `paused(previous)`, `finished`, `endedEarly`.
   - **Events:** start step, step done (with its `ExerciseEntry` id), skip step, pause, resume, end early.
   - **Outcome per step:** done (every set reached its target), partly done (stopped or ended during the step), skipped, or not reached.
   - The first step opens with a change-over too, so its setup and turn card show.
   - Pure: no timers. The app drives time.
6. **Set limit.** `ExerciseEntry` and the coaching run accept up to `DoseLimits.maxSets` sets instead of `SetProgression.maxSets` (2). `SetProgression` and `setsToOffer`/`answerOffer` stay until R3 removes their last use in the app; say so in the PR.

**Do not.** Use form cues or reps in any rule. Add XP, streaks or scores.

**Tests.**
- Unit tests:
  - dose limits at each edge, both sides;
  - routine validation (name, step count, duplicates allowed);
  - `viewChanges`;
  - preset parsing, including unknown and gated exercises;
  - every state-machine transition, and every event that should be ignored in a state.
- A property test: over seeded random event sequences the run always ends in `finished` or `endedEarly`, every step has exactly one outcome, and skipped steps have no entry. Show it failing on a planted bug.

**Done when.** `dart test` passes.

---

## R2 Routine storage (schema 9)

**Priority.** P0. **Needs.** R1. **Lane.** routines.

**Read first.**
- `lib/platform/storage/sqlite_user_data_store.dart` (schema 8, `migrations`)
- `lib/features/history/exercise_history_repository.dart`, `user_data_store.dart`, `delete_all_data.dart`
- the contract tests for both stores

**From R1 (8 Dec, PR #62).** Storage still caps an entry at `SetProgression.maxSets` (2): `sqlite_exercise_history.dart`, `exercise_history_repository.dart` and the contract test. Lift it to `DoseLimits.maxSets` (5). `RoutineRun` (`coach_core/lib/routines/routine_run.dart`) gives each step one outcome: done, partly done, skipped or not reached; store those.

**Do.**
1. **Schema 9 migration** (append only; never edit an earlier entry):
   - `routines` (id, name, created, updated);
   - `routine_steps` (routine id, position, exercise id, sets, reps or hold seconds, rest seconds);
   - `routine_runs` (id, routine id nullable, preset id nullable, routine name at the time, started, finished nullable, ended early flag);
   - `run_steps` (run id, position, exercise id, the dose used, outcome, entry id nullable).
   - `exercise_set_levels` is dropped (D52). Old entries stay as they are.
2. **Interfaces.**
   - `RoutineRepository`: list, get, save, rename, delete. Deleting a routine keeps its runs, which still show its name.
   - `RoutineRunRepository`: start a run, record a step outcome, finish, end early, list runs with their steps and entries.
   - Providers depend on the interfaces only (the NF-4 guard). The in-memory fake follows.
3. **Unfinished runs.** On app start, a run with no finished time and no ended-early flag is closed as unfinished (it was closed mid-run, D51). Its current step becomes partly done.
4. **Clean-up.** `setLevel`/`saveSetLevel` are removed from `ExerciseHistoryRepository` once nothing calls them (coordinate with R3). "Delete all my data" clears routines and runs too.

**Tests.** Contract tests on both stores: save and reload a routine, delete, runs with every outcome, an unfinished run closed on start, migration from schema 8 with data kept, and delete-all leaving nothing. Each new test is shown failing on a planted bug.

**Changed in R2 (developer's decision, 8 Dec).** Schema 9 keeps `exercise_set_levels` unchanged instead of dropping it: `setLevel`/`saveSetLevel` still have callers (`set_offer.dart`), and without the table the SQLite set level would be lost until R3. R3 removes the callers and drops the table in migration 10.

**As built (R2).** Step indexes in `routine_steps` and `run_steps` count from 0, as in `Routine`. A run closed as unfinished on app start has the ended-early flag and no finish time (`RunStatus.unfinished`); `SqliteUserDataStore.open()` closes them. A step's outcome holds an entry id only when the runner records it; a step cut short by closing the app is partly done with no entry. The store cannot tell a step that was started from one still at its change-over, so closing the app at a change-over also leaves that step partly done (R1's `EndEarly` there gives not reached); R3 may add a started time to `run_steps` in migration 10 if the developer wants them told apart. The dose columns' `CHECK`s repeat the D52 limits.

**Done when.** `flutter test` passes.

---

## R3 Routine runner, change-over, pause, routine summary

**Priority.** P0. **Needs.** R1, R2, U1. **Lane.** routines.

**Mockups.** `ChangeOver.html`, `RoutineSummary.html`.

**Read first.**
- `lib/features/coaching/coaching_run.dart` (`CoachingRunController`: set → summary → rest → next set)
- `coaching_run_screen.dart`, `coaching_screen.dart`, `live_top_bar.dart`
- `lib/app/router.dart` (`coachPattern`)
- the D29 other-side flow (`otherSide`)

**From R1 and U1 (8 Dec, PRs #62, #63).**
- Every `RoutineRun` opens at `ChangeOver(0)`. For a single exercise the runner sends `StartStep` at once, so no change-over shows (RO-1, requirements section 4).
- `SkipStep` is allowed at a change-over, and while exercising only before any set is stored. The machine cannot see stored sets: the runner must enforce this, with a test.
- `EndEarly(entryId)` while exercising makes the step partly done; at a change-over the step is not reached. `EndEarly` with an entry id at a change-over (or a paused change-over) must **throw a `StateError`**, not be ignored (developer's decision, 8 Dec): it can only come from a runner bug, so it should fail loudly in tests. Change `routine_run.dart` and its tests (shown failing on a planted bug) as part of R3.
- Rep rows and rep bars sit on white (or a white inset on a grey panel): the amber dashed line is 3:1 on white but 2.9:1 on the grey row. `labelMedium` stays 13 pt (the live screen's large-text test). Widget APIs: `docs/visual-design-spec.md` section 8.

**From U2 (8 Dec).**
- `CoachingRunScreen` takes `dose` (sets, reps or hold, rest) instead of reading the stored set level; the coach route passes the `Dose` in `extra`, or the default dose. The set-offer invalidate in the run is still there for step 7.
- The shell is a `StatefulShellRoute.indexedStack` (Home + About, Exercises, History). Coaching and anything full screen go on the root navigator, as `/coach/:id` does, so no tab bar shows.

**Do.**
1. **`RoutineRunController`** (Riverpod) drives R1's state machine and chains one `CoachingRunController` per step at that step's dose. It stores each step through R2. A single exercise uses the same controller with a one-step routine.
2. **Change-over screen** (between steps, and before the first one):
   - "Exercise n of N", progress segments and an End routine button.
   - "Up next" with the exercise name, its dose and its figure inside the rest ring. The ring counts down the next exercise's rest (D52); before the first step there is no countdown. *(Superseded by D58 and H1: the rest runs on the last set summary; the ring frames the figure only.)*
   - The turn card when the camera view changes (from `viewChanges`, with the side that should face the phone), and one "Then …" line naming the exercise after it.
   - Skip and Start now. When the countdown ends, setup for the next exercise opens (the existing camera-setup guidance).
3. **Pause.**
   - A pause button on the live coaching screen opens a pause sheet: Resume, Skip this exercise, End routine. The camera stops while paused.
   - Leaving the app (lifecycle paused) does the same.
   - Resuming re-runs setup before counting again.
4. **End early and skip.** End routine asks for confirmation, then goes to the routine summary with the remaining steps not reached. Skip marks the step skipped and opens the next change-over.
5. **Set summary.** Remove "How did that feel?" (D52); keep the rep row and the stop note. After the last set of a step, continue to the next change-over, or to the routine summary after the last step. For a single exercise, the final set summary is the end of the run (no routine summary).
6. **Routine summary:**
   - the routine name and finish date;
   - exercises done out of the total, sets and reps;
   - per exercise, a rep row of reps without and with a form cue, or "Skipped";
   - the most frequent cue (count only);
   - the stop note;
   - Done, which goes back to Home.

   No grade, score or praise (NF-6). Copy guard.
7. **Remove D30's set offer** from the app (`set_offer.dart` and its uses), then `SetProgression`'s offer functions in `coach_core`.
8. **Drop the set levels (from R2).** Remove `setLevel`/`saveSetLevel` from `ExerciseHistoryRepository`, both stores and their tests, and add migration 10 to `SqliteUserDataStore.migrations` that drops `exercise_set_levels` (D52), with a contract test upgrading a schema-9 database with its data kept.

**Tests.**
- Widget tests for:
  - a two-step routine end to end with a fake pose stream;
  - skip, end early, pause and resume;
  - leaving the app;
  - a view change showing the turn card;
  - a one-step routine ending on the set summary;
  - text scale 2 and 3;
  - accessibility guidelines.
- Each new test is shown failing on a planted bug.

**Device check (developer).** Run a 3-exercise routine with a view change. Skip once, pause once, and leave the app and come back. Then close the app mid-run and reopen it: the run shows as unfinished in History once R5 lands, or in the stored data before that.

**Done when.** `flutter analyze` and `flutter test` pass and the device check is done.

**As built (R3, 8 Dec).**
- `RoutineRunController` (`lib/features/routines/run_controller.dart`) is keyed by a `RoutineRunRequest` (routine, its catalogue exercises, preset id, single or not). `/run` takes the request in `extra`; `/coach/:id` wraps its dose in a one-step request, so a single exercise runs through the same controller. `CoachingRunScreen` is replaced by `StepRun`, one per step, at the step's dose.
- `EndEarly` with an entry id at a change-over, paused or not, throws a `StateError` in `RoutineRun`.
- `RoutineRunSummary` (`coach_core/lib/routines/run_summary.dart`) builds the routine summary's counts from the routine, its outcomes and the stored entries. The most frequent cue counts reps per (exercise, rule), once per rep; a tie goes to the cue given first.
- Set offer removed: `set_offer.dart`, `SetOfferCard` and `SetProgression` are gone; `FeelRating` stays (`rules/feel_rating.dart`) so old entries with a rating still load. `rateEntry` is still in the repository but nothing calls it. Migration 10 drops `exercise_set_levels`; `setLevel`/`saveSetLevel` are removed.
- Session's own calls, open to the developer:
  - Once a set of the step is stored, the pause sheet's second action reads "Next exercise" (or "Finish routine" on the last step) instead of "Skip this exercise": the step ends partly done with its entry (R1's skip rule).
  - A single exercise's pause sheet has Resume and End exercise only; a single exercise keeps its old Back behaviour, while Back in a routine pauses. Android Back on a step's last set summary moves on, as Done does: both PopScopes are told, so the runner ends the step even if it was just paused.
  - No countdown at a change-over whose step has 0 s rest, as before the first step.
  - Ending or skipping from the pause sheet does not store the set in progress.
  - A step whose saves all failed is recorded as skipped, since `StepDone` needs an entry; the routine summary says saving failed. To confirm: R1 could instead allow partly done without an entry.
  - Leaving a single exercise with Back while it is being coached stores the run ended early, the step partly done with no entry (R1).
  - The run pauses when the app is hidden or paused, not when it is only inactive (the camera permission prompt and Control Center make it inactive).
  - Countdowns (change-over and rest) read the run's paused state on each tick, so they stop while the app is hidden and draws no frames. A set in a routine goes back to setup with the camera off as soon as the app is hidden, so coming back does not restart the camera under the pause sheet.
  - The pause sheet's scrim does not dismiss it. `/coach/:id` builds its one-step request once, so a router rebuild cannot start a second run.
  - Step 0 shows no turn card (`viewChanges` starts at step 1); the exercise screen's setup steps say how to face the phone.
- iPhone check: dev tools has a sample routine (wall slide, split squat, wall slide) to start a routine before R4; it needs a debug `flutter run`, since release builds have no dev tools.

---

## R4 Home, routine builder and presets

**Priority.** P0. **Needs.** R2, R3, U2. **Lane.** routines.

**Fit tests (from U3, 8 Dec, PR #72).** Flutter's test font draws every glyph as a square as wide as the font size, so a "fits 390 × 844 without scrolling" check with it overstates text width (U3's disclaimer measured 155 pt too tall with it and fit with Manrope). For that check, load Manrope with `FontLoader` and set the iPhone safe area (`FakeViewPadding(top: 47, bottom: 34)`), as `test/app/u3_screens_test.dart` does (`_loadManrope`, `_iPhoneSafeArea`; move them to `test/support/` if a second file needs them). Large-text checks can keep the test font.

**Mockups.** `Main.html`, `RoutineBuilder.html`, `DoseSheet.html`.

**From R1 and U1 (8 Dec, PRs #62, #63).**
- `PresetCatalogue.available` leaves a preset out if an exercise is unknown, not in the home catalogue, or its dose kind (reps or hold) does not match the exercise. The last rule is R1's addition.
- Default dose: sets from the catalogue's optional `dosage.sets` (1 if missing); rest from the global `timing.restSecondsBetweenSets` (30 s). There is no per-exercise rest in the catalogue.
- Use U1's widgets (`docs/visual-design-spec.md` section 8): `ValueStepper` takes its limits from `DoseLimits`; `FigureListRow` has a 56 pt tile, so pass a `PoseFigure` of about 44 pt. Old cards keep a thin edge until the screen using them is restyled.

**From U2 (8 Dec).**
- Dose sheet: `showDoseSheet(context:, exerciseName:, initial:, defaultDose:, removeLabel:)` in `lib/features/exercise/dose_sheet.dart` returns `DoseChosen(dose)`, `DoseRemoved` (only with `removeLabel`) or null when dismissed. `doseText` and `doseSpokenText` in `dose_text.dart` give the short and spoken forms.
- Pick mode: `context.push<String>(Routes.pickExercise)` opens the Exercises list full screen and pops the chosen exercise id (null on Close).
- Add to routine: pass `onAddToRoutine` to `ExerciseScreen` (from the `/exercise/:id` route in `router.dart`); the button shows only when it is set.
- Home still shows each card's sets from the stored set level (`home_screen.dart`), while the exercise screen opens at `Dose.defaultFor` (D52), so a card can say 2 sets and the screen 1 × 10. Home's History button pushes History onto the Home tab's stack, which the History tab now duplicates. Both go when Home is rebuilt here (fyp-reviewer, U2).
- A dose passed to `/coach/:id` must match the exercise's kind (reps or hold); a mismatch is ignored and the default used, with a test.
- Change text weights with `style.withWeight(...)` (`app_theme.dart`), never `copyWith(fontWeight:)` alone: Manrope is one variable font, and only the weight axis changes what is drawn. `test/app/theme/weight_axis_test.dart` checks the gallery and the shell.

**Do.**
1. **Home tab.**
   - **Title:** today's weekday, the date, and "n sessions this week" (finished runs this week). The About button sits in the top right.
   - **Week strip:** Monday to Sunday. A day with a finished run is a blue circle; today has a blue ring. It is a count only, with no streak, and nothing is lost when a week is missed.
   - **Routine card:** the most recently run routine, with "Last run …", its exercise count and total sets, a figure of its first exercise, and Start. With no runs yet it shows the first preset.
   - **Presets:** a row of cards that scrolls sideways.
   - **My routines:** a list with a "+ New" button.
   - Everything fits above the tab bar on a 390 × 844 phone with two saved routines; with more, the list scrolls.
2. **Routine builder** (new and edit).
   - **Name:** a serif underlined field.
   - **Steps:** grouped by camera view, with "Then turn side-on" (or "Then face the phone") dividers from `viewChanges`. Each row has a drag handle, a figure tile, the name and the dose.
   - Tapping a row opens the **dose sheet** (shared with U2), which has Remove from routine.
   - **Add exercise** opens the Exercises tab in pick mode.
   - **Save routine.**
   - Editing a preset saves a copy as the user's own routine.
   - Deleting a routine needs a confirmation.
3. **Presets content** (`assets/routines/presets.json`). Claude drafts, the developer approves in the PR. A first draft, using only exercises that exist when R4 lands; each E module adds its exercise where marked:
   - **Upper body:** wall slide 2 × 10 · 30 s; arm raise W to V 2 × 10 · 30 s (E2); push-up 2 × 8 · 45 s (E3).
   - **Lower body:** squat 2 × 10 · 45 s (E1); split squat 1 × 10 each leg · 30 s; standing hip abduction 1 × 10 each leg · 30 s (E4).
   - **Full routine:** every shipped exercise, front-view ones first, then side-view ones, 1 set each.
   - Doses are taken from `docs/content/dosage-research.md` and are within D52's limits. Each preset's `source` says so.
4. **Starting a routine** from Home or the builder goes to R3's first change-over.

**Tests.**
- Widget tests: Home with no runs, one run and many routines; the week strip across a week boundary; build, save, edit and delete a routine; a preset copy; the dose sheet limits.
- Preset parsing against the real asset.
- Layout at 390 × 844 with no overflow; text scale 2 and 3; accessibility guidelines.

**Device check (developer).** Build a routine from scratch, run it, and see Home update.

**Done when.** `flutter analyze` and `flutter test` pass and the device check is done.

**As built (R4, 8–9 Dec, PR #74).**
- Developer's decisions, 8 Dec:
  - A preset card or a My routines row opens the routine in the builder; only the routine card on Home starts a run directly.
  - With no unsaved change, the builder's main button is Start, which goes to R3's first change-over. Once anything changes it is Save routine, which saves and returns to Home. A new routine shows only Save. Nothing unsaved ever runs.
  - A preset opens under its own name. A change is saved as a new routine of the user's own, named "`<preset> (copy)`" unless the name was changed; the preset never changes.
  - Home's count and week strip use **finished** runs with a saved set, single exercises included (#97). The routine card shows the most recent run (any end state) of a routine still stored or a preset still offered. It passes over single exercises and deleted routines, and with none shows the first preset ("Preset" in place of "Last run").
  - All three presets ship now: Upper body and Lower body have one step each until E1–E4 add theirs (marked in the file's `source`).
  - The exercise screen's Add to routine (U2) stays hidden: exercises are added from the builder only.
- Session's own calls, open to the developer:
  - Cancel with unsaved changes asks "Discard your changes?"; Delete asks "Delete this routine?" and keeps its runs (R2). Delete is in the builder's top bar for a stored routine.
  - Home's "See all" (mockup) is left out: three presets fit the sideways row.
  - The "Add exercise" outline is solid, not dashed.
  - The builder's group header names the first camera view ("Facing the phone", "Side-on to the phone") with the whole routine's size; "Then turn side-on" / "Then face the phone" mark each change (`stepViewChanges`, a step-list form of R1's `viewChanges`).
- Code: `coach_core` `WeekActivity` and `lastRoutineRun` (`routines/week.dart`) and `RoutineDraft` (`routines/routine_draft.dart`); app `lib/features/home/home_screen.dart`, `home_text.dart`, `presets_provider.dart`, `lib/features/routines/builder_screen.dart`, `routine_start.dart`. Routes `/routines/new`, `/routines/:id`, `/presets/:id` sit above the shell.
- Home reads `savedRoutinesProvider` and `storedRunsProvider` (`history_providers.dart`). The runner invalidates the runs when a run starts and ends (`run_controller.dart`, one line each); the builder invalidates the routines after save and delete; delete-all invalidates both.
- The copy guard now also scans `assets/routines/` (preset names).
- Layout: with two saved routines, Home fits above the tab bar at 390 × 844 with the iPhone's safe areas, measured with Manrope loaded in the test (about 10 pt to spare). The test font draws every glyph a full em wide, so the fit cannot be checked in it.
- For later modules: the old Home's `BodyPartCard` and `ExerciseCard` (`lib/app/widgets/cards.dart`) are no longer used by any screen (U3 can remove them). The Exercises tab row reads its "Last time" line with the "·", where the old Home card read it as a comma (U2's row; R5 or U3). R7 can reuse `RoutineDraft.move` and the builder's `ReorderableListView`.
- Developer's approvals, 9 Dec: the copy guard scanning `assets/routines/`; the two invalidation lines in `run_controller.dart` (R3's file); the three presets and their doses as drafted (still `provisional`). The session's own calls listed above were not separately approved; the developer's iPhone check of all of them passed.
- Review fixes (fyp-reviewer, 8 Dec): a stored routine whose step names an exercise no longer in the library sends `/routines/:id` (and a preset's route) to Home instead of crashing (test in `builder_test.dart`); the name field counts runes, as `Routine` does, so any name it takes can be saved; Home waits only for the first load, and a refresh keeps the old list on screen.
- Known, not fixed: two copies of one preset can share a name ("Upper body (copy)" twice; `Routine` allows duplicates); Home's weekday, date line and week strip do not roll over past midnight while the app stays open (they are read at build time); `lastTimeText`'s `spoken` parameter is unused, so the Exercises row reads "·" aloud (see the line above; R5 or a U-module).
- iPhone check (developer, 9 Dec, release build): all 22 checks passed (Home fit and large text, builder for a new, a saved and a preset routine, runs from the routine card, Home updating after a finished, an ended-early and a single run, delete-all). **Install with `flutter run --release`, not `flutter install`:** `flutter install` uninstalls the app first and wipes its data (it did on 9 Dec), which loses the existing data R5's and C1's checks need.
- For tests in later modules: R4 moved every navigation to an exercise through the Exercises tab (`openExerciseFromLibrary` in `test/support/test_content.dart`). The Exercises list builds rows lazily, so at large text a row below the fold does not exist until scrolled to; the helper uses `scrollUntilVisible` on `exercises_list` (U3's text-size tests failed without it once merged). Use the same for any lazily built list. Stored routines and runs for tests: `test/support/routine_data.dart` (`testStep`, `storeRoutine`, `storeRoutineRun`).
- For E1–E4: Upper body and Lower body get their new exercises in `assets/routines/presets.json` (update its `source`). `test/features/home/presets_asset_test.dart` pins each preset's steps and doses, so it fails on purpose until updated with the new drafted doses; Home's fit test assumes three presets in the sideways row.
- For R7: both places that start a run build the request with `routineRunRequest` (`lib/features/routines/routine_start.dart`) and push `Routes.run`: Home's routine card (`home_screen.dart`) and the builder's Start (`builder_screen.dart`). A "Ready" screen goes between these and `Routes.run`.

---

## R5 History: Routines and Exercises views

**Priority.** P1 (cut 4th). **Needs.** R2, R3, U1. **Lane.** routines.

**Fit tests (from U3, 8 Dec, PR #72).** Flutter's test font draws every glyph as a square as wide as the font size, so a "fits 390 × 844 without scrolling" check with it overstates text width (U3's disclaimer measured 155 pt too tall with it and fit with Manrope). For that check, load Manrope with `FontLoader` and set the iPhone safe area (`FakeViewPadding(top: 47, bottom: 34)`), as `test/app/u3_screens_test.dart` does (`_loadManrope`, `_iPhoneSafeArea`; move them to `test/support/` if a second file needs them). Large-text checks can keep the test font.

**From U3 (8 Dec, PR #72).** `delete_all_data.dart` now passes `primaryConfirm: true` to `showAppDialog`, so Delete is the black main button; a test in `u3_screens_test.dart` checks it at that call site. Keep it if History's delete-all moves. About opens from Home, not History.

**From R4 (9 Dec, PR #74).**
- `history_providers.dart` now has `savedRoutinesProvider` and `storedRunsProvider` (R4 added them in R5's folder); the Routines view can read runs from `storedRunsProvider`. The runner invalidates it when a run starts and ends, the builder invalidates `savedRoutinesProvider`, and `delete_all_data.dart` invalidates both: keep that if delete-all moves.
- Home counts only **finished** runs with a saved set (any kind, single exercises included, #97) for "n sessions this week" and the week strip (`WeekActivity` in `coach_core`); keep History's wording consistent with that.
- The Exercises row's "Last time" line reads "·" aloud (`lastTimeText`'s `spoken` parameter is unused); fix it here if the Exercises view reuses it.
- Tests: Home has no History button any more; reach History with the `tab-History` tab. Stored routines and runs for tests: `test/support/routine_data.dart` (`testStep`, `storeRoutine`, `storeRoutineRun`). A lazily built list needs `scrollUntilVisible` before a tap at large text (see `openExerciseFromLibrary`).
- iPhone check: install with `flutter run --release`, not `flutter install`, which uninstalls first and wipes the data this check needs.

**Mockup.** `History.html`.

**From U1 (8 Dec, PR #63).** Rep rows and rep bars sit on white, or a white inset on a grey panel, as the History mockup draws them (the amber dashed line is below 3:1 on the grey row). `muted` text only on the white page; on grey rows use the secondary colour. Old cards keep a thin edge until restyled here.

**Do.**
1. A Routines / Exercises segmented toggle that remembers the last choice. The choice is a display setting only.
2. **Routines view:** grouped by week ("This week", "Last week", then by date range). Each run is a row with the routine name, the date, and "n of N done", "ended early" or "unfinished". Expanding a run shows its steps with dose and a rep row, or "Skipped". A single exercise run shows as its exercise name.
3. **Exercises view:** today's History by exercise (M10), restyled.
4. A legend for the rep row. "Delete all my data" at the end of the list.

**Tests.** Widget tests for both views, with the same data, every outcome and empty states. Accessibility guidelines.

**Done when.** `flutter test` passes and the developer has seen it on the iPhone.

---

**From R6 (9 Dec).** A set coached on both sides is one `CompletedSet` with its right side in `secondSide` (own reps, hold time and form events; `allReps`, `allHeld`). `ExerciseEntry.totalReps`/`cleanReps`, Last time, the chart's counts and the routine summary already count both sides. R6 changed no History screen (developer's decision): an entry's set list shows the first side only until R5 shows `secondSide`, e.g. a second rep row under the side's name, as the set summary does (`rep-row-left`/`rep-row-right`). No shipped exercise is two-sided yet, so nothing in History has one before E4.

**From R7 (9 Dec, PR #76).** A run can be in a different order from its stored routine (Ready, "Save this order" off). The run keeps its own steps (`StoredRun.steps`, from the run's `Routine`): show a run's steps from the run, never from the stored routine of that id. Saving an order on Ready re-saves the routine, which changes its "most recently saved" place in My routines.

**Done (9 Dec, PR #77), checked on the iPhone.** History has a Routines / Exercises toggle (`SegmentedToggle`), remembered across restarts (`SettingsRepository.loadHistoryView`/`saveHistoryView`, key `history.view`) and reset by delete-all. Routines view (`lib/features/history/routines_history.dart`): runs grouped by Monday-to-Sunday week (`groupByWeek` in `coach_core/lib/history/run_groups.dart`), "This week", "Last week", then one group per week headed by its dates; each run a tile with "n of N done[, k skipped]", "ended early, …" or "unfinished, …", expandable to its steps with dose and the compact `RepBar`, or "Skipped", "Not reached", "Ended before a set was saved". Exercises view: M10's content restyled. Legend, then "Delete all my data" at the end. Dev tools gained "Add sample history" (`sample_history.dart`, debug builds only) for the iPhone check.
- **Developer's decisions:** the toggle survives restarts; expanded steps use the mockup's compact bar; older runs one group per week, headed by its dates; the Exercises view keeps all of M10's content.
- **Developer's decision (9 Dec, PR #83): the Routines view lists only runs with at least one saved set** (`shownInHistory` in `routine_run_repository.dart`: over, and a step has an entry). Hidden, not deleted (developer chose this over deleting, after the trade-offs: deleting would have changed R4's Home and about 25 tests three days before the sprint ends). A run that never saved a set (every step skipped, End routine or the app closed before a set ended) stays stored; D59 and #97 later changed Home. An all-skipped run contributes nothing to the weekly totals. A set cut off mid-set is never saved (sets are stored when they end), unchanged. `runLineText`'s one-step "skipped", "not started", "ended before a set was saved" and "0 of N done" are no longer reached from the list, kept on purpose; dev tools' sample history seeds two runs that are now hidden. Any new place that lists runs for History uses `shownInHistory`.
- **D57 (9 Dec, PR #84), checked on the iPhone:** a single exercise started from the Exercises page is listed only in the Exercises view, not the Routines view. Runs store `single` (schema 12, `StoredRun.single`, `startRun(..., single:)`, checked by `checkSingle`); `shownInHistory` also needs `!run.single`. Runs from before schema 12 were backfilled from their shape and name (one step, no routine or preset, named after its exercise). Home still counts single exercises. A new caller of `startRun` for a single exercise passes `single: true`; the test helper `storeRunWithSteps` takes `single`.
- **Session's calls, open to the developer:** runs in progress are hidden; runs start collapsed; "done" counts steps with a saved set, as the routine summary does; a one-step run shows its reps rather than "1 of 1 done"; the legend shows only with data; old "How it felt" ratings still show in the Exercises view (D52 dropped the question).
- **Files outside R5's area:** `settings_repository.dart` (U3) and `shared_preferences_settings_repository.dart` (R2) for the toggle; `history_flow_test.dart` and `accessibility_test.dart` open the Exercises view first (no assertion changed); `dev_tools.dart`.
- **Not done: R6's note (above).** R5 was built before R6 merged. The Exercises view's set list shows a two-sided set's first side only, and the Routines view's step line names "Left" for a two-sided step while counting both sides. No shipped exercise is two-sided before E4, so it needs fixing before E4 ships.

## R6 Second side of a per-side exercise coached on camera

**Priority.** P1 (cut 6th). **Needs.** R3. **Lane.** routines.

**From U3 (8 Dec, PR #72).** U3 rebuilt `_SetupStep` and `_CameraDeniedStep` in `coaching_screen.dart` on `NotePage`/`NoteRow` (`lib/app/widgets/note_page.dart`); a setup step for the second side should use the same. `NotePage` keeps its action pinned at large text; only the disclaimer sets `actionScrollsAtLargeText`. Existing tests tap "I'm set up" without scrolling and rely on that.

**From R4 (9 Dec, PR #74).** R4 added three lines to `run_controller.dart` (R3's file, approved by the developer): `_container.invalidate(storedRunsProvider)` after `startRun`, `finishRun` and `endEarly`, through a `ProviderContainer` captured in `build`, so Home refreshes after a run. Keep them; `home_screen_test.dart`'s runner-refresh test fails without them.

**Why.** D53: per-side exercises are coached on both sides on camera. The split squat's right leg stays self-paced (D29) until M13 passes; this module is for new per-side exercises (standing hip abduction, E4) and any later one.

**Do.**
1. A per-side exercise's JSON says which sides are coached (`"coachedSides": ["left", "right"]`, default `["left"]` with a self-paced right side, as the split squat has today).
2. With both sides coached, a set coaches the left side, shows a short "Switch to your right side" change-over (with a turn card if the camera view needs it), then coaches the right side. Each side has its own rep row; the set counts as done when both sides reach their target.
3. Rules that name a side use the side being coached. Mirroring stays in the adapter (`CLAUDE.md`).

**Tests.** `coach_core` unit tests for the side switch; a widget test with a fake two-sided exercise defined only in test data; the split squat unchanged (regression).

**Done when.** `dart test` and `flutter test` pass.

**Done (9 Dec, PR #78).** `SetSides` (`coach_core/lib/routines/set_sides.dart`) decides the side order and when a set reaches its target; `CompletedSet.secondSide` holds the right side; schema 11 stores a row per side; the change-over is `_SwitchSideStep` in `coaching_screen.dart` (`CoachingStep.switchSide`, `CoachingController.startSecondSide`).
- **Developer's decisions (9 Dec):** one storage row per side; side selectors `coached`/`uncoached`; a hands-free change-over (counting waits for the framing check); `coach_core` counting only, no History screen change.
- **Session's calls, open to the developer:** the change-over lasts 5 s (`CoachingUi.switchSideFor`, reading time, not clinical); the two-sided summary heading is one line ("10 reps each side", "Left 10 · Right 8"); `coachedSides` may only be `["left"]` or `["left", "right"]`; a side view's `setup.nearSide` must be `left` when the file names `coachedSides`; a second side's start time is the first side's end (the change-over belongs to the set); the routine summary line says "(left and right sides)" for a two-sided step.
- **Behaviour changes:** a split squat step ended before its right side was answered now counts as not done (RO-4's wording; before, done). A front-view per-side exercise with one coached side now gets the self-paced other-side step too (before, side views only); none ships.
- **Files outside R6's area**, needed by the storage decision: `lib/platform/storage/` and `exercise_history_repository.dart` (R2), `run_text.dart`. The repository interface gained `addSecondSide`, so any new fake of it needs one.
- **Not checked at load:** a file with `coachedSides` on an exercise whose catalogue entry is not `perSide` fails only when it is coached (`SetSides.of` throws, shown as "Could not load the exercise"); the home content gate does not compare them. E4 sets both.
- **Known and kept:** in a single-exercise run, Back on the change-over leaves the run with the left side stored and the right side lost, as Back on the setup and live steps does.
- **R7's note below:** R6 added no field to `RoutineRunRequest` or `RunExercise` (the step's exercise and `perSide` reach `CoachingRunArgs` from the existing `RunExercise`), so Ready needs no change.
- **Found (tests):**
  - In a debug or test build the set summary ends with the frame-rate report (about 240 pt + 16 pt padding); a release build does not show it, so a summary fit test must take it off (`second_side_test.dart` does).
  - With Manrope loaded, `textContrastGuideline` reads the rep markers' digits at 3.19:1, though their colours are about 5:1 (`cueMarkerText` on white, a checked token pair): anti-aliasing. Run guideline checks before Manrope is loaded in a test file (the font stays loaded for the rest of the file) and fit checks with it.
  - `WidgetsBinding.instance.lifecycleState` is null in widget tests: treat null as in front, or timers that wait for the app to be in front never run.
  - Pumping a second `ProviderScope` in the same `testWidgets` keeps the first one's container and overrides: one scenario per test.

---

**From R7 (9 Dec, PR #76).** Ready builds a new `RoutineRunRequest` in `_start` (`lib/features/routines/ready_screen.dart`) from only `routine`, `exercises` (looked up by exercise id) and `presetId`. If R6 adds a field to `RoutineRunRequest` or `RunExercise`, carry it there too, or Ready will silently drop it for every routine of more than one step. Ready reaches the run with `pushReplacement(Routes.run, …)`.

## R7 Reorder before start

**Priority.** P1 (cut 5th). **Needs.** R4. **Lane.** routines.

**From R4 (9 Dec, PR #74).** Two places start a run, both by building a request with `routineRunRequest` (`lib/features/routines/routine_start.dart`) and pushing `Routes.run`: Home's routine card (`_RoutineCard` in `home_screen.dart`) and the builder's Start (`builder_screen.dart`; shown only when nothing is unsaved). The Ready screen goes between those and `Routes.run`. Reuse `RoutineDraft.move` and the builder's `ReorderableListView` with `onReorderItem` (`onReorder` is deprecated). A preset run passes its `presetId`; "Save this order" must stay off for a preset (a changed preset is saved as a "(copy)" in the builder).

**Do.** Starting a routine from Home opens a short "Ready" screen: the list with drag handles and Start. A changed order is used for this run; a "Save this order" switch, off by default, writes it back to the routine (presets are never changed). If cut, Start goes straight to the first change-over and order is changed in the builder only.

**Tests.** Widget tests for reorder, run order and saving or not saving the order.

**Done when.** `flutter test` passes.

**Done (9 Dec, PR #76).** `RoutineReadyScreen` (`lib/features/routines/ready_screen.dart`) on `Routes.ready`; both starts call `startRoutineRun` (`routine_start.dart`).
- **Developer's decisions (9 Dec):** Ready opens from Home's card *and* the builder's Start; a one-step routine skips it and goes straight to the run; a preset shows no switch, only a note ("This order is for this run only. To keep a new order, change the preset in its builder to save your own copy."); if saving the order fails, a snackbar shows and the run does **not** start.
- **Session's calls, not put to the developer one by one:** the order is saved when Start is tapped, not when the switch is turned on, and only if it changed; Cancel discards the order and the switch; the switch is not remembered between runs; Start replaces Ready with the run (`pushReplacement`), so Back never returns to Ready; doses cannot be changed on Ready (D52, that is the builder's job); there is no Ready mockup, so it follows the builder's style (title "Ready", hint "Drag to change the order for this run", switch subtitle "Use it next time too"). Saving the order updates the routine's saved time, so it moves to the top of Home's My routines.
- **Refactor:** the builder's step row, "Then turn" line, top bar and `viewLabel` moved to `lib/features/routines/routine_widgets.dart` (`StepRow`, `TurnLine`, `RoutineTopBar`); `StepRow.onTap` is optional (no chevron, not a button, without it). Ready's Cancel reuses the key `builder_cancel`.
- **Found:** in a widget test, a drag by the handle 20 px past the last row reorders in the builder but not on Ready; 60 px does. Ready's list has an empty footer (padding) when the actions are pinned; the cause was not pinned down. `ready_test.dart` drags 60 px. On the iPhone (9 Dec) a short drag just past the last row reorders: no change needed.
- **Tests changed as planned:** four existing tests now pass through Ready (`home_screen_test` saved-routine run, `builder_test` Start for a saved routine and for a preset, `router_test` route count 13 → 14); their run-request assertions are unchanged.

---

## U1 Theme v2, fonts, shared widgets, pose figures

**Priority.** P0. **Needs.** R0 (D54). **Lane.** UI.

**Mockups.** `Style.html` for tokens; every board for components.

**Read first.** `lib/app/theme/tokens.dart` and the theme, the colour-literal guard and the contrast test, `docs/visual-design-spec.md`, `packages/coach_core/lib/demo/demonstration_clip.dart`, `lib/features/exercise/demonstration_player.dart`.

**Do.**
1. **Tokens.** Replace B3's colours with D54's:
   - page #FFFFFF, detail page #F4F5F7, row #F3F4F6, ink #0C0D10, secondary #5B616B, muted #6E747D;
   - lines #D5D8DD, dividers #EDEEF0 and #E3E5E8;
   - accent #2B59D6 and its tint #EAF0FD;
   - amber kept for form cues (`cueMarkerLine` #D97706).

   The camera, skeleton and recording colours stay as they are. Radii: rows 16, cards 20, buttons fully round. Icons 18 px, stroke 1.5.
2. **Fonts.** Bundle Newsreader (OFL, regular and medium, with its licence) next to Inter; remove Space Grotesk and its licence. Add a text theme with a serif style for names and notes. Tabular figures for numbers.
3. **Shared widgets** in `lib/app/widgets/`:
   - the black main button and the grey secondary button;
   - the grey list row with a figure tile and a chevron;
   - the segmented toggle with a tick;
   - the stepper (− value +, limits greyed);
   - the bottom sheet frame;
   - the rep row (blue for reps without a form cue, amber dashed for reps with one);
   - the floating tab bar (selected tab is a blue pill with a white label; never colour alone: label weight changes too).
4. **Pose figure.** A widget that draws a stick figure from one frame of an exercise's demonstration clip: ink limbs, the far limb grey, the head as a filled circle, fitted to its box. Each exercise names its figure frame in its demonstration source (default: the frame where the rep driver is furthest from its top level). Used for list tiles, the routine card, the exercise screen and the change-over.
5. **Update `docs/visual-design-spec.md`:** a v2 section with the D54 tokens; B3 marked replaced.

**Tests.** The contrast test covers every new text and background pair (at least 4.5:1, NF-14). The colour-literal guard still passes. Widget tests for each shared widget (states, limits, semantics) and size checks without golden images. The pose figure draws from a test clip and returns an empty box for a clip with missing joints.

**Done when.** `flutter test` passes; the developer has looked at a widget gallery screen (dev tools) on the iPhone for fonts and colours.

---

## U2 App shell: tab bar, Exercises tab, exercise screen with the dose sheet

**Priority.** P0. **Needs.** U1. **Lane.** UI.

**Mockups.** `Exercises.html`, `ExerciseDetail.html`, `DoseSheet.html`.

**One font, Manrope (D56, 8 Dec).** Replace Inter and Newsreader with Manrope (OFL, Google Fonts' variable font) for every text style, including `SerifText` (names 600 with tight letter spacing, notes 400) and the live numbers. Remove the Inter and Newsreader files, their licences and `pubspec.yaml` entries, update About's font credit and its test, and the widget gallery. **First** check that Manrope has tabular figures (the `tnum` feature) for the rep count and countdowns; if it does not, stop and ask the developer. Manrope is wider than Inter: re-run the large-text tests, and if a layout breaks, ask before shrinking a style. The mockups still use Inter and Newsreader; D56 wins.

**Tab bar colour (D55, 8 Dec).** Restyle U1's `FloatingTabBar` here: a white bar (`#FFFFFF`) with a 1 px `#E3E5E8` edge, unselected icons and labels in ink (`#0C0D10`, weight 400); the selected tab stays a blue pill with a white 600-weight label. Update the `tabBar`/`onTabBar` roles, add the new pairs to the contrast test, and update the widget gallery. The mockups still draw the black bar; D55 wins. At the iPhone check, ask the developer whether the bar needs a soft shadow to stand apart from content scrolling under it.

**From R1 and U1 (8 Dec, PRs #62, #63).** The dose sheet's steppers take their limits from `DoseLimits`; the default comes from `Dose.defaultFor` (catalogue `dosage.sets`, 1 if missing, and the global rest). `FloatingTabBar` adds its own 24 pt inset and the bottom safe area. `muted` text only on the white page. Widget APIs: `docs/visual-design-spec.md` section 8.

**Developer's decisions in the U2 session (8 Dec).**
- **Start dose:** `CoachingRunScreen` takes an optional `Dose`, passed through the coach route's `extra`; without one it uses the default dose (`Dose.defaultFor`). The edit to R3's file is kept small. The exercise screen no longer shows the set offer; deleting `set_offer.dart` stays R3's step 7.
- **Add to routine:** left out of U2. The exercise screen has an `onAddToRoutine` hook; the button shows only when R4 sets it.
- **Manrope:** downloaded from the google/fonts repository (`ofl/manrope/Manrope[wght].ttf`, `OFL.txt`); it has `tnum`, which a test checks.

**Do.**
1. **Shell.** go_router `StatefulShellRoute` with three tabs: Home, Exercises and History. Each tab keeps its own stack. Until R4 and R5 land, Home and History show today's screens inside the shell. Coaching, the change-over and the summaries open full screen above the shell, with no tab bar.
2. **Exercises tab.**
   - Title and "Coached with your phone's camera".
   - Body-part filter chips from `assets/programme/home.json` (All, then each body part; the selected chip is blue with a tick).
   - A list of every library exercise: figure tile, name, default dose, camera view and the "Last time" line (HO-1 wording).
   - **Pick mode** (for R4's Add exercise) returns the chosen id instead of opening the exercise screen.
3. **Exercise screen.**
   - Back and pause-demonstration buttons.
   - A card with the name, the view and body part, and the demonstration in a tinted circle.
   - Phone, Works and Watches for rows.
   - The dose line with Change, which opens the dose sheet.
   - "Setup and how it's coached", which opens the setup steps and learn note.
   - The stop note, visible without a tap (HO-2).
   - Add to routine (choose a routine or a new one) and Start (RO-1).

   The dose set here is used for this run; the sheet's Reset goes back to the catalogue default.
4. **Dose sheet** (shared with R4): sets, reps or hold, rest, with steppers at D52's limits, plus Done and Reset.

**Tests.** Widget tests: tab switching that keeps each stack; filter chips; pick mode; the dose sheet limits; Start with a changed dose reaching coaching at that dose; the stop note visible; the layout at 390 × 844 with no overflow; text scale 2 and 3; accessibility guidelines. The architecture guards still pass.

**Done when.** `flutter test` passes; the developer has used the tabs on the iPhone.

---

## U3 Restyle the remaining screens

**Priority.** P2 (cut last). **Needs.** U2. **Lane.** UI.

**From U1 (8 Dec, PR #63).** U1 already changed About's font credit (and its test) to Newsreader, since Space Grotesk is gone; U2 changes it again to Manrope (D56). The delete-all confirm dialog kept its quiet buttons rather than a black main button (reviewer's call in U1); restyle it here if wanted.

**Developer's decisions in the U3 session (8 Dec).** No mockup covers these screens: they follow the Exercises tab's pattern, a white page with a heading, full-contrast text in grey rows and the black main button pinned at the bottom (`NotePage`). R6 had not started, so the setup step and the privacy note are edited in place. The camera-denied step is restyled too, and the delete-all dialog's confirm becomes the black main button (End routine's dialog is unchanged).

**Do.** Restyle the disclaimer, About (keeping the REHAB24-6 credit if an E module has added it), the camera-privacy note and the setup step to D54, using U1's widgets. The safety advice text is unchanged (`CLAUDE.md` hard rule). The live coaching screen keeps its dark look; only shared widgets it already uses change.

**Tests.** Existing widget tests pass; accessibility guidelines; copy guard.

**Done when.** `flutter test` passes and the developer has seen each screen on the iPhone.

---

## D1 Dataset and Python environment

**Priority.** P0. **Needs.** Nothing. **Lane.** data. **Nothing in this module enters the repository.**

**State on 8 Dec.** Done: files downloaded and MD5-checked, unzipped, venv and model set up, smoke run passed. Result and findings for D3 and D8 in `docs/progress.md` (log, 8 Dec).

**Do.**
1. Download into `~/Desktop/fyp-external-data/rehab24-6/raw/` from Zenodo record 13305826 and check each file's MD5 against the record: `Segmentation.csv`, `Segmentation.txt`, `joints_names.txt`, `2d_joints.zip`, `3d_joints.zip` and `videos.zip` (about 3.9 GB in all). Not needed: `2d_markers.zip`, `3d_markers.zip`. (Approved by the developer, 7 Dec.)
2. Unzip next to `raw/`. Write `~/Desktop/fyp-external-data/rehab24-6/README.txt` with the citation, the licence and "do not copy into the repository".
3. Set up a Python environment in `~/Desktop/fyp-external-data/venv` with `mediapipe` and `opencv-python-headless`. Download the MediaPipe Pose Landmarker **full** model and record its file name and version, together with the package versions, in the README.
4. Smoke run: one video through MediaPipe, 33 landmarks per frame.

**Done when.** Every MD5 matches, the smoke run works, and the README lists versions. Record the result in `docs/progress.md` (no paths to data other than the folder name).

---

## D3 Dataset converter

**Priority.** P0. **Needs.** R0 (split, exclusions), D1. **Lane.** data.

**Why.** Turn the dataset videos into the same landmark fixtures the app's tools already read, so `evaluate.dart`, `make_demo.dart` and the analysis tools work on other people unchanged.

**Read first.** `docs/content/external-reference-data.md` sections 1 and 2.2, `docs/requirements.md` 8.2 (fixture format, D11), `packages/coach_core/lib/fixtures/`, one recorded fixture in `packages/coach_core/test/fixtures/recorded/`, `lib/platform/pose/mlkit_pose_converter.dart` and `frame_geometry.dart` (image pixels, upright, mirroring, anatomical left), `Segmentation.txt`.

**Do.**
1. `tool/datasets/rehab24_6/convert.py` (in the repository; it only reads from and writes to `~/Desktop/fyp-external-data/`).
2. For each kept recording of Ex2 (Arm VW), Ex3 (push-ups), Ex4 (leg abduction), Ex5 (lunge) and Ex6 (squat), choose the camera with the view the app uses: front or side, from `cam17_orientation` and the cam17/cam18 mapping in `Segmentation.txt`. Push-ups need the **front** view (D53); if no camera films them from the front, record that and E3 uses the developer's takes only. Run MediaPipe Pose in video mode with the real frame timestamps, and write one fixture per recording.
3. **Match the app's conventions exactly:**
   - landmarks in image pixels, upright orientation;
   - the same joint names and order as `Joint`;
   - anatomical left as the app's fixtures store it: check how the developer's front-camera fixtures are stored after the adapter and match them (the dataset videos are not mirrored);
   - likelihood from MediaPipe's visibility, with the mapping written in the header;
   - z kept only for the side-view plausibility check.
4. **Header and labels (D11):**
   - the exercise (the app exercise id it stands in for) and the camera view;
   - `subject` as `rehab24-6:<person id>`, and `set` (`tuning` or `held-out`, from the pre-registration);
   - the source and the licence;
   - the leg used (`exercise_subtype`);
   - per rep, its first and last frame times and `correct` or `incorrect`.
5. **Route A** for D8: the same recordings' mocap 2D joints (from `2d_joints.zip`), written as a second fixture with only the joints both skeletons share and the mapping in the header.
6. A run report (in the data folder, not the repository): per recording, the number of frames, the share of frames with a pose, and the mean likelihood.

**Tests.**
- Every output file loads with `coach_core`'s fixture reader. Use a small Dart command or test run locally against the data folder, not in CI.
- One hand-checked frame per exercise: the session overlays the landmark positions on that video frame and looks at them (stored outside the repository).

**Done when.** All kept recordings are converted and load, the run report shows a pose in most frames, and the converter is merged.

---

## D5 `evaluate.dart` for dataset labels

**Priority.** P0. **Needs.** D3. **Lane.** data.

**Read first.** `packages/coach_core/tool/evaluate.dart`, `screen_candidates.dart`, `docs/evaluation/analysis-tool.md`, `packages/coach_core/lib/evaluation/`.

**Do.**
1. Read the dataset fixtures' labels: reps as time ranges, each correct or incorrect.
2. Match the app's counted reps to labelled reps by time overlap, not by script position. Report reps missed, extra reps, and recordings where matching fails (listed, not guessed).
3. `tune` refuses held-out subjects and takes, and `evaluate` refuses tuning ones, using the header's `set` (as today with take notes).
4. For a cue, the positives are the incorrect reps (D50). Report the catch rate (as a lower bound), the false-cue rate on correct reps, and Cohen's kappa with a CI, per subject and pooled.
5. Rep counting per recording: counted against labelled.
6. `screen` (candidate measurements) runs on tuning data only.

**Tests.** Hand-made fixtures for each new path (overlap matching, refusing the wrong set, positives from `incorrect`), each shown failing on a planted bug. The developer's own takes still give the same numbers as before (regression).

**Done when.** `dart test` passes and the tool runs on the dataset fixtures.

---

## D6 Domain-gap check (gate)

**Priority.** P0. **Needs.** D3, D5. **Lane.** data.

**Why.** The dataset differs from the app's setting:
- it was filmed by fixed cameras in room corners, further away than a phone at 2–2.5 m;
- the people wear mocap suits;
- MediaPipe is not identical to ML Kit.

New exercises are tuned partly on this data but run on ML Kit on a phone, so the gap is measured before building on it.

**Do.**
1. **MediaPipe against mocap** on lunge (side view) and Arm VW (front view): differences in knee and elbow angle and in the app's shoulder-width measures. This shares its numbers with D8.
2. **Dataset against the developer,** on tuning subjects only:
   - standing and bottom knee angles of correct lunges against the developer's 28 Nov split squat fixtures;
   - wrist and elbow heights of Arm VW against the developer's wall slide fixtures.
3. **Pipeline behaviour:** the share of frames below the app's likelihood threshold, and what the side-view plausibility check does with MediaPipe's z.
4. Write `docs/evaluation/rehab24-6-domain-gap.md`.

**Gate** (the rule is in the pre-registration; the numbers are the developer's).
- **Go:** E1–E4 tune on dataset subjects plus the developer's takes.
- **Stop:** E1–E4 tune and test on the developer's own takes only, as the wall slide and split squat were. The dataset still serves D7 and D8.

Either way, the developer's iPhone check in each E module is the final word.

**Done when.** The note is on `main` and the developer has recorded go or stop in it.

---

## D8 O1 angle accuracy against motion capture

**Priority.** P0. **Needs.** D3. **Lane.** data.

**Why.** O1 (NF-3) has not started. Motion capture is a stronger reference than a goniometer.

**Do.**
1. Per joint, compute the mean absolute error and its spread of MediaPipe 2D angles against mocap joints projected into the same camera: the knee (lunge and squat, side view) and the elbow (Arm VW and push-up, front or side view).
2. Do the same against 3D mocap angles, to show the out-of-plane error of a 2D camera view.
3. Write `docs/evaluation/o1-rehab24-6.md`. Limitations to state:
   - the landmarks come from MediaPipe, not ML Kit;
   - mocap joint centres sit inside the body, while landmarks are estimated from its surface;
   - the dataset's camera distance differs from a phone's.
4. Update NF-3 and O1 in `docs/progress.md`.

**Done when.** The note and the progress rows are on `main`.

**As built (D8, 8 Dec, #69).** Method choices agreed with the developer before the run are in `docs/evaluation/o1-rehab24-6.md` (Method): all 10 subjects, frames in labelled reps only, near-side knee from the camera position (far side beside it), both elbows, the app's 0.5 likelihood on MediaPipe, raw angles, NF-3 judged on each joint's pooled MAE, a mocap 2D against 3D comparison added, ±1 frame check. The figures include held-out subjects, so E modules must not use them to choose cues; use `--set tuning` or D6. Notes for D6, D7 and E modules are in `docs/progress.md` (log, 8 Dec).

---

## D7 Existing cues and rep levels tested on REHAB24-6

**Priority.** P0. **Needs.** D5, D6. **Lane.** data.

**Do.**
1. **Split squat** (`assets/exercises/split_squat.json` unchanged) on the Ex5 lunges, side view, all 10 subjects held out: rep counting per recording, the `partial_depth` catch rate on incorrect reps (a lower bound), and the false-cue rate on correct reps.
2. Report separately the recordings where the leading leg is nearest the camera (the app's setup, D15) and where it is not, and the left and right leading leg. This is outside evidence for the right-leg question (M13) without new recordings; it does not change D29 by itself.
3. **The wall slide's elbow measure** on Ex2 Arm VW correct reps: how often `uneven_elbow_height` (0.19 shoulder widths, 200 ms) would fire. This is a similar movement, not the same exercise, and the report says so.
4. Write `docs/evaluation/o3-rehab24-6.md`, and update O3 and the FC-2/FC-6 notes in `docs/progress.md`.

**Do not.** Change any threshold or rep level of the existing exercises because of these results. Any change is a separate decision for the developer, made after the sprint's evaluation is written.

**Done when.** The note and progress rows are on `main`.

**As built (D7, 8 Dec, #73).** Method pre-registered before the run in `docs/evaluation/rehab24-6-plan.md` section 8 (developer's decisions): every dataset subject is held out for `split_squat` and `wall_slide` (`TakeSet.forExercise` in `evaluate` and `count`); near sides from D8's `near` column; the app's near knee with the depth check on, so where the right leg leads the **back** knee is measured (the far knee cannot be measured with the check on); the wall slide's elbow measure on **tuning subjects only** (persons 4, 7, 8, 9, 10 are E2's held-out subjects for the same measure; deviation from plan section 1), over labelled correct-rep windows (`lib/evaluation/window_rule.dart`, `tool/datasets/rehab24_6/elbow_on_arm_vw.dart`). Results in `docs/evaluation/o3-rehab24-6.md`. Every lunge recording has the left side near, so "leading leg near" and "left leg leading" are the same split, and no recording shows a right leg leading with the right side near: the dataset says nothing directly about the right leg (M13). PM_037's reps that overlap more than one labelled rep (dataset reps 3, 6, 7, 9, 10) were checked against the video by the developer on 9 Dec: the labels hold, the app merged reps 2 and 3 into one and missed rep 4, and no figure changes (note, Deviations and limitations).

---

## E1–E4 New exercises

**Cut, 11 Dec 2026 (D60).** All four modules are cut; v1 ships the wall slide and the split squat. E1's work (steps 1–5 and the findings) is kept at tag `e1-squat-final` and removed from `main`; its evaluation is `docs/evaluation/o3-squat.md`. What follows is kept as the record of the plan and its lessons. For C1: no REHAB24-6 credit is needed in About, and R6's iPhone check (planned with E4) has no two-sided exercise to run.

One module per exercise, one PR each, in this order. Each follows the same steps; the table gives what differs.

**From D7 (8 Dec, PR #73).** (1) **A dataset "incorrect" rep is not the cue's mistake.** REHAB24-6's physiotherapist gave each subject a different mistake, and on the lunges the incorrect reps went *deeper* than the correct ones (lowest knee angle median 80.1° against 98.2°); the split squat's `partial_depth` caught 2/45. Step 4's Youden's J with incorrect reps as positives may therefore tune on whatever mistakes a subject happened to make. Before tuning, look on tuning data only at what each subject's incorrect reps do on the candidate measure, and weigh the developer's mistake-on-purpose takes; if the dataset positives do not show the cue's mistake, stop and ask the developer how to tune. (2) **Dataset "correct" is not the developer's depth:** one subject's correct lunges bottomed at 115–120° (person 9, held out); E1 should expect correct squats of varied depth. (3) **E2's held-out Arm VW data is untouched by D7:** D7 read the elbow measure only on tuning subjects 1, 2, 3, 5, 6 (correct reps; highest value held 200 ms 0.07–0.17 shoulder widths; D6 saw 0.08–0.19 without the 200 ms). `sustainedPeaks` in `lib/evaluation/window_rule.dart` reads a frame rule inside labelled windows, if E2 needs that. (4) **Do not add a new exercise id to `existingCueExercises`:** `TakeSet.forExercise` makes every dataset subject held-out for those ids, so `tune` and `screen` would refuse all dataset data. (5) **Header-first:** D6's and D7's tools `jsonDecode` the whole file before skipping a held-out one by its header; no frame is turned into a pose frame or measured. Do the same or better.

**From U3 (8 Dec, PR #72).** About is a `NotePage`: add the REHAB24-6 credit as another `NoteRow` under the Credits heading (`about_screen.dart`). The reading-order test in `test/app/accessibility_test.dart` lists About's items in order ('Back', 'About and credits', 'Credits', the font credit, then the tabs), so it needs the new credit added; that is a planned change, not a test edited to pass.

| ID | Exercise (app id) | Data | Body part | View | Rep driver (proposed) | Candidate cues (proposed, at most two, fixed in R0) | Per side | Pri |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| E1 | Squat (`squat`) | Ex6 and the developer's takes | Hips and legs | Side | Near-side knee angle (hip–knee–ankle) | Partial depth: the rep's lowest knee angle (`repMinimum`); trunk lean at the bottom (torso tilt from vertical). D26 found trunk lean unusable in the split squat; the data decides here | No | P1 |
| E2 | Arm raise from a W to a V (`w_to_v_raise`) | Ex2 and the developer's takes | Shoulders and upper back | Front | Wrists above the shoulders in shoulder widths (the wall slide's driver, new levels) | Uneven elbow height (the wall slide's measurement, new threshold); bent elbows at the top (the rep's largest elbow angle, `repMaximum`) | No | P1 |
| E3 | Push-up (`push_up`) | Ex3 if filmed from the front, and the developer's takes | Shoulders and upper back | Front | Shoulder drop: shoulder midpoint height relative to the wrists, in shoulder widths (D53) | Leaning to one side (left–right shoulder-height difference); partial depth (the rep's lowest shoulder drop). The elbow angle is foreshortened from the front, so it is not used | No | P2 |
| E4 | Standing hip abduction (`hip_abduction`) | Ex4 and the developer's takes | Hips and legs | Front | Tilt of the moving leg (hip–ankle segment) from vertical | Trunk leaning sideways (shoulder-midpoint to hip-midpoint tilt); bent knee on the moving leg (knee angle) | Yes, both sides on camera (R6) | P2 |

**From R6 (9 Dec).** For E4 (both sides coached on camera, D53): in `assets/exercises/hip_abduction.json` add `"coachedSides": ["left", "right"]` (the only allowed lists are `["left"]` and `["left", "right"]`), set `"perSide": true` in the catalogue, and name the moving leg with `"side": "coached"` (the other leg `"uncoached"`) in the driver, rules and highlights: in a front view these resolve to the side being coached, and they are refused in a file without `coachedSides`. A side view needs no new names: the person turns round, so `near` is the coached side, and `setup.nearSide`, if given, must be `left`. The runner coaches the left side, shows "Switch to your right side" for 5 s (`CoachingUi.switchSideFor`) or until Start now, then coaches the right side; the set is done when both sides reach the dose (`SetSides`). Tune and hold out each side's takes separately if the two sides' levels may differ: one set of levels serves both sides.

**From R4 (9 Dec, PR #74).**
- Presets live in `assets/routines/presets.json` (status `provisional`, a `source` per preset). Today Upper body is wall slide 2 × 10 · 30 s, Lower body split squat 1 × 10 · 30 s, and Full routine wall slide then split squat, 1 × 10 each. Add the new exercise to its preset as R4's Do step 3 lists, keep Full routine front-view first, and update the `source`.
- `test/features/home/presets_asset_test.dart` pins each preset's exercises and doses, so it fails until updated with the new draft: that is a planned change, not a test edited to pass. A preset whose exercise is not in the home catalogue, or whose dose kind does not match, is left out silently (`PresetCatalogue.available`); the test checks all three are offered.
- The copy guard now scans `assets/routines/` too.
- Tests reach an exercise through the Exercises tab (`openExerciseFromLibrary` in `test/support/test_content.dart`), which scrolls the lazily built list; a new exercise lower in the list needs nothing more.
- Home's fit test (`home_screen_test.dart`, Manrope, 390 × 844) has three presets in the sideways row; a longer preset size line ("4 exercises · 7 sets") should still fit, but re-run it.

**From R7 (9 Dec, PR #76).** `test/features/routines/ready_test.dart` uses the Full routine preset (wall slide then split squat) and expects it reordered to split squat, wall slide, then back in its own order next time; changing Full routine's steps makes that test fail until it is updated: a planned change, not a test edited to pass. Ready shows the "Then turn" lines from each exercise's `cameraView`; a new exercise needs nothing more there.

**From E1 (9 Dec, PR #79; steps 1 to 4).** Findings the steps above do not cover. Details: `docs/evaluation/o3-squat.md`, the 9 Dec amendment in `docs/evaluation/rehab24-6-plan.md` and `fyp-external-data/developer-takes/squat_side_v1/README.txt`.
- **Recording: check take 1 before the rest, and again after any setup change.** Look at its landmarks, not only its count. Two failures seen on the squat:
  - after the phone was moved, ML Kit put the near ankle, heel and toe at knee height at the bottom of almost every rep, at about 0.98 likelihood, giving knee angles of 13–22°; the likelihood threshold does not catch it, so check the joint positions (e.g. ankle within 50 px of knee height in deep frames);
  - a later framing put the near shoulder at or past the top edge when standing.
  A good squat framing had the feet about 60 px above the bottom edge and the shoulder at least 76 px below the top. A bad setup cost a full set of six takes.
- **Takes from the phone.**
  - The developer left the notes field empty, so tools refuse the takes (`TakeSet` reads the set from the notes). Write "Take N of 6, tuning/held-out set (D26) …" plus "developer's take log" and "frames unchanged" into the header afterwards, by inserting the string into the phone's original text, so the file stays byte-identical otherwise; re-encoding changes the layout and size.
  - AirDrop may rename a file (one arrived as `her.json`): identify takes by `header.recordedAt`.
  - Move held-out takes outside the repository unopened; read only their headers.
- **A tuning take whose count or faults do not fit the script is re-recorded, not edited** (developer's decision, 9 Dec): dropping a rep chosen from the data biases tuning and shifts every later label. A held-out take can only be checked at step 5, and one with a wrong count is listed there, not matched.
- **Step 2 needs an exercise file.** `screen_candidates.dart screen` counts reps with the exercise's levels, so screen with working levels in a scratch copy of an existing exercise file, which needs:
  - `id` changed and `rules` emptied;
  - `historyLabels` emptied and `learn.mistakes` emptied (they name rules, and the file is refused otherwise);
  - `leadingFoot` dropped.
  Then set the real levels (step 3) and re-tune with them.
- **Source wording the guards require.** An enabled rule's `source` must contain "baseline" followed by a date (`form_rule_evaluator_test.dart` and `test/features/coaching/debug_thresholds_test.dart`), and so must `movement.source` (`exercise_test.dart`). For data from the dataset too, write e.g. "Developer baseline and REHAB24-6 tuning subjects, 9 Dec 2026". The guards are unchanged; word the sources to fit them.
- **Adding an exercise with enabled rules is a planned change in these tests,** not tests edited to pass:
  - both enabled-rule lists (`form_rule_evaluator_test.dart` "only rules with a sourced threshold", `debug_thresholds_test.dart`);
  - the smoke test's allowed rules and near side per exercise (`form_rule_evaluator_test.dart`);
  - for a side-view script, its near side in `coaching_session_test.dart` (`nearSides`) and `landmark_smoother_test.dart` (`sideViewNear`).
  Listing the file in `rule_table.json` alone does not show it in the app: Home and the Exercises tab need the catalogue and `home.json` entries (step 7). `ruleTableVersion` is still 0.1.0, and it is stored per history row: decide whether to raise it when an exercise first becomes visible (E1 step 7).
- **A per-take fixture test pins counts and flags** (`recorded_squat_9dec_test.dart`, after `recorded_split_squat_28nov_test.dart`). It checks that only the tuning takes are committed, so committing the held-out takes after the threshold commit updates that test on purpose.
- **Dataset, squat (Ex6), tuning subjects:**
  - no incorrect rep is shallow, and correct reps bottom out as high as 106°, so partial depth was tuned on the developer's takes only;
  - subject 5's incorrect reps lean less than their correct ones, the opposite of the trunk-lean mistake;
  - the app counts 30 reps inside excluded half-profile reps, against 56 labelled reps compared (not compared, as pre-registered; report the number).
  - When a deviation drops dataset positives, also run the pooled `tune` and report both: for the squat's partial depth it chose the same 89.23° (J 0.20 against 1.00).
- **The developer's ordinary reps vary between takes.** The squat's largest trunk tilt ran 45.8–54.9° in take 1 and 32.6–41.6° in take 5, more than the gap to the trunk-lean reps. Expect a pooled threshold to flag many ordinary reps for a trunk-angle cue.
- **E1 is not finished.** Step 5 ran on 9 Dec (`docs/evaluation/o3-squat.md`, Held-out result; the held-out takes, tests and the change to `squat.json` are in PR #81): the squat counts 6 of 7 held-out recordings within ±1 and ships on its count; both cues fired on over 30% of held-out correct reps and fail, so they are to be disabled (`threshold: null`). On the developer's own held-out takes both cues worked: the failure is between people. Lessons for E2 to E4:
  - a threshold from the developer's ordinary reps transfers badly when the measure is a body position people hold differently (squat depth, trunk tilt); check the dataset's correct reps on tuning data before relying on it, and expect a cue to fail when they already exceed the 10% criterion there;
  - REHAB24-6 labels reps only correct or incorrect, without the mistake, and its incorrect squats were mostly deeper, not shallow: a cue's "caught" figure on the dataset is a lower bound and may say little; read `o3-squat.md` (What the dataset's "incorrect" squats are) before tuning a depth or tilt cue;
  - REHAB24-6 has no Ex6 squat for subject 10, so the squat had 4 held-out dataset recordings, not 5: check each exercise's held-out recordings in `raw/Segmentation.csv` before the run;
  - held-out take 6 counted two extra reps on the walk to the phone, as the split squat's take 6 did: "stand still until Stop" is not enough; stop from where you stand if you can, or expect the miscount.
  Still to do: PR #81, steps 6 to 11, and the developer's iPhone check: 10 ordinary reps count 10, and the near hip, knee and ankle stay tracked at the bottom with arms forward.

**Needs.** R0 (pre-registration), D5 and D6 (go or stop), and the exercise before it in the table; E4 also needs R6. E modules do not need the routines lane: an exercise is in the library as soon as it is in the catalogue and home content. Presets pick it up where R4 marks it.

**Read first.** `assets/exercises/wall_slide.json` and `split_squat.json`, `docs/evaluation/o3-split-squat.md` (how levels were set from takes), `docs/recording-mode.md`, `docs/content/cue-wording-research.md`, `docs/content/exercise-evidence.md`, `docs/content/dosage-research.md`, `packages/coach_core/tool/make_demo.dart`, `assets/programme/`.

**From R1 and U1 (8 Dec, PRs #62, #63).** A catalogue entry may set `dosage.sets` (1 if missing); rest is the global catalogue value. The figure frame (step 8) is the optional `figureFrame` (0-based frame index) in `assets/demos/<id>.json`; without it, `figureFrameIndex` picks the frame where the rep driver is furthest from its top level (the middle frame for holds).

**Do (each exercise).**
1. **Developer's takes.** Write a recording script in `assets/recording_scripts/<id>_<view>_v1.json` (ordinary reps and the cue's mistake on purpose, named tuning and held-out takes as pre-registered). The developer records them on the iPhone in recording mode (D10).
2. **Screen** the candidate measurements on tuning data only (`screen`). If a measurement type is missing from `coach_core`'s fixed set (joint angle, segment tilt, vertical offset, left–right difference), stop and ask: a new type needs code and tests.
3. **Rep definition** (driver, top and bottom levels, `minExcursion` if needed) from the tuning reps, with margins stated as in the existing files. Check rep counting on the tuning data.
4. **Cue threshold** by Youden's J (D33, positives = incorrect or mistake-on-purpose reps) on tuning data, with the minimum duration and cool-down fixed before tuning. Write them into the exercise file with the tuning subjects and takes named in `source`, and **commit before running held-out data**.
5. **Held-out run** (`evaluate`) on held-out subjects and takes.
   - The exercise ships if it meets the pre-registered criteria.
   - Its cue ships if the cue meets them. Otherwise the rule stays with `threshold: null` and its note says why.
   - If the exercise misses its criteria, it does not ship: stop and tell the developer.
6. **Developer spot-check** on dataset data: about 10 reps the cue flagged and 10 it did not, watched against the video by the developer (outside the repository). Record the agreement in the evaluation note.
7. **Content:**
   - setup steps for a phone upright at 2–2.5 m (which side faces the phone, what must be in the picture);
   - cue texts in the house style (full cue without “Wait”, short repeat, “That’s it.”);
   - History labels;
   - a learn note: what it works (from EMG studies found via Europe PMC, added to `docs/content/exercise-evidence.md`), the mistakes the enabled cues watch for, and the stop note (D30);
   - a catalogue entry with a default dose from the literature (added to `dosage-research.md`);
   - its place in the body part's list in `home.json` and its preset slot (R4), with status `provisional`.

   Copy guard.
8. **Demonstration and figure:** the cleanest correct tuning rep that passes the exercise's own rules, through `make_demo.dart` into `assets/demos/<id>.json`, with the source credited (dataset or developer) and mirrored like the others (M12). Name the figure frame (U1).
9. **Credit:** the first E module to ship dataset-derived content adds the REHAB24-6 credit to About (citation, CC BY-NC 4.0, and which demonstrations are drawn from its landmarks).
10. **Evidence note:** `docs/evaluation/o3-<id>.md` with tuning and held-out numbers.
11. **Requirements:** add the exercise to section 7.1 of `docs/requirements.md`, plus progress rows.

**Tests.** The exercise file parses and passes the content checks; copy guard; rep counting on a short synthetic fixture built in the test (not dataset frames); the Exercises tab shows the exercise; the demonstration and figure load; the preset that names it parses.

**Device check (developer, about 10 minutes).** Set up as the steps say. 10 ordinary reps count 10, doing the cue's mistake on purpose gets the cue, and the demonstration matches the movement. A wrong count or a cue on ordinary reps stops the exercise from shipping until it is understood.

**Done when.** Merged, held-out numbers written, and the device check passed.

---

## H1 Hands-free voice commands (D58)

**Priority.** P1. **Needs.** R3, R6. **Lane.** routines (added 10 Dec, after E1's findings, as the developer's choice for the remaining days).

**Do.**
1. `coach_core/lib/voice/`: `matchVoiceCommand`, a rule-based phrase table: ready, pause, add rest (spoken numbers, seconds and minutes, cut to 180 s), negations ignored. Unit tests.
2. `lib/platform/speech/voice_listener.dart`: the `VoiceListener` interface and `SpeechToTextListener` (on-device only, sessions restarted as they end). `TtsSpeaker` shares the recognizer's iOS audio setup while voice is on and reports when it speaks. After a command, and after the app has spoken, the listener forgets what it has heard (`wordsAfter` in `coach_core`) and keeps the microphone running: on iOS, stopping or starting the recognizer cuts off whatever is playing. A session with no speech ends after 30 s; the speaker waits (500 ms at most) for a reported stop of the microphone before it speaks.
3. `lib/features/voice/`: the choice (asked once, stored, pause-sheet switch), `VoiceCommandHost` around the run, `VoiceTarget` for each screen part that takes "ready" or "add".
4. The rest between sets moves onto the set summary; the last summary of a routine step counts down the next step's rest; the change-over loses its countdown. "I'm ready" on the change-over skips the setup step.
5. NF-4 guard: `speech_to_text` allowed, only in the listener, only with `onDevice: true` (the one exception to "no new package dependency", D58). iOS usage strings for the microphone and speech recognition. Its Swift package pins `CwlCatchException` (build time only), recorded in the two `Package.resolved` files.

**Done when.** Tests as above pass; the iPhone check below passes.

**iPhone check** (`flutter run --release`; passed, developer, 11 Dec, release build of `73a17e5` for the last items):
- the first run asks; iOS asks for the microphone and speech recognition once;
- "I'm ready" on the first change-over starts counting from 2 m, phone propped;
- "pause" mid-set pauses; "I'm ready" carries on counting;
- "add 30 seconds" on a summary adds to the rest; the next set starts when it ends;
- the app's own cues ("Start", "Carry on", rep counts) are not taken as commands;
- spoken cues still play through the loudspeaker at normal volume with voice on, and with it off;
- the orange microphone dot shows only during a run;
- recognition with gym noise or music, and when out of breath;
- after "pause" then "I'm ready" mid-set, rep counts are still spoken;
- counts and "Paused." are never cut off, and music does not glitch or duck;
- the phone's language and region support on-device recognition (otherwise the app says so and turns voice off).

**Found on the iPhone (11 Dec, profile build with temporary logging).**
- Rep counts were cut off ("tw…"), the second rep and those after a pause most. The listener restarted after every spoken rep and every command, and the plugin's stop turns the iOS audio session off (`setActive(false)`) while its start rebuilds the audio engine. Fixed: forget instead of restart (Do 2). The developer then heard no cut-off counts.
- The first fix of the word rule dropped a spoken "pause": iOS starts its words afresh after a gap in speech ("I'm ready", then "Pause"). Fixed in `wordsAfter`; voice pause and resume mid-set then worked.
- Passed on the iPhone: "I'm ready" on the setup step, "pause" and "I'm ready" mid-set with counts spoken after, "add 30 seconds" on a summary.
- On the first run, voice was saved as off although both iOS permissions were allowed; the cause was not seen (that build had no logging). Turning it on from the pause sheet worked. Watch for this on a fresh install.
- Known limits: the plugin still ends a session itself (30 s without speech, 50 s in all, or an error), and its restart can cut off a count then. A command said twice with nothing heard in between is read as the recognizer rewriting its words, and dropped; the app replies to each command, which moves this on.

## T1 Target mode (D61)

**Priority.** P2. **Needs.** M4, M11 (the target guide and its overlay), H1 merged (both touch the run screens). **Lane.** routines (added 11 Dec, the developer's choice after D60; proposal in `docs/proposal-target-mode.md`).

**Do.**
1. `coach_core/lib/coaching/target_hit.dart`: `TargetHitTracker`, the per-rep hit: the first frame of a rep where the target guide is reached, armed again at the top or while waiting (after a rep, a movement that did not count, a pause); never for a hold. `LiveCoach` gives the frame's guide and hit in `CoachUpdate.target` and `CoachUpdate.targetHit`, so the controller no longer measures the guide itself. Unit tests and recorded-take tests (wall slide 28 Nov takes: every counted rep hits once; split squat 28 Nov takes: a rep hits exactly when `partial_depth` does not flag it, so the counted shallow reps 9–11 do not).
2. `lib/features/coaching/target_guide_painter.dart`: ring markers with a glow (a translucent wide ring, no blur, for the frame rate), filled and larger when reached, the tick kept; the burst (flash and expanding ring, `Motion.targetBurst` 450 ms) on each marker. `TargetGuideLayer` runs the burst once per hit from the controller's `targetHits`; with Reduce Motion it gives the painter no burst.
3. No score, combo, streak or "Great"/"Miss" (NF-6); no sound and no new package (D61(b)). Counting, cues, thresholds, doses and History unchanged.

**Done when.** Tests as above pass, each new test shown failing on a planted bug in a scratch copy; the iPhone check below passes.

**iPhone check** (`flutter run --release`, pull `main` first):
- one burst per hit on the wall slide (every counted rep) and on the split squat (left leg, on camera);
- no burst on a split squat rep that counts but stays short of the target (the "go lower" cue still comes);
- spoken counts and cues unchanged, with voice commands on;
- frame rate unchanged: the overlay stays smooth at 2 m;
- Reduce Motion on: no burst, the markers fill and the tick shows;
- privacy mode: the target and burst draw the same over the cover;
- large text: the live screen's layout is unaffected.

## P1 Flow polish before UAT (D62)

**Priority.** P1. **Needs.** R4, R5, R7, U3. **Lane.** UI (added 12 Dec, the developer's decision after a walk-through of every screen at 390 × 844: the screens were clean, the flow between them rough for a first-time user). Not in target mode's files (`target_guide_painter.dart`, `coaching_screen.dart`, `coaching_controller.dart`, `coach_core/lib/coaching/`).

**Do.**
1. **A. First-run intro** (`lib/features/onboarding/onboarding_screens.dart` `IntroScreen`, copy in `intro_copy.dart`, route `/onboarding/intro`). Three swipeable cards after "I understand", before Home, shown once: Skip on the first two cards, Next, and Get started on the last. Stored as `OnboardingRecord.introDue` (`onboarding.introDue`), set by accepting the disclaimer and cleared on finish or skip; the router sends every path to the intro while it is due. The intro reuses the disclaimer's tap guard (`_SettledPointers`): a second tap on "I understand" during the fade lands on Next's spot and must not skip it. The third card is `cameraPrivacyStatement` word for word.
2. **B. Empty states.** `homeDateLineText` says "No sessions yet this week" at zero. History's empty views use `HistoryEmptyState` (`lib/features/history/history_empty.dart`) with Browse exercises (`context.go(Routes.exercises)`); `EmptyState` takes an optional `action`. "Delete all my data" is `DeleteAllDataButton` in `delete_all_data.dart`, placed on About under Privacy; `confirmAndDeleteAllData` and `deleteAllDataProvider` are unchanged.
3. **C. Preset tap.** `_PresetCard` builds the request with `routineRunRequest` and calls `startRoutineRun` (Ready for 2+ steps, the run for one); a pencil `IconButton` (`preset_edit_<id>`, tooltip "Edit <name>") over the card's top-right corner pushes `Routes.preset(id)`. The card keeps its size, so Home's fit is unchanged.
4. **E. R4's known issues.** `_HomeState` (Home) rebuilds on a timer to the next local midnight and on `AppLifecycleState.resumed`. `RoutineDraft.copyName(name, taken:)` and `toRoutine(takenNames:)` in `coach_core` give "(copy 2)", "(copy 3)"; the builder passes the stored routines' names. `FigureListRow` takes `subtitleSpoken` and `detailSpoken`; the Exercises row passes `doseSpokenText` and `lastTimeText(spoken: true)`.

**Tests.** Widget tests for each change, each shown failing on a planted bug in a scratch copy (15 plants, all caught): intro (`test/features/onboarding/intro_test.dart`: Next and Get started, swipe, Skip, shown once, shown again after closing mid-intro, not shown to an install that accepted before D62, the double-tap guard, fit at 390 × 844 with Manrope and safe areas, scrolling at ×3 on 320 × 568), router redirect while due, storage round trip, Home's zero line, midnight and resume rollover, preset tap to the run and to Ready, Edit to the builder, "(copy 2)" in the builder and `coach_core`, History empty states with Browse exercises, delete-all on About, the spoken Exercises row.

**Tests changed as planned** (not edited to pass): flows that accepted the disclaimer now pass the intro (`app_flow_test`, `history_flow_test`, `routines_history_test`, `home_screen_test`); delete-all is reached from About (`history_flow_test`, `routines_history_test`, `home_screen_test`, `accessibility_test` controls and About's reading order); "0 sessions" reads "No sessions yet" (`home_screen_test`); preset cards start, so builder tests open presets with the pencil (`builder_test`, `home_screen_test`); the Exercises row label has commas (`app_flow_test`); the router has 15 routes (`router_test`); About pumped in a `ProviderScope` (`about_screen_test`, `u3_screens_test`; its ×3 marker is the heading, since the lazy list no longer builds "Credits" at first); `expectPageReadable` and `expectReachable` (`test/support/accessibility.dart`) use the first vertical scrollable, so the intro's sideways cards are not taken for the page.

**About contrast (12 Dec).** The thin underline on “Delete all my data” measured 1.75:1 in grey and 2.47:1 in ink on the Linux CI renderer. Both fell short of 4.5:1 despite passing locally. The button now uses a semibold ink label and a thicker underline. The iPhone check should confirm that the link is legible and the page still fits.

**Done when.** `dart test`, `flutter analyze`, `flutter test` pass, `fyp-reviewer` has reviewed it, it is merged, and the iPhone check passes.

**iPhone check** (`git pull --ff-only` on `main`, then `flutter run --release`, data kept; the intro last, since it needs delete-all):
- Home with no session this week says "No sessions yet this week" (or the count once there is one);
- History's empty views (an install with no runs, or after the last step below) show the message and Browse exercises, which opens the Exercises tab;
- a preset card: Full routine opens Ready, Upper body and Lower body go straight to the run; the pencil opens the builder, and a change saved twice gives "(copy)" then "(copy 2)";
- About: Delete all my data under Privacy; About fits one screen;
- large text: the intro cards scroll, About, Home and History do not clip;
- Home left open past midnight, if practical (or locked overnight and reopened): the new day and week show;
- last: Delete all my data from About, then the disclaimer, then the intro once: swipe, Next, Skip; reopen the app: no intro.

## C1 Close-out

**Freeze confirmed 15 December 2026.** App code ends at `4767851` (#126). The developer reported that all requested iPhone preview checks passed with private Heart enabled, including storage and the rotation retest with system rotation lock off. The [verification record](progress.md#december-release-verification) distinguishes this overall report from individual results. The notes and checklist below preserve the original plan. They do not document a pass for each task.

### Original close-out plan

**Priority.** P0. **Needs.** Everything that ships. **Lane.** all.

**From R6 (9 Dec, PR #78).** *(E4 was cut, D60: no v1 exercise coaches a second side on camera, so the check below cannot run in v1; only the last sentence applies.)* iPhone check, once E4 ships a two-sided exercise (`flutter run --release`): the spoken "… Switch to your right side. Turn round …" finishes before the camera's greeting at 5 s; the camera restarts cleanly for the right side; in a side view the framing check accepts the turned person and counts the right side; leaving the app during the rest on the summary stops its countdown (was the change-over's, before D58); the set summary's two rep rows fit without scrolling. Until then, check that the split squat behaves as before (left coached, right Done/Skip), apart from the RO-4 change under R6 "Done".

**From D7 (8 Dec, PR #73).** For the report: D7's split squat figures on REHAB24-6 are weak evidence about the cue itself (`docs/evaluation/o3-rehab24-6.md`: the dataset's incorrect lunges are not shallow ones, and four recordings measure the back knee), and its 23% false cues on correct reps come mostly from one subject. No threshold or rep level was changed; any change is the developer's decision after the evaluation is written (D7 "Do not"). The PM_037 video check is done (9 Dec): the app merged two real reps and missed a third there; no figure changed.

**From U3 (8 Dec, PR #72).** The disclaimer and the camera-privacy note show only on first use, so an install over existing data never shows them; U3's iPhone check did not reach them. Use a separate clean test environment for first use and deletion. Preserve the developer’s history.

**From R4 (9 Dec, PR #74).** Open for the developer at close-out: the presets are still `provisional` (approved as drafted, 9 Dec); R4's own calls (discard dialog, Delete in the builder's top bar, no "See all", solid Add exercise outline, group header wording) passed the iPhone check but were not approved one by one. Known and not fixed: two copies of one preset can share a name; Home's date and week strip do not roll over past midnight while the app stays open; the Exercises row reads "·" aloud (unless R5 fixes it). The smoke check's "installed over the previous one with data kept" means `flutter run --release`: `flutter install` uninstalls first and wipes the data.

**From R7 (9 Dec, PR #76).** iPhone check passed (developer, 9 Dec, `main` at `da06bf5`): Ready from Home's card and the builder's Start for a saved routine and a preset, one-step skip, short drag past the last row, saved order kept after a relaunch and unsaved order not kept, preset unchanged, Cancel and Back, large text, and the wording. R7's own calls listed under R7 "Done" passed the check with it. Open for the developer: "Only list pages scroll" (Rules for every module) does not cover Ready or the routine builder (R4), yet both scroll their step list for a long routine (up to 12 steps at 64 pt a row cannot fit 390 × 844; the header scrolls with it, the actions stay pinned at the default text size). Accept this as an exception or say what to change.

**From H1 (11 Dec, PR #87).** Both items done 11 Dec (D58(f)): (1) voice can be turned on again before a run: a microphone button in the exercise screen's top bar and a switch at the foot of a routine's Ready screen (developer's choice of placement; the button rather than a row so the stop note still fits); (2) the first-run bug: the code stored off whenever a run could not start on-device recognition, including right after the permission prompts (the likely cause; the device log decides), and took a question dismissed without a button as "Not now". Now a yes given in that app session stays stored and voice is off only until the app restarts, a stored yes that fails again is stored off, and a dismissed question stores nothing. Left for the iPhone: a separate clean test environment to check the first run, with the temporary log build if it still stores off.

**From P1 (12 Dec, D62).** R4's three known issues above are fixed (a second preset copy is "(copy 2)"; Home rolls over at midnight and on return; the Exercises row reads commas). The smoke check's delete-all is on About now, and after it the first-run intro shows once more. R7's preset note now reads "To keep a new order, edit the preset on Home to save your own copy." (the builder is reached by the preset card's pencil since D62).

**Do.**
1. **Docs:**
   - `docs/requirements.md`: 7.1, HO, RE, RO, the flow diagram, D-log entries made during the sprint;
   - `docs/progress.md`: every row the sprint touched, and stage 3a;
   - `CLAUDE.md`: exercise list and open decisions;
   - this spec's tracking table.
2. **iPhone smoke check** (release build, installed over the previous one with data kept):
   - every exercise run single;
   - a custom routine with a view change, a skip, a pause and leaving the app;
   - a preset;
   - ending early, and closing the app mid-run;
   - History in both views, About and large text. Check delete-all and first use only with disposable test data.
   - Check target hits separately from counts, live set comparison, unsaved-rep warnings, rest labels after reorder and voice commands off/on. Record the speech configuration and distinguish [earlier phone checks](progress.md#december-release-verification) from checks on the selected revision.

   Record the result in `docs/progress.md`.
3. **Build decision.** Record the selected revision, speech configuration and freeze date.

**Done when.** All shipped modules are ✅ in the tracking table and the smoke check is recorded.
