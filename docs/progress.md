# Progress

One page for where the project stands. The plan itself is in [`requirements.md`](requirements.md) section 11.1 (D20), and decisions are in its section 0. Update this file whenever a PR merges or a week ends.

Last updated: 28 Nov 2026 (split squat cue with held-out O3 result, #31; plan changed to ordered stages, D35). Deadline: submission about 18 Dec 2026. No feature freeze (D25).

Legend: ✅ done · 🟡 partly done (see notes) · ⬜ not started · ✂️ cut (decision in brackets)

## 1. Stage status

Stages are in `requirements.md` 11.1 (D35): an ordered list with no dated targets, and UAT last. The only fixed date is submission (about 18 Dec 2026).

| Stage | Status | Exit criterion | Delivered by |
| --- | --- | --- | --- |
| 1. Core app and flow | ✅ | Full flow runs on the iPhone | PRs #1–#25; smoke check (Part A, 19 checks) passed on the iPhone 28 Nov |
| 2. Cues and measurement | 🟡 | Both cues merged with held-out results; O1, O2 and O6 measured | Wall slide cue (#30; checked on the iPhone 28 Nov). Split squat partial-depth cue (#31): held-out obvious takes caught 6/6, 0/16 false cues, κ 1.00; mild take 6 not scored (counted 12/11); not checked on the iPhone yet. O2 frame rate from fixtures (24–25 fps). Not done: O1 knee-angle check, O2 cue latency, O6 multi-day run (not started; needs 3 different days) |
| 3. Remaining features | 🟡 | Agreed feature list merged and checked on the iPhone | Posture check (HE-5, #33; trend off until O6 passes; not checked on the iPhone yet) |
| 4. Device checks | ⬜ | iPhone and Android pass the smoke checklist | |
| 5. UAT (O4), last | ⬜ | Task completion recorded for 3 participants | |
| 6. Analysis and report | ⬜ | Submitted | |

## 2. Requirements tracking

"Verified" says how the requirement was checked: **unit** (automated tests in `coach_core`), **widget** (Flutter tests), **guard** (architecture or copy guard tests), **fixture** (tests on recorded landmark files), **property** (seeded generated cases, each test shown failing on a planted bug), **device** (run by hand on the iPhone). Device-only behaviour is not covered by automated tests.

### Onboarding and safety (ON)

| ID | Pri | Status | PR | Verified | Notes |
| --- | --- | --- | --- | --- | --- |
| ON-1 | M | ✅ | #7; one welcome page (D28) in #17 | widget (router gate: go/push/replace blocked until accepted), device #9 | Introduction, disclaimer and age on one page, one tap to accept (D28). New page not checked on the iPhone yet |
| ON-2 | M | ✅ | #7; fix for #9 finding 3 in #14, #17 | widget (under 18 ends onboarding; tap during the page transition ignored; deliberate tap ends onboarding), device: not run | Age is now on the welcome page, so the #14 accept-then-age tap-through cannot happen; the #14 guard stays on every onboarding page and its tests now use the page that still fades in under a finger (welcome page after "Delete all my data"). A slower second tap is not covered. iPhone check not run yet: no data cable, and school Wi-Fi blocks wireless debugging |
| ON-3 | M | ✅ | #7; moved in #17 | widget (shown before the setup step and before any camera start; stored once seen; nothing but Continue gets past it), device: not run | Moved out of onboarding (D28): the coaching screen shows it on the first Start, before the setup step, so before the permission prompt on "I'm set up" |
| ON-4 | M | ✅ | #9 | device (deny, then allow in Settings) | iOS kills the app when the permission changes; since #15 the app reopens at the stored programme (iPhone check not run yet). The first permission prompt now follows the camera-privacy step (D28) |

### Intake (IQ)

| ID | Pri | Status | PR | Verified | Notes |
| --- | --- | --- | --- | --- | --- |
| IQ-1 | M | ✅ | #6, #7 | unit, widget | |
| IQ-2 | M | 🟡 | #6, #7, #12, #16, #18 | unit (every answer combination), property tests with a level reference model, widget (router, every level) | Action levels built (D27): most urgent first (urgent, check first, out of scope; loading enforces it), one question at a time, any "yes" exits at once to its level's advice (data, with optional per-question advice). **Sourced, 2 questions** (developer's choice from `docs/content/red-flag-research.md`): C3 `rf_told_to_limit` (checkFirst; PAR-Q+ and GAQ as topic sources, wording independent) and C4 `rf_injury_or_operation` (outOfScope; NHS shoulder, back and hip pain pages under OGL v3.0, and `docs/requirements.md` section 2). **Limitation:** no urgent question; chest pain, fainting or dizziness, and numbness or bladder/bowel changes (C1, C2, C7) are dropped by the developer's choice, so no urgent-level "yes" is possible in this version. The urgent advice stays (loading needs advice for each level) and gives 999. Both files now provisional (questionnaire 0.6.0, rule table 0.4.0). Session-time options are the developer's choice, not a published figure (D21); pending the developer's decision on whether non-clinical values count as provisional |
| IQ-3 | M | 🟡 | #6, #7, #16, content PR | unit, widget, guard (shipped content is not placeholder) | Only session time remains; daily sitting time removed (D28). Session-time options are the developer's choice (provisional, questionnaire 0.6.0; not a published figure); content status provisional, so the release gate passes (D19, D21) |
| IQ-4 | M | 🟡 | #6, #7, #16, #19 | unit, widget, guard (every answer changes wall slide or split squat sets) | **No emphasis question in either region since #19**: D30 makes the feel rating set the set count, so the last one ("reaching overhead feels stiff", which added a wall slide set) was removed with its rule. Any future emphasis question must change sets (guard) and cite a source |
| IQ-5 | S | ⬜ | | | Cut first if time runs short (D23) |

### Rule engine and programme (RE)

| ID | Pri | Status | PR | Verified | Notes |
| --- | --- | --- | --- | --- | --- |
| RE-1 | M | ✅ | #6 | unit (every possible intake) | |
| RE-2 | M | 🟡 | #6, #7, content PR | unit, widget, guard (copy guard on shipped content) | Reason wording is the neutral "Because you said your … are a concern" (provisional, rule table 0.4.0; not reviewed by a physiotherapist, D21). Not checked on the iPhone yet |
| RE-3 | M | ✅ | #5, #6 | unit (exercise added only in data appears) | |
| RE-4 | S | ✅ | #6 | unit | Trimming order provisional (D17) |
| RE-5 | S | ✅ | #6, #15 | unit, contract (fake and SQLite), widget | Each stored programme keeps its rule-table version (own column); a changed rule table stores the regenerated programme as a new record |
| RE-6 | S | 🟡 | #19 | unit (every rating × sets, cap, decline), contract (fake and SQLite), widget | Built: 1 set per exercise, "How did that feel?" once per session on the summary, 2 sets offered after Too easy or About right (accept or decline), cap 2, rating in history, cleared by delete-all. Rating is per session. Overhead-stiffness question and rule removed (they only added a wall slide set). Not run on the iPhone yet |

### Camera setup and pose pipeline (PP)

| ID | Pri | Status | PR | Verified | Notes |
| --- | --- | --- | --- | --- | --- |
| PP-1 | M | ✅ | #8 | device | Setup text is data; must say "phone upright" and leading foot (D15) |
| PP-2 | M | ✅ | #8 | unit, device | Framing gate (1 s, provisional) |
| PP-3 | M | ✅ | #5, #13 | unit, fixture, property | Fixture criterion since 28 Nov: angle jitter (mean squared second difference) below 0.6 × raw on every recorded fixture; the step metric failed on full-range wall slides (real motion). Looser than before: a smoother with τ = 40 ms passes, 20 ms fails (shipped 80 ms). Property: time-based EMA (same position for one long gap or split frames, constant target), no overshoot, unmeasurable frames leave no trace |
| PP-4 | M | ✅ | #5, #13 | unit (hand-calculated vectors), property | Property: angles null or in [0, 180] (never NaN), match an atan2 reference, invariant under move/scale/rotate/mirror; a mirrored buffer converts to the same frame as an un-mirrored one |
| PP-5 | M | ✅ | #8 | unit, device | 2 s timeout, provisional |
| PP-6 | S | ⬜ | | | Cut first if time runs short (D23) |

### Live form coaching (FC)

| ID | Pri | Status | PR | Verified | Notes |
| --- | --- | --- | --- | --- | --- |
| FC-1 | M | ✅ | #2, #8 | device | Portrait only (D23) |
| FC-2 | M | 🟡 | #5 | unit (synthetic thresholds), fixture (wall slide uneven elbows and split squat partial depth, 28 Nov takes) | Wall slide `uneven_elbow_height` (0.19) and split squat `partial_depth` (110°) have thresholds from the developer baseline of 28 Nov; wall slide `partial_range` still empty, split squat `trunk_lean` disabled (not measurable from the side, D26) |
| FC-3 | M | 🟡 | #5 | unit | Same as FC-2 |
| FC-4 | M | 🟡 | #8, #28 | device (debug-only thresholds), widget (shipped uneven-elbow cue on a recorded take; last-rep cue without "Wait"), fixture (correction, repeats, confirmation on a recorded wall slide) | Cue path works; since #28 rep exercises cue per rep (D34): correction with "Wait", shorter repeat, "That's it." after a fix, quiet after 3 reps in a row; on the last rep the cue goes before "N. Done." without "Wait"; wall slide uneven elbows has a real threshold since 28 Nov, not yet heard on the iPhone; split squat partial depth has one since 28 Nov (#31), not heard on the iPhone yet |
| FC-5 | M | 🟡 | #5, #8, #28 | unit, device (debug), widget (counts never cut off a cue) | Amended by D34: rep exercises no longer use the cool-down; holds still do. Wording from `docs/content/cue-wording-research.md` (#27). Not checked on the iPhone: whether speech fits between reps, the TTS speaking state, and whether users pause at "Wait" |
| FC-6 | M | 🟡 | #5, #8, #9, #13, #17 | fixture (wall slide 11/11 on all six 28 Nov takes, held-out 33/33, levels 1.05/1.35; split squat 28 Nov takes 11/11 on 5 of 6, held-out take 6 12/11, levels 129/125; both from tuning takes only), device (2/2 and 8/8), property (rep counter vs reference model, hysteresis, null frames), widget (split squat left side to its target on a recorded take, then the right-side step) | Reps done; hold timer built but no hold exercise in data yet; rear-camera take skipped (D14). Split squat: left side counted, right side self-paced and self-reported with Done or Skip, no timer (D29); after Skip the main action moves on to the next set, exercise or Finish session; not checked on the iPhone yet |
| FC-7 | M | ✅ | #5, #9, #15, #17 | unit, device (in memory), contract (fake and SQLite), widget | Each rep stored with the rule ids that fired, in rule order; shown in history. A split squat set is stored, with its coached side, as soon as the left side ends; Done then adds the right side as self-reported in its own table, with no reps or form events. Skip stores nothing for the right side (D29). Form cues on such a set are labelled with the tracked side. Stored flags not yet checked on the iPhone (needs thresholds and the device check) |
| FC-8 | S | ⬜ | | | Cut first if time runs short (D23) |

### History, education and extras (HE)

| ID | Pri | Status | PR | Verified | Notes |
| --- | --- | --- | --- | --- | --- |
| HE-1 | M | 🟡 | #15, #17 | contract (fake and SQLite, incl. reopen, a version-1 file and a version-3 file upgraded), widget (restart keeps programme and today's sets; Finish session; per-side text; left side stored before the right-side prompt is answered) | SQLite via `sqflite` (D24), schema 4 (finished sessions, self-reported sides, coached side of a per-side set). One open session per programme per day; Finish session ends it and shows a summary, and the next set starts a new one (D28). iPhone check (restart restores the programme and history; delete-all empties everything; finish and summary) not run yet: no data cable, and the school Wi-Fi blocks wireless debugging |
| HE-2 | M | 🟡 | #6, #8 | | Setup text and reasons exist; instructions content not written |
| HE-3 | M | 🟡 | #15 | contract (fake and SQLite: no rows and no stored text left in the file), widget (confirm, cancel, failed delete, restart after delete) | "Delete all my data" on the history screen; clears database and all settings, back to the disclaimer. iPhone check (restart restores the programme and history; delete-all empties everything) not run yet: no data cable, and the school Wi-Fi blocks wireless debugging |
| HE-4 | C | ✂️ | | | Cut (D23) |
| HE-5 | C | 🟡 | #21, #22, #23, #33 | unit (head-below-hips rule, capture run, stored record, content parser), contract (fake and SQLite, schema 6, version-5 upgrade), widget (flow, retakes, camera off, background, result wording, trend flag, History, delete-all); device: not run | Reinstated by D31 as the posture check (was cut, D23). Spike: one capture partial (pooled MDC95 5.5°), three averaged 3.2° against the 3.38° pass mark. User-facing check built (#33): "Posture check" on the programme screen; setup steps as data (`assets/programme/posture_check.json`); 3 captures of 3 s averaged; a retake when the pose is not side-on, the person is not in the picture or the phone is upside down (head below hips). The result shows plain values compared only with the user's own earlier checks on the same side. Only values are stored (no images or landmarks); checks show in History and are removed by delete-all. The trend view is built but off (`trend.enabled` false). It waits for the O6 multi-day run (one 3-capture check on each of at least 3 different days, condition B first), whose MDC95 goes in `trend.noiseDegrees` (at most 3.38°). iPhone check not run |

### Non-functional (NF)

| ID | Status | PR | Verified | Notes |
| --- | --- | --- | --- | --- |
| NF-1 | 🟡 | #2, #8, #9, O2 timing PR | device: 23–30 fps, lowest second 23; timing log: unit, widget | Short runs only. Recording builds now log fps per second with busy-flag drops (docs/evaluation/o2-timing.md); the iPhone run is not done yet. In the posture spike (26 Nov, profile build) the frame rate fell from about 29 to 25 fps over 20 minutes and to 20 fps on the last capture, probably as the phone warmed up |
| NF-2 | 🟡 | O2 timing PR | unit, widget; device: not run | Recording builds log the delay from the rep's camera frame to the speech engine's start, for cues and counts. Not measured on the iPhone yet (docs/evaluation/o2-timing.md) |
| NF-3 | ⬜ | | | O1 angle baseline, week 2 |
| NF-4 | ✅ | #10, #15 | guard (exact dependency allow-list (`sqflite` added in #15), no network or camera-save APIs, no INTERNET permission, coaching path never reaches concrete storage even indirectly, recording mode imported only from dev tools; coach_core stays pure Dart) | Guards are static and were each shown failing on an injected violation; recording mode compiled out relies on a const flag (review point) |
| NF-5 | 🟡 | #15 | contract, widget | All user data is local (SQLite and `shared_preferences`) and deletable; iPhone check not run yet (with HE-3) |
| NF-6 | 🟡 | #11, #18, D32 guard | guard (copy guard on assets and app strings) | Shipped content is provisional and re-checked against the copy guard (content release). The guard blocks posture-improvement claims (D32) and allows neutral posture-check wording; the two sourced red-flag questions, the rule-table reasons and the new about screen pass |
| NF-7 | ✅ | #6, #7, #9, #12, #16 | unit, property tests, widget (router, every level) | Planted-bug check (#12): property tests caught 8/8 planted gate bugs, the earlier tests 3/8. With levels (D27): 8/8 planted level and loading bugs caught (6 by the property tests, 2 loading bugs by unit tests); 3/3 planted screen-flow bugs caught by widget tests. Every "yes", at every level, still blocks the programme |
| NF-8 | 🟡 | #34 | widget (Flutter's tap-target, label and contrast guidelines on iOS and Android; text scale 1, 2 and 3 on a 320 × 568 screen; screen-reader labels, headings and order; theme contrast); device: not run | There is no separate accessibility requirement, so this work sits under NF-8. Done for onboarding, intake and red-flag questions, professional advice, the content stop screens and About: each red-flag answer is read with its question; the question is marked as a live region (whether VoiceOver reads the next one is to be checked on the iPhone); titles are headings; at text sizes above about 1.4 times the default, buttons and the placeholder banner scroll with the page; page headings stop growing at twice the default. Theme colours already met WCAG AA, so none changed. Coaching, programme, session summary, History and posture check screens not checked yet. VoiceOver and large text not tried on the iPhone. UAT (O4, 3 participants, D21) is still the pass criterion |
| NF-9 | 🟡 | #8, #9, #28 | device, widget | Prompts and counts spoken; wall slide form cues per rep (D34); split squat cue waits for its threshold |
| NF-10 | ✅ | #3, #10, #11 | CI on every push, pre-commit hook | |
| NF-11 | ✅ | #5, #6 | unit | Same evidence as RE-3 |
| NF-12 | 🟡 | #2 | unit (Android path) | Not run on an Android phone; smoke test week 3 |
| NF-13 | 🟡 | #8, #9 | device (lock, Control Centre, backgrounding) | Permission change kills the app; incoming call not tested |

### Objectives (section 10)

| Obj | Status | Notes |
| --- | --- | --- |
| O1 angle accuracy | ⬜ | Week 2 |
| O2 real time | 🟡 | 28 Nov takes (recording mode): wall slide 24.9 fps mean, lowest second 24; split squat 24.0 fps, lowest second 23 (docs/evaluation/o3-wall-slide.md, o3-split-squat.md); cue latency not measured. Timing log and protocol ready (docs/evaluation/o2-timing.md): 6 programme sets and one 2-minute set, run on the iPhone not done |
| O3 form agreement | 🟡 | Wall slide uneven elbows, held-out takes 2, 4, 6: caught 8/9, cues on good reps 0/15, on half-range reps 5/9, κ 0.60 (95% CI 0.31–0.89), developer only (D21; docs/evaluation/o3-wall-slide.md). Split squat partial depth, held-out obvious takes 2, 4: caught 6/6, cues on good reps 0/10, on trunk-lean reps 0/6, κ 1.00; mild take 6 not scored (counted 12/11) (docs/evaluation/o3-split-squat.md) |
| O4 usability | ⬜ | Week 3: UAT with 3 participants; SUS deferred (D21) |
| O5 rule engine safe | ✅ | PRs #6, #12: every red-flag path and rule entry tested; property tests caught 8/8 planted gate bugs (earlier tests 3/8) |

## 3. Known issues and decisions waiting

| Item | From | Needs |
| --- | --- | --- |
| Split squat says "each side" but only the left side is supported | #9 | Built in #17 (D29): left leg coached and saved when it ends, right side self-paced with Done or Skip; Done is stored as self-reported, Skip is not stored and does not count as a set. Check on the iPhone that the spoken prompt is heard in full |
| Programme lost when iOS kills the app after a permission change | #9 | Fixed in #15 (programme stored, restored through the rule engine); confirm on the iPhone once a cable or a debug-friendly network is available |
| Every red-flag "yes" goes to one routine advice screen, losing urgency for emergency symptoms | external review, 20 Nov | Built (D27, #16). Questions chosen and sourced (C3, C4; #18). No urgent question was included, so emergency symptoms have no screen in this version (limitation, see IQ-2). Rule-table content now sourced at provisional level (dosage research); no physiotherapist review (D21) |
| No emphasis question in either region (hips after D28, shoulders after D30) | #16, #19 | None for v1; IQ-4 is met by region choice only. Add one only if sourced and it changes sets (guard) |
| A tap on "Yes" to a red-flag question ends the intake at once, with no undo | #16 | By design (D27); check in UAT whether anyone taps it by mistake |
| First use is long (3 onboarding + 3 intake steps); no clear finish after the last set | external review, 20 Nov | Intake data part built (#16: sitting time and set-neutral emphasis questions removed). Onboarding is one page and the camera note moved to the first Start; the programme screen's main action leads to the next exercise and then Finish session, with a summary (D28, #17). UAT will show whether participants recognise the finish |
| Back on the coaching summary step discards a wall slide set (not saved); a split squat set is already saved when its left side ends, so Back keeps it | #17 (seen while building; per-side part since 26 Nov) | Fixed in the O2 timing PR (developer's decision, 28 Nov: save, don't ask): Android Back on the summary does what Done does, for every exercise; on iOS the edge swipe is turned off on the summary (as on the right-side step), so Done is the way out. Check on the iPhone |
| After Skip on the split squat right side, the main action offered the same set again | #17 review | Fixed in #17 (developer's decision, 26 Nov): the main action counts every set done, so it moves on; credit ("N of M sets done", completed) still counts only sets with the right side done |
| The left side's measured set was saved only when the summary's Done was tapped, so closing the app during the right side lost it | #17 review | Fixed in #17 (developer's decision, 26 Nov): saved when the left side ends; Done adds the right side to that set. A Skip is not stored, so history shows "right side not recorded" for both Skip and a right side never answered |
| Dev-only pose spike and recording screens can ask for the camera before the privacy note was seen (onboarding no longer includes it) | #17 review | Normal builds unaffected; add the note there if dev builds go to participants |
| An upside-down phone (camera at the bottom) gives inverted landmarks (head below hips); the framing gate (PP-2) does not catch it and the rep counter counts nonsense (split squat takes on 28 Nov: 18 and 25 "reps" of 11) | 28 Nov recordings | Developer chose not to fix before UAT (28 Nov). Mitigation: setup text and UAT script say "camera at the top". The posture check now refuses a capture with the head below the hips ("Turn your phone so the camera is at the top.", #33); coaching still does not |
| Lag before the camera preview appears on first start | #9 | Timing log measures tap to first camera frame and to first pose (O2 protocol); fix if large |
| Split squat rep levels (top 129, bottom 125, 28 Nov tuning takes) are tight: 4.7° above the lowest standing value, 0.7° from missing a held-out partial-depth rep; held-out take 6 counts 12/11 (two reps merged when the developer did not stand up, wobbles and a walk-to-phone frame counted). The 17 Nov and 26 Oct takes count 10, 12 and 10 | 28 Nov split squat takes | Check on the iPhone and in UAT; options later: a framing or stillness check before the set, or a range-based rep detector |
| Should a wording-only content change bump the content version? | #11 | Decision (D18) |
| Red-flag questions must be yes/no questions ending in "?" (copy guard) | #11 | Keep in mind when sourcing them. Each also needs a `level`, ordered urgent, then check first, then out of scope and may carry its own `advice` (D27) |
| PR #11 squash commit (b060b0e) says 116 app tests; the real count was 127 | #11 | Nothing (main not rewritten); cite the PR body, not the commit message |
| Coaching, programme, session summary, History and posture check screens have had no accessibility check (VoiceOver labels, large text, contrast, tap targets) | NF-8 accessibility pass, 29 Nov | A second pass once the parallel changes to those screens have landed; reuse `test/support/accessibility.dart` |
| A quick second tap on a red-flag "No" can land on the next question's "No" (already so before the accessibility pass; the next question's buttons sit in about the same place) | NF-8 accessibility pass review, 29 Nov | Decide before UAT whether the answers should ignore taps for a moment after each question changes, as the onboarding pages do |
| History shows form rule ids (e.g. `trunk_lean`), not cue text | #15 | Decide whether to show cue text from the exercise data before UAT |
| "Delete all my data" is only on the history screen, reached from the programme | #15 | Also offer it before a programme exists (intake screen)? |
| A wording-only content change regenerates the programme as a new record, so today's sets drop off the programme screen after a restart | #15 | Ties to the D18 version question |
| Pre-commit hook failed inside worktrees (Flutter read the repo's git variables and cached version 0.0.0-unknown) | #15 | Fixed in the hook; worktrees whose `core.hooksPath` points at the main checkout use the old hook until #15 is merged |

### Next verification steps (agreed 19 Nov)

In priority order. Device-only behaviour stays a manual check.

| Step | When | Covers |
| --- | --- | --- |
| ✅ Property tests for coaching maths: angles in [0, 180] or `null` (never NaN), a mirrored buffer converts to the same frame as an un-mirrored one, EMA gives the same result for one long gap or several short ones (constant target), rep state machine needs both thresholds and ignores jitter (hysteresis). 16 planted bugs: new tests caught 16/16, the existing suites 15/16 (missed: no clamp before `acos`, so a straight limb could read NaN) | Done 20 Nov (#13) | PP-3, PP-4, FC-6 (adds evidence; the fixture criteria for PP-3 and FC-6 still stand) |
| Fixture regression: replay recorded fixtures through `CoachingSession` and assert hand-counted reps, holds and form-rule triggers | As fixtures are recorded (stage 2) | FC-2–FC-6, O1, O3 |
| ✅ Storage contract tests: one suite (19 tests) on the in-memory fake and the SQLite store (sqflite_common_ffi), plus SQLite-only checks; round-trip of every entity, history order, rep-level flags, rule-table version, delete leaving no rows and no stored text in the file, settings cleared. Planted bugs: store 30/30, app wiring 16/16, review fixes 5/5, every test failing on at least one | Done 20 Nov (#15) | HE-1, HE-3, NF-5, FC-7, RE-5 |
| Written device smoke checklist (camera, overlay alignment, voice cues, live reps, red flag to advice, delete data), run on the iPhone and Android with date and result recorded here | Week 3 | NF-1, NF-9, NF-12, NF-13 |

## 4. Log

- **6 Oct:** Pivot from screening to exercise coaching; spec v0.1.
- **23 Oct:** Spec moved into the repo as v0.2; pose pipeline first (D8), plan compressed (D9).
- **26 Oct:** Pose types (#1). Camera and ML Kit spike on the iPhone (#2): about 24 fps, wall slide front view, front camera default. CI (#3). Recording-mode exception (D10) and fixture format (D11). Fixture recording and first 3 takes (#4).
- **27 Oct:** Smoothing, measurements, rep engine and form-rule evaluator (#5); rep and rule format (D12) and follow-ups (D13–D15).
- **27 Oct–16 Nov:** No work landed.
- **16 Nov:** Programme rule engine with red-flag gate (#6); D16–D19. Supervisor approved the pivot. No physiotherapist available; ethics covers surveys only. Re-plan, spec v0.3 (D20–D23).
- **17 Nov:** Onboarding, intake and programme screens (#7). Live coaching screen and split squat re-record, front leg nearest the camera (#8). Programme connected to coaching, full flow run on the iPhone (#9). Week 1 build done.
- **18 Nov:** Architecture guard tests and pre-commit hook (#10).
- **19 Nov:** Spec and CLAUDE.md brought in line with D21 and PRs #7–#10 (30c2ec1). Verification rules added to CLAUDE.md: every commit ends with a `Verified:` line, a new guard must be shown failing in a scratch copy, stop and hand over after three failed fix attempts, never `--no-verify`. Copy guard for NF-6, reviewer upgrades and a CI format check (#11). Property tests for the red-flag gate, checked against 8 planted bugs (#12). Progress page started.
- **20 Nov:** External review of the idea and flow adopted: research question reframed and v1 cut to wall slide and split squat (D26), red-flag action levels (D27), shorter flow (D28), split squat right side uncoached (D29). A second review amended D26 (held-out recordings; report catch rate and false-cue rate), D27 (urgent first; any yes exits at once), D28 (emphasis questions only if they change sets) and D29 (self-paced, Done/Skip instead of a timer); spec 5.2 corrected to D21. Red-flag and dosage research written (`docs/content/`). Storage decided: SQLite via `sqflite` (D24). Feature freeze removed (D25). Coaching-maths property tests (PP-3, PP-4, FC-6), checked against 16 planted bugs: new tests 16/16, existing suites 15/16 (#13).
- **23 Nov:** D28/D29 flow PR opened: one welcome page; camera-privacy note before the first camera request; one main action on the programme screen leading to Finish session and a summary (sessions now have a finish time); split squat right side self-paced with Done/Skip and stored as self-reported. Planted bugs: 7/7, 16/16, 19/19, review fixes 5/5. iPhone check not run (no data cable).
- **26 Nov:** Developer's answers on the #17 applied: after Skip the main action moves on; the left side is saved when it ends and Done adds the right side (schema 4, `coached_side`). Planted bugs 19/19.
- **26 Nov:** D30 / RE-6 PR opened: start at 1 set (wall slide 1 × 10, split squat 1 × 10 per leg); "How did that feel?" on the session summary with a pain note; Too easy or About right offers 2 sets next session (accept or decline), Too hard or no rating stays; v1 cap 2 sets, offered only if 2 sets fit the session time (RE-4). Schema 5 (`sessions.feel_rating`, `set_levels`). Overhead-stiffness question and rule removed. Planted bugs 22/22. iPhone check not run.
- **20 Nov:** Local storage, session history and delete-all (#15): SQLite store and in-memory fake behind `UserDataStore`, one contract suite on both; the app reopens at the stored programme; pre-commit hook fixed for worktrees. A combined local build of #14 and #15 passed all host checks. iPhone check not run yet (no data cable; school Wi-Fi blocks wireless debugging).
- **26 Nov:** Red-flag action levels and D28 intake data (#16): urgent, check first and out of scope levels, any "yes" exits to its level's advice; sitting time and set-neutral emphasis questions removed. Questions and the local emergency step are still placeholders. iPhone check not run (no data cable). Shorter flow and split squat right side (D28, D29) in progress in PR #17.
- **26 Nov (later):** Red-flag questions replaced with the developer's two sourced choices: C3 `rf_told_to_limit` (check first) and C4 `rf_injury_or_operation` (out of scope). No urgent question (developer's choice); the urgent advice keeps 999 in place of its placeholder. Credits: About and credits screen from History with the OGL v3.0 statement. Questionnaire version 0.4.0. Still placeholder: the file's emphasis question and session-time options, and the rule table (D21).
- **26 Nov:** Merged #17 (D28 shorter flow and clear finish; D29 split squat right side), #18 (sourced red-flag questions C3 and C4), #19 (D30: start at 1 set, "How did that feel?", offer 2 sets; merged after a conflict with #18 in `intake_questions.json` was resolved) and #20 (exercise evidence review for wall slide and split squat).
- **26 Nov:** Direction D31: a posture check (side view, measured against the user's own earlier checks, no diagnosis) plus upper-body coaching, gated on a repeatability spike. Pass mark fixed before any data: 3.38° (Xing et al., 2026), partial at 5.9° (Gallego-Izquierdo et al., 2020). Order amended: shoulders first; split squat stays as built and gets its cue after.
- **26 Nov:** Posture check spike (#21), frame-issue diagnostics (#22) and a 3-capture check (#23). Run on the iPhone, 21 trials: one capture partial (pooled MDC95 5.5°), three averaged 3.2°. Condition B was less noisy than A, probably order or practice. Results in `docs/spikes/posture-repeatability.md`. Debug builds were blocked by iOS ("in iOS 14+"); the spike runs as a profile build with recording mode, installed with `xcrun devicectl`.
- **27 Nov:** Multi-day posture run starts: one 3-capture check a day, 27 to 29 Nov.
- **27 Nov (later):** Copy guard blocks posture-improvement claims (D32): "improve(s/d) your posture", "better posture", "posture correction", and "for rounded shoulders" or "for pelvic tilt" as a purpose. Negated and question forms stay allowed; "posture check", "head angle" and "your posture over time" have allow-tests. Shown failing on planted copy in an asset and in a Dart string; real tree passes.
- **27 Nov (content release):** Shipped content set to provisional so a normal or profile build passes the placeholder gate (D19; the gate is unchanged). Dosage from docs/content/dosage-research.md: wall slide and split squat, 1 set of 10 (D30), 30 s rest, minSets 1; wall slide is strengthening (Q2). Push-up plus, W-pull, glute bridge and hip flexor stretch removed from the catalogue and base programmes (D22, D26). Timing values are developer estimates (RE-4), to be replaced in UAT. Rule table 0.4.0, questionnaire 0.6.0. Still not reviewed by a physiotherapist (D21). Verified: dart test, flutter analyze, flutter test; device: not run.
- **28 Nov:** Six wall slide takes (iPhone 16 Plus, front camera) committed as fixtures, notes added from the developer's confirmation and walk-to-phone tails trimmed. Setup text now matches the script's start (upper arms at shoulder height, forearms up the wall; PP-1). Rep levels re-derived from tuning takes 1, 3, 5 (top 1.05, bottom 1.35): every take counts 11/11; the 26 Oct take (other start position) counts 0. `uneven_elbow_height` set from tuning takes only (0.19, held 200 ms, cool-down 4000 ms, active at the top too). First O3 result on held-out takes 2, 4, 6: caught 8/9, 0/15 on good reps, 5/9 on half-range reps, κ 0.60 (0.31–0.89). `partial_range` stays disabled: the half-range reps reached nearly full height. Frame rate 24.9 fps (O2). Device: not run.
- **28 Nov:** iPhone check of the wall slide cue (#30, profile build): normal reps counted correctly from the forearms-up start, and "keep your elbows level" fired on deliberately uneven reps. Half-height reps tried once: not counted as reps and no false "keep your elbows level" cue (held-out data had 5/9 false cues on them, so one try does not rule it out); a user doing only half reps hears nothing (no half-range cue, D26).
- **28 Nov:** Plan changed to ordered stages with no dated targets; UAT moves to the end, once the product is finished (D35).
- **28 Nov:** Six split squat takes (iPhone 16 Plus, front camera, left side near) committed as fixtures, notes added from the developer's take log, no frame changed. Rep levels re-derived from tuning takes 1, 3, 5 (top 129, bottom 125) so partial-depth reps count. `partial_depth` set from tuning takes only (110°, cool-down 4000 ms; literature full depth about 76–85° [L1]; no published definition of partial depth). O3 on held-out takes: obvious takes 2, 4 caught 6/6, 0/16 false cues, κ 1.00; mild take 6 not scored (counted 12/11). No implausible frame inside any scripted rep. Frame rate 24.0 fps (O2). Rejected: a first batch with half-depth reps at about 90° and three upside-down takes. Device: not run.
- **28 Nov:** Posture check for users (HE-5, D31, #33). Entry on the programme screen and setup from the spike; 3 captures of 3 s, averaged. Retakes for a pose that is not side-on, a person not in the picture and an upside-down phone (head below hips, a new coach_core rule). The result shows plain values against the user's own earlier checks only; only values are stored (SQLite schema 6). Checks show in History and are cleared by delete-all. The trend view sits behind `trend.enabled` = false until O6 passes, with an MDC placeholder. Guards shown failing on planted violations (rule disabled; trend switched on). Spike screen kept for O6. Verified: dart test, flutter analyze, flutter test; device: not run.
- **29 Nov:** Accessibility pass on onboarding, intake, professional advice, content stop screens and About (NF-8, #34; no explicit accessibility requirement exists). Fixed: red-flag answers read as bare "Yes" and "No"; no headings; the loading spinner unlabelled; the content stop screens overflowed at large text; at three times the text size the welcome buttons left the disclaimer a 16-point strip; the step and About titles could be cut off; an intake page could open scrolled part way down. Tap targets, labels and contrast already passed Flutter's guidelines. Every new test was seen failing on a planted violation in a scratch copy. Verified: dart test, flutter analyze, flutter test; device: not run.
- **29 Nov:** Posture check (#33) tried on the iPhone: the 3-capture check and result screen work, and an upside-down phone shows the "camera at the top" warning. O6 day 2 recorded (day means so far 70.6° and 75.2°).
- **29 Nov:** Android Back on the coaching summary step now keeps the set, as Done does, for every exercise; on iOS the edge swipe is off there (FC-7; developer's decision: save, don't ask). O2 timing log for recording builds only (D10): delay from the camera frame that completes a rep to the speech engine's start, for cues and counts (D34, NF-2); camera start from "I'm set up" to the first frame and first pose; frames per second with busy-flag drops (NF-1). Saved to `Documents/timing/`, aggregates only, never in a normal build (guard `timing_log_guard_test.dart`, shown failing on injected violations). `tool/evaluate.dart timing` summarises the logs; protocol in docs/evaluation/o2-timing.md. Verified: dart test, flutter analyze, flutter test; device: not run.
