# O3: the existing cues and rep levels on REHAB24-6 (D50)

Sprint module D7, 8 Dec 2026. The split squat's rep levels and `partial_depth` cue, and the wall slide's `uneven_elbow_height`, were tuned on the developer's own takes (D26). This note runs them, unchanged, on people the app has never seen. **No threshold or rep level was changed because of these results** (sprint spec, module D7). Any change is a separate decision for the developer, after the sprint's evaluation is written.

Dataset: Černek, Sedmidubský, Budíková, *REHAB24-6: Physical Therapy Dataset for Analyzing Pose Estimation Methods*, SISAP 2024 (doi 10.1007/978-3-031-75823-2_2; data doi 10.5281/zenodo.13305826), CC BY-NC 4.0. Only summary numbers are in this note; the fixtures and the full tool output stay in `fyp-external-data/rehab24-6/` (D50(f)).

## Result

| What | Data | Result |
| --- | --- | --- |
| Split squat rep counting | 9 lunge recordings (Ex5, side view) of 8 subjects (persons 2–9; persons 1 and 10 have no lunges), all held out | **6 of 9** recordings within ±1 rep of the labelled count (67%, 95% CI 35–88%) |
| `partial_depth` on incorrect reps (catch rate, a lower bound) | 45 matched incorrect reps | **2/45** (4%, 95% CI 1–15%) |
| `partial_depth` on correct reps (false cues) | 35 matched correct reps | **8/35** (23%, 95% CI 12–39%) |
| Cohen's kappa | 80 matched reps | −0.17 (95% CI −0.36 to 0.03) |
| `uneven_elbow_height` on correct Arm VW reps | 18 reps (Ex2, front view), tuning subjects 1, 2, 3, 5, 6 only | **0/18** fired (95% CI 0–18%) |

**How to read the split squat figures.** They say less about the cue than the numbers suggest, for three reasons:

- **The dataset's "incorrect" is not "shallow".** The dataset's physiotherapist "suggested different exercise mistakes for each subject", and the exercise is defined as keeping a right angle at the front knee. Most incorrect lunges here went *deeper* than the correct ones: their lowest knee angle had a median of 80.1° (correct reps: 98.2°), and only 2 of 45 were above the cue's 110° (111.7° and 119.9°, both person 9). So the 4% catch rate says that these mistakes are not partial depth. It is not evidence that the cue misses shallow reps. The rate is a lower bound, as pre-registered (D50(d)).
- **The false cues are mostly one subject.** Person 9 did correct lunges with the lowest knee angle at 115–120°, and the cue fired on 5 of 5. Person 7 had 1 of 5 (115°) and person 5 had 2 of 7 (116° and 122°, both on the back knee, below). The other five subjects had none. The dataset's "correct" sets no depth that matches the developer's (good reps 76–92° on 28 Nov). Section 7's 10% limit on false cues is for new exercises; it is given here only for comparison, and 23% would not meet it.
- **In four recordings the app measures the back knee.** See the next section.

Three recordings were off by more than one rep, all from missed reps: PM_028 (person 3, 3 missed), PM_037 (person 4, 2) and PM_117a (person 9, 2). PM_104 (person 6) missed 1 and stays within ±1. There were no extra reps. PM_037 has reps that overlap more than one labelled rep (dataset reps 3, 6, 7, 9, 10); the tool listed these for a check against the video, which the developer did on 9 Dec (below). D8 found likely knee label swaps in 16% of in-rep lunge frames. The app's leg-swap repair (M14) was on, as in the app.

## Leading leg nearest the camera or not (step 2)

Every lunge recording has the person's left side nearest the camera (D8's camera-position method, which D6's toe-direction method agrees with on every recording both cover). So the two splits the module asks for are the same split:

- **leading leg near = left leg leading:** PM_021, 104, 117a, 117b, 125 (persons 2, 6, 9, 7). This is the app's setup (D15), and the app measures the front knee.
- **leading leg far = right leg leading:** PM_028, 037, 042, 112 (persons 3, 4, 5, 8). The app measures the near knee, which is the **back** knee. This is what the app would do if a user stood this way round. The depth check (D12) stays on, so the far front knee cannot be measured (pre-registered, developer's decision).

| Group | Within ±1 rep | Catch rate (lower bound) | False cues on correct reps | Kappa |
| --- | --- | --- | --- | --- |
| Leading leg near (left) | 4/5 recordings | 2/20 (10%, 95% CI 3–30%) | 6/19 (32%, 95% CI 15–54%) | −0.21 (−0.51 to 0.09) |
| Leading leg far (right) | 2/4 recordings | 0/25 (0%, 95% CI 0–13%) | 2/16 (13%, 95% CI 3–36%) | −0.10 (−0.34 to 0.14) |

The groups are small, and in them subject and leg cannot be told apart (each person did one leg). Person 9's shallow correct reps account for most of the near group's false cues.

**For the right-leg question (M13, D29).** No recording shows a right leg leading with the right side nearest the camera, which is the setup the app would use for the right leg. So the dataset gives **no direct evidence** on coaching the right leg. What it does show is that the left-leading recordings, which match the app's own setup, count 4 of 5 recordings within ±1. This does not change D29 by itself (sprint spec).

## The wall slide's elbow measure on Arm VW (step 3)

Arm VW (arms moving between a W and a V) is **a similar movement, not the wall slide**. The measure is the same one, the difference in elbow height between the two sides in shoulder widths. On the 18 correct Arm VW reps of the tuning subjects, the rule as shipped (above 0.19 for 200 ms) **never fired**. Per rep, the highest value held for 200 ms was 0.07–0.17 (median by recording 0.07–0.16). The highest was person 6 (0.13–0.17), the nearest to 0.19.

| Subject | Correct reps | Fired | Highest value held 200 ms |
| --- | --- | --- | --- |
| 1 | 4 | 0 | 0.07–0.13 |
| 2 | 2 | 0 | 0.10–0.15 |
| 3 | 4 | 0 | 0.07–0.08 |
| 5 | 4 | 0 | 0.09–0.11 |
| 6 | 4 | 0 | 0.13–0.17 |

For comparison, D6 found that the developer's own good wall-slide reps peak at 0.12–0.21 (median 0.17, no minimum duration), so on these figures 0.19 is nearer the developer's ordinary movement than the dataset subjects'. Only correct reps were read, as the module asks; incorrect Arm VW reps were not.

## Method

Pre-registered before any D7 run in [`rehab24-6-plan.md`](rehab24-6-plan.md), section 8 ("how module D7 is measured", developer's decisions, 8 Dec 2026):

- **All subjects held out for the existing exercises.** `tool/evaluate.dart` now reads a dataset fixture for `split_squat` or `wall_slide` as held-out whatever its subject's split (`TakeSet.forExercise`), and still checks the header against the split. `tune` and `screen` still refuse them.
- **Split squat.** `assets/exercises/split_squat.json` as on `main` (levels 129/125, 30° minimum excursion, `partial_depth` 110°), `--near-side left` on every recording, run by the app's own `CoachingSession`. Reps are matched to labels by time overlap (D5); missed and extra reps are rep-counting results and are not in the cue figures. Incorrect reps are the positives.
- **Elbow measure.** `uneven_elbow_height` from `assets/exercises/wall_slide.json` on app-smoothed frames, inside each labelled correct rep's time window, with no rep counting or phases (`lib/evaluation/window_rule.dart`). A rep fires if the measure stays above 0.19 on consecutive measurable frames for at least 200 ms.

Commands (from `packages/coach_core`, data folder `F=~/Desktop/fyp-external-data/rehab24-6/fixtures/mediapipe`):

```bash
dart run tool/evaluate.dart count --exercise ../../assets/exercises/split_squat.json --set held-out --near-side left $F/split_squat_side_*.json
dart run tool/evaluate.dart evaluate --exercise ../../assets/exercises/split_squat.json --rule partial_depth --near-side left $F/split_squat_side_*.json
dart run tool/datasets/rehab24_6/elbow_on_arm_vw.dart $F
```

The groups in step 2 are the same `evaluate` command on each group's files.

## Deviations and limitations

- **Tuning subjects' lunges were seen before (D5).** D5's smoke test ran the split squat's rep counts and one table of `partial_depth` values on persons 2, 3, 5 and 6 (plan section 8). Those subjects are held out for the split squat. Nothing was changed because of it.
- **The elbow measure was run on the tuning subjects only.** The plan's section 1 holds all 10 subjects out for the wall slide, but the same measure is E2's first candidate cue, and persons 4, 7, 8, 9 and 10 are E2's held-out subjects. Their Arm VW files were skipped on the header, before any frame was turned into a pose frame or measured. The 18-rep result is therefore 5 subjects, not 10.
- **The elbow figures were not blind.** D6 had already measured the same tuning subjects' correct Arm VW reps (highest elbow-height difference 0.08–0.19 shoulder widths, median 0.11, without the 200 ms minimum) before this run. The 0/18 result agrees with it, but it is not an independent look.
- **D8's knee angles covered every lunge recording,** held-out subjects included (angles against mocap only, no rep counts or cue figures).
- **Near sides of held-out recordings were known before the run** (D6's accepted deviation and D8's `near` column). They are inputs, not outcomes.
- **MediaPipe, not ML Kit,** on fixed room cameras further away than a phone, with the subjects in mocap suits (D6). D6 measured the gap and passed its gate. D6 also found that the dataset's lunges start upright (standing knee about 169°) while the developer stays bent between reps (about 150°).
- **Labels are the dataset authors'.** "Correct" and "incorrect" come from their physiotherapist, with a different mistake per subject. No physiotherapist reviewed this app (D21).
- **PM_037 video check (developer, 9 Dec).** The tool flagged dataset reps 3, 6, 7, 9 and 10 as overlapping more than one rep on the other side. Watched on camera 18: the person stood back up between reps 2 and 3 (around frame 355), and the video has 10 reps, as labelled. So the dataset's split is right, and the app counted reps 2 and 3 as one long rep (frames 311–413), matched to rep 3; rep 2 is a missed rep, and rep 4 (frames 414–472), for which the app counted nothing, is a second. Reps 6/7 and 9/10 were flagged only because the previous app rep ends 2 frames into the next labelled rep; their matches are clear. No figure changes: both misses were already counted as missed, and every matched rep keeps its label.
