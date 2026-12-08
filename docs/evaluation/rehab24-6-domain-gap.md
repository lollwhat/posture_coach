# REHAB24-6 domain-gap check (sprint module D6, D50)

Run 8 Dec 2026 on **tuning subjects only** (persons 1, 2, 3, 5, 6; no lunges for person 1), with one deviation, below. The Dart tool reads only each file's header for held-out subjects and the developer's held-out takes; their frames are never decoded or measured. How each figure is measured was pre-registered before the run (`rehab24-6-plan.md` section 5, and section 8's amendment of 8 Dec on the D6 gate).

Dataset: Černek, Sedmidubský, Budíková, *REHAB24-6: Physical Therapy Dataset for Analyzing Pose Estimation Methods*, SISAP 2024 (doi 10.1007/978-3-031-75823-2_2; data doi 10.5281/zenodo.13305826), CC BY-NC 4.0. The landmarks are MediaPipe Pose Landmarker (full), run offline by module D3's converter. The reference is the dataset's mocap 2D joints projected into the same camera. No dataset file or landmark is in the repository.

**Data:**
- Lunge (Ex5): side view, camera 18, recordings PM_021, PM_028, PM_042, PM_104.
- Arm VW (Ex2): front view, camera 17, recordings PM_003, PM_014, PM_025, PM_040, PM_102.

**How to rerun** (dev machine, not CI):

```bash
~/Desktop/fyp-external-data/venv/bin/python -I tool/datasets/rehab24_6/near_side.py
```

```bash
cd packages/coach_core && dart run tool/datasets/rehab24_6/domain_gap.dart ~/Desktop/fyp-external-data/rehab24-6/fixtures test/fixtures/recorded
```

## Deviation: near side computed for held-out recordings

The first run of `near_side.py` (8 Dec, before the review) read every side-view mocap fixture, held-out subjects included. It computed the facing direction, from the mocap toes only, for the held-out lunges (PM_037, PM_112, PM_117a, PM_117b, PM_125) and squats (PM_038, PM_113, PM_118, PM_126). The result was the same as on the tuning recordings: left side near in every frame.

- **What was not done:** no angle, likelihood, rep count or cue was computed on held-out data. Facing direction is not an outcome or a threshold input, so nothing was tuned on it.
- **Fix:** the script now reads tuning subjects only (tested), and its output file was rewritten with the 9 tuning recordings.
- **Held-out near sides:** module D8 (#69) found the near side of all 18 side-view recordings from the camera position, and it agrees with `near_side.py` on the 9 tuning recordings both cover. D7 and E1 can use D8's result for the held-out recordings.

## Gate (pre-registration section 5)

| Criterion | Value | Limit | Result |
| --- | --- | --- | --- |
| 1. Lunge, near-side knee angle, median abs. difference MediaPipe − mocap (4653 frames) | 8.8° | ≤ 10° | met |
| 1. Arm VW, elbow angle, both elbows pooled (13 732 frames) | 4.1° | ≤ 10° | met |
| 2. Lunge, frames with near-side hip, knee or ankle below 0.5 (13 291 frames) | 0.0% | ≤ 20% | met |
| 2. Arm VW, frames with a shoulder, elbow or wrist below 0.5 (21 099 frames) | 5.5% | ≤ 20% | met |

All four criteria are met. Under the pre-registered rule, this result is **go**.

**Decision (developer, 8 Dec 2026): go.** E1–E4 tune on the dataset's tuning subjects plus the developer's tuning takes. The developer accepted the near-side deviation below as reported. Each E module's iPhone check stays the final word.

### Caveats

- **The lunge knee is close to the limit.** It is 8.8° against 10°. Per recording, the figure ranges from 4.8° (PM_104) to 12.3° (PM_028), and the 90th percentile is 18.5°. MediaPipe reads the knee about 5° straighter than mocap (median signed difference +5.0°). Part of this is the two skeletons, not MediaPipe's error: mocap joint centres sit inside the body, while landmarks are estimated from its surface (module D8 quantifies this).
- **The near side comes from the mocap toes.** The 4 tuning lunges (and the 5 tuning squats) all face image left, so the left side is near, in 100% of rep frames. This was checked on D3's hand-check overlay of PM_021: the person faces image left.
- **These are MediaPipe results, not ML Kit results.** Each E module's iPhone check stays the final word.

## Step 1: MediaPipe against mocap

These are frames inside labelled, kept reps where both sources measure the value. Frames are raw, without the app's smoothing.

| Measure | Median abs. diff | Median diff (MediaPipe − mocap) | 90th pct abs. diff | Per recording, median abs. |
| --- | --- | --- | --- | --- |
| Lunge, near-side knee angle | 8.8° | +5.0° | 18.5° | 4.8–12.3° |
| Arm VW, left elbow angle | 4.3° | −0.4° | 13.4° | 2.1–5.9° |
| Arm VW, right elbow angle | 3.8° | +0.1° | 12.2° | 2.4–8.1° |
| Arm VW, wrist height above shoulders (mean) | 0.120 sw | −0.118 sw | 0.220 sw | 0.065–0.159 sw |
| Arm VW, elbow height above shoulders (mean) | 0.048 sw | −0.030 sw | 0.136 sw | 0.021–0.113 sw |
| Arm VW, left–right elbow height difference (wall slide's `uneven_elbow_height` measure) | 0.027 sw | +0.008 sw | 0.067 sw | 0.022–0.052 sw |

sw = shoulder widths, as each source measures them.

**Wrist height.** MediaPipe puts the wrists lower relative to the shoulders than mocap does in every recording: by 0.06–0.16 shoulder widths per recording, 0.12 pooled. This is a systematic offset, most likely from where each skeleton places the shoulder and wrist points. A threshold or rep level on wrist height tuned on dataset landmarks may therefore not carry over to ML Kit unchanged (E2).

**Uneven elbows.** The left–right elbow difference agrees closely (median 0.027 sw), because a shared offset cancels out.

## Step 2: dataset against the developer (tuning takes 1, 3, 5 of 28 Nov)

Values are per rep, with the app's smoothing.
- **Dataset:** the tuning subjects' correct reps.
- **Developer:** the good reps of the tuning takes, found by position from the reps the app counts. All three takes of each exercise count exactly their script's reps.
- **Measurement span:** from 2 s before each rep (never before the previous rep's end) to its end, to take in the starting position. The 2 s is a tool setting, not a threshold.
- **Not applied:** the split squat's leg-swap repair (M14), so one developer bottom of 75.0° is the known swap frame (`split-squat-leg-swaps.md`).

**Knee angle, near side (degrees):**

| Value | Source | Reps | Median | IQR | Range |
| --- | --- | --- | --- | --- | --- |
| Standing | REHAB24-6 lunge | 17 | 168.9 | 165.1–179.8 | 161.2–180.0 |
| Standing | Developer split squat | 15 | 150.4 | 148.0–156.8 | 133.7–174.1 |
| Bottom | REHAB24-6 lunge | 17 | 80.3 | 75.2–89.8 | 69.8–103.6 |
| Bottom | Developer split squat | 15 | 83.0 | 81.5–87.8 | 75.0–92.2 |

**Comparing the knees.** The bottoms are similar. The standing angles are not: the dataset's lunges start from standing upright, while the developer stays in the split stance with the front knee bent between reps. That is a difference between the two exercises, not between the pipelines. Rep levels for an exercise that starts upright (E1 squat) should come from data that starts upright too.

**Arm VW against the wall slide (shoulder widths):**

| Value | Source | Reps | Median | IQR | Range |
| --- | --- | --- | --- | --- | --- |
| Wrist height, lowest | REHAB24-6 | 18 | 0.07 | −0.00–0.25 | −0.24–0.48 |
| Wrist height, lowest | Developer | 15 | 0.27 | 0.24–0.35 | 0.02–0.70 |
| Wrist height, highest | REHAB24-6 | 18 | 1.59 | 1.41–1.62 | 1.32–1.69 |
| Wrist height, highest | Developer | 15 | 1.66 | 1.63–1.71 | 1.52–3.15 |
| Elbow height, lowest | REHAB24-6 | 18 | −0.52 | −0.64 to −0.46 | −0.71 to −0.27 |
| Elbow height, lowest | Developer | 15 | −0.53 | −0.55 to −0.46 | −0.76 to −0.08 |
| Elbow height, highest | REHAB24-6 | 18 | 0.71 | 0.66–0.73 | 0.63–0.75 |
| Elbow height, highest | Developer | 15 | 0.76 | 0.74–0.81 | 0.62–1.38 |
| Elbow height difference, highest | REHAB24-6 | 18 | 0.11 | 0.09–0.14 | 0.08–0.19 |
| Elbow height difference, highest | Developer | 15 | 0.17 | 0.16–0.19 | 0.12–0.21 |

**Comparing the arms:**
- **Similar:** the peak heights and the elbow ranges.
- **The W start:** the dataset's lowest wrist position is lower than the developer's wall-slide start.
- **Uneven elbows:** the dataset's correct reps reach a smaller left–right elbow difference (median 0.11) than the developer's good reps (0.17). The developer's good reps peak close to the wall slide's 0.19 threshold.
- **Not yet checked:** one developer rep reaches a wrist height of 3.15 and an elbow height of 1.38. That is not a plausible arm position and looks like a landmark error. It is reported as measured.

This is a similar movement, not the same exercise.

## Step 3: pipeline behaviour

**Likelihood (criterion 2's data).**
- **Lunge:** no frame of the four lunge recordings has the near-side hip, knee or ankle below 0.5.
- **Arm VW:** 5.5% of all frames (1164) fall below, all of them outside reps. No rep frame is below 0.5.
- **Where:** most of the 1164 are in PM_102 (18.8% of its frames) and PM_014 (3.7%). 1146 of them have the left elbow below 0.5.

**Side-view plausibility check with MediaPipe's z.** The app's `nearSideFromDepth` check, run on raw MediaPipe frames with the near side known from the mocap toes, passes in 100% of the lunges' 13 291 frames (4653 rep frames): never the opposite side, never undecided. MediaPipe's z orders the near and far shoulder and hip correctly here. That says nothing about ML Kit's z: on the 26 Oct rear-camera take the check failed in 28 of 386 pose frames, 21 of them on depth order (`plausibility.dart`).

## Limitations

- **MediaPipe, not ML Kit.** MediaPipe Pose Landmarker (full) stands in for ML Kit's base model; they are not identical.
- **Reference skeleton.** Mocap joint centres sit inside the body, while the landmarks are estimated from its surface. Some of the step 1 differences, especially the wrist-height offset, are differences between skeletons, not errors.
- **Camera setting.** The dataset's fixed room cameras are further away than a phone at 2–2.5 m, and the subjects wear mocap suits.
- **Alignment.** Mocap and video frames are aligned to about ±1 frame on Arm VW (module D3), which adds to the angle differences during fast movement.
- **Small samples.** There are 4 lunge and 5 Arm VW recordings, and 17 and 18 correct reps for step 2.
