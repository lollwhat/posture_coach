# O1: joint angle accuracy against motion capture on REHAB24-6 (NF-3, D50)

Sprint module D8, 8 Dec 2026. Objective O1 asks whether 2D joint angles from pose landmarks are accurate enough to coach; NF-3 sets a *provisional* limit of **10° mean absolute error per joint**. The method changed for the sprint (D50): instead of a goniometer, MediaPipe 2D angles are compared with the REHAB24-6 motion-capture joints.

Dataset: Černek, Sedmidubský, Budíková, *REHAB24-6: Physical Therapy Dataset for Analyzing Pose Estimation Methods*, SISAP 2024 (doi 10.1007/978-3-031-75823-2_2; data doi 10.5281/zenodo.13305826), CC BY-NC 4.0. Only summary numbers are in this note; the fixtures and the per-recording CSV stay in `fyp-external-data/` (D50(f)).

## Result

| Joint | Exercises (view) | Side | MAE, MediaPipe 2D vs mocap 2D | NF-3 (≤ 10°, provisional) |
| --- | --- | --- | ---: | --- |
| Knee | Lunge and squat (side) | near | **6.2°** (lunge 8.3°, squat 4.3°) | pass |
| Elbow | Arm VW and push-up (front) | both | **8.9°** (Arm VW 6.1°, push-up 12.1°) | pass pooled; push-up alone over 10° |

Both joints pass on the pooled figure, which is the rule agreed before the run (below). The push-up elbow on its own does not: 12.1°, and 31.0° against the 3D mocap angle. The near knee in the lunge passes on its mean (8.3°) but has a long tail (95th percentile 24.8°), most of it on frames where MediaPipe's knee labels look crossed (16% of lunge frames; 6.7° without them).

## Method

Agreed with the developer before the run (8 Dec 2026):

- **Data.** The D3 fixtures (MediaPipe Pose Landmarker full, Route B; mocap 2D joints of the same camera, Route A) and the dataset's 3D mocap joints (30 fps, metres). All 10 subjects: D8 tunes nothing, so the held-out split does not apply. `--set tuning` gives the tuning subjects only, for module D6.
- **Frames.** Only frames inside labelled reps of the mocap fixture: reps excluded by the pre-registration (half-profile, extra person rated 2–3) and reps with `mocap_erroneous` are left out. Leg abduction (Ex4) is not part of D8.
- **Joints.** Knee: hip–knee–ankle, lunge (Ex5) and squat (Ex6), side view (camera 18). Elbow: shoulder–elbow–wrist, Arm VW (Ex2, camera 17) and push-up (Ex3, camera 18), front view. Mocap joints: `UpLeg`, `Leg`, `Foot`; `Arm`, `ForeArm`, `Hand` (D3 mapping).
- **Side.** The app measures the near-side knee (D15). Per recording, the near side is the hip nearer the camera, with the camera position found by fitting a projection matrix (DLT) from the 3D mocap joints to their 2D projection. The fit is exact (median reprojection error under 10⁻¹¹ px on every recording), and MediaPipe's z gives the same near side on 18 of 18 side-view recordings. The near side is the headline; the far side is shown beside it. Elbows: both arms, per side and together.
- **Likelihood.** A MediaPipe angle counts only if all three landmarks reach the app's likelihood threshold (`PoseFrame.defaultMinLikelihood`, 0.5, itself still a placeholder). No threshold on mocap.
- **Angles.** Raw per-frame 2D angles in image pixels, computed as `coach_core`'s `jointAngle` does; no smoothing (the app's EMA adds lag, which would mix timing into the angle error). 3D mocap angles use the same formula on x, y, z.
- **Comparisons.** A: MediaPipe 2D vs mocap 2D (the O1 figure). B: MediaPipe 2D vs mocap 3D. C: mocap 2D vs mocap 3D, the error of the 2D view alone, with no pose estimation.
- **Statistics.** Per joint, exercise and side: mean absolute error (MAE), SD of the absolute error, median, 95th percentile, signed bias (first minus second) with 95% limits of agreement (bias ± 1.96 SD), frames pooled, and the range of per-subject MAE. NF-3 is judged on each joint's pooled MAE in comparison A.
- **Alignment.** D3 placed the mocap rows to about ±1 frame; the headline MAEs are rerun with mocap shifted by −1 and +1 frame.

Script: `tool/datasets/rehab24_6/o1_angles.py` (tests in `test_o1_angles.py`), run with the D1 environment:

```bash
~/Desktop/fyp-external-data/venv/bin/python -I tool/datasets/rehab24_6/o1_angles.py
```

## Tables (all subjects)

36 recordings (9 per exercise; person 1 has no lunges, person 10 push-ups only, PM_121's reps all have mocap errors). Angles in degrees. Each comparison uses the frames where both its angles exist, so C (mocap only) can have more frames than A and B: on the push-up 10 598 per arm against 10 120 and 10 500 in A.

### A. MediaPipe 2D vs mocap 2D

| Joint | Exercise | Side | Frames | Subjects | MAE | SD | Median | P95 | Bias (95% LoA) | Subject MAE range |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | --- | --- |
| knee | Lunge (Ex5), side | near | 9013 | 8 | 8.3 | 8.0 | 5.8 | 24.8 | +1.4 (-20.9 to +23.8) | 2.8–12.3 |
| knee | Lunge (Ex5), side | far | 9013 | 8 | 11.5 | 9.1 | 9.9 | 28.4 | +10.5 (-9.6 to +30.5) | 3.0–17.7 |
| knee | Squat (Ex6), side | near | 9695 | 9 | 4.3 | 4.1 | 3.5 | 10.8 | +1.5 (-9.8 to +12.7) | 3.0–8.2 |
| knee | Squat (Ex6), side | far | 1285 | 5 | 5.2 | 3.4 | 4.7 | 11.4 | +3.6 (-6.4 to +13.6) | 3.5–9.0 |
| **knee** | **pooled** | **near** | 18708 | 9 | 6.2 | 6.6 | 4.3 | 19.6 | +1.5 (-16.1 to +19.0) | 2.9–9.9 |
| elbow | Arm VW (Ex2), front | left | 11662 | 9 | 7.1 | 10.0 | 4.8 | 19.0 | -1.4 (-25.3 to +22.5) | 2.6–16.4 |
| elbow | Arm VW (Ex2), front | right | 11662 | 9 | 5.2 | 4.8 | 3.8 | 14.5 | -0.5 (-14.3 to +13.3) | 2.1–9.3 |
| elbow | Arm VW (Ex2), front | both | 23324 | 9 | 6.1 | 7.9 | 4.3 | 16.7 | -1.0 (-20.5 to +18.6) | 2.7–11.8 |
| elbow | Push-up (Ex3), front | left | 10120 | 9 | 11.8 | 11.6 | 9.6 | 29.4 | +7.0 (-22.4 to +36.4) | 5.0–16.3 |
| elbow | Push-up (Ex3), front | right | 10500 | 9 | 12.4 | 8.4 | 11.3 | 28.3 | +9.4 (-13.5 to +32.3) | 4.2–20.0 |
| elbow | Push-up (Ex3), front | both | 20620 | 9 | 12.1 | 10.1 | 10.4 | 28.7 | +8.2 (-18.2 to +34.6) | 4.6–16.7 |
| **elbow** | **pooled** | **both** | 43944 | 10 | 8.9 | 9.5 | 6.5 | 24.4 | +3.3 (-21.4 to +28.0) | 4.6–13.8 |

### B. MediaPipe 2D vs mocap 3D

| Joint | Exercise | Side | Frames | Subjects | MAE | SD | Median | P95 | Bias (95% LoA) | Subject MAE range |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | --- | --- |
| knee | Lunge (Ex5), side | near | 9013 | 8 | 8.6 | 7.9 | 6.5 | 24.8 | +1.9 (-20.7 to +24.5) | 2.5–12.2 |
| knee | Lunge (Ex5), side | far | 9013 | 8 | 12.8 | 9.4 | 11.3 | 30.1 | +12.3 (-7.6 to +32.2) | 2.9–19.6 |
| knee | Squat (Ex6), side | near | 9695 | 9 | 5.3 | 4.7 | 4.4 | 12.9 | +4.6 (-5.8 to +15.0) | 2.5–12.3 |
| knee | Squat (Ex6), side | far | 1285 | 5 | 5.6 | 4.1 | 4.5 | 13.0 | +3.5 (-8.1 to +15.2) | 3.3–10.8 |
| **knee** | **pooled** | **near** | 18708 | 9 | 6.9 | 6.6 | 5.2 | 19.9 | +3.3 (-14.2 to +20.9) | 3.1–11.8 |
| elbow | Arm VW (Ex2), front | left | 11662 | 9 | 8.4 | 11.5 | 6.0 | 20.9 | +0.8 (-27.1 to +28.6) | 6.0–12.8 |
| elbow | Arm VW (Ex2), front | right | 11662 | 9 | 8.5 | 7.7 | 6.9 | 21.4 | -0.7 (-23.1 to +21.7) | 4.9–11.7 |
| elbow | Arm VW (Ex2), front | both | 23324 | 9 | 8.4 | 9.8 | 6.4 | 21.2 | +0.0 (-25.3 to +25.3) | 5.5–12.2 |
| elbow | Push-up (Ex3), front | left | 10120 | 9 | 40.0 | 29.8 | 34.1 | 93.0 | +39.5 (-20.4 to +99.3) | 22.6–49.5 |
| elbow | Push-up (Ex3), front | right | 10500 | 9 | 22.3 | 16.4 | 18.7 | 55.5 | +18.9 (-20.7 to +58.5) | 14.6–30.5 |
| elbow | Push-up (Ex3), front | both | 20620 | 9 | 31.0 | 25.5 | 24.3 | 82.5 | +29.0 (-25.4 to +83.4) | 18.6–37.1 |
| **elbow** | **pooled** | **both** | 43944 | 10 | 19.0 | 22.0 | 10.6 | 70.5 | +13.6 (-36.7 to +64.0) | 7.2–23.8 |

### C. mocap 2D vs mocap 3D

| Joint | Exercise | Side | Frames | Subjects | MAE | SD | Median | P95 | Bias (95% LoA) | Subject MAE range |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | --- | --- |
| knee | Lunge (Ex5), side | near | 9013 | 8 | 0.9 | 0.7 | 0.8 | 2.2 | +0.5 (-1.5 to +2.5) | 0.6–1.7 |
| knee | Lunge (Ex5), side | far | 9013 | 8 | 1.9 | 1.7 | 1.5 | 5.9 | +1.8 (-1.6 to +5.2) | 0.6–3.3 |
| knee | Squat (Ex6), side | near | 9695 | 9 | 3.1 | 3.4 | 1.9 | 10.9 | +3.1 (-3.4 to +9.7) | 1.0–5.8 |
| knee | Squat (Ex6), side | far | 9695 | 9 | 1.0 | 1.3 | 0.5 | 3.6 | -0.0 (-3.2 to +3.2) | 0.5–2.0 |
| **knee** | **pooled** | **near** | 18708 | 9 | 2.1 | 2.7 | 1.2 | 7.0 | +1.9 (-3.7 to +7.4) | 0.9–3.7 |
| elbow | Arm VW (Ex2), front | left | 11662 | 9 | 5.3 | 8.9 | 1.9 | 22.4 | +2.2 (-17.7 to +22.0) | 2.1–11.2 |
| elbow | Arm VW (Ex2), front | right | 11662 | 9 | 5.5 | 7.0 | 3.2 | 19.0 | -0.2 (-17.6 to +17.3) | 2.3–8.7 |
| elbow | Arm VW (Ex2), front | both | 23324 | 9 | 5.4 | 8.0 | 2.5 | 20.6 | +1.0 (-17.8 to +19.8) | 2.3–8.1 |
| elbow | Push-up (Ex3), front | left | 10598 | 9 | 34.0 | 30.2 | 24.7 | 93.0 | +33.6 (-26.6 to +93.7) | 18.3–48.1 |
| elbow | Push-up (Ex3), front | right | 10598 | 9 | 11.5 | 11.8 | 7.1 | 36.4 | +9.6 (-16.8 to +36.0) | 8.3–17.8 |
| elbow | Push-up (Ex3), front | both | 21196 | 9 | 22.7 | 25.6 | 13.1 | 80.9 | +21.6 (-30.5 to +73.6) | 14.1–30.8 |
| **elbow** | **pooled** | **both** | 44520 | 10 | 13.7 | 20.5 | 4.9 | 63.0 | +10.8 (-32.6 to +54.2) | 6.0–23.1 |

### Alignment sensitivity (MAE of the pooled headline, mocap shifted by -1, 0, +1 frame)

| Joint | Comparison | −1 | 0 | +1 |
| --- | --- | ---: | ---: | ---: |
| knee | A | 6.35 | 6.21 | 6.73 |
| knee | B | 7.01 | 6.87 | 7.32 |
| elbow | A | 8.95 | 8.93 | 9.20 |
| elbow | B | 19.03 | 19.02 | 19.21 |

### Frames MediaPipe could not measure (a landmark below likelihood 0.5), of in-rep frames with a mocap 2D angle

| Joint | Exercise | Side | Not measurable |
| --- | --- | --- | ---: |
| knee | Lunge (Ex5) | near | 0/9013 (0.0%) |
| knee | Lunge (Ex5) | far | 0/9013 (0.0%) |
| knee | Squat (Ex6) | near | 0/9695 (0.0%) |
| knee | Squat (Ex6) | far | 8410/9695 (86.7%) |
| elbow | Arm VW (Ex2) | left | 0/11662 (0.0%) |
| elbow | Arm VW (Ex2) | right | 0/11662 (0.0%) |
| elbow | Push-up (Ex3) | left | 478/10598 (4.5%) |
| elbow | Push-up (Ex3) | right | 98/10598 (0.9%) |

### Likely leg label swaps (side view, near knee)

A frame counts when both MediaPipe knee labels lie nearer the other side's mocap knee than their own (labels crossed). Only frames where MediaPipe measures both knees; in the squat that is only the 13% of frames where the far knee is measurable, so its row is not comparable with the squat's 4.3° in table A.

| Exercise | Frames | Likely swaps | Comparison A MAE without them |
| --- | ---: | ---: | ---: |
| Lunge (Ex5) | 9013 | 1440 (16.0%) | 6.7 |
| Squat (Ex6) | 1285 | 0 (0.0%) | 4.1 |

### Tuning subjects only (for module D6)

`--set tuning` (persons 1, 2, 3, 5, 6; 19 recordings): comparison A, pooled, knee near side 6.4° (median 4.6°), elbow both arms 8.3° (median 6.3°). Module D6's gate uses its own figures (median, per exercise); these are for reference.

## What the numbers say

**Not for choosing cues (developer's decision, 8 Dec 2026).** These figures use all 10 subjects, held-out ones included, for the squat, Arm VW and push-up, which modules E1–E3 build on. E modules must not use them to choose, change or drop a candidate measurement, threshold or rep level (pre-registration sections 2 and 6, D26, D50). Evidence of this kind for a new exercise comes from the same script with `--set tuning`, or from module D6, which uses tuning subjects only. The remarks below about E2 and E3 describe angle accuracy only.


- **Knee, side view.** The 2D side view loses little against 3D: mocap 2D vs 3D (C) differs by 2.1° (near knee, pooled), so the error against the 3D angle (B, 6.9°) is mostly the pose estimate (A, 6.2°), not the view. The squat's near knee is close (4.3°, 95th percentile 10.8°). The lunge's is worse (8.3°, 95th percentile 24.8°): in 16% of its frames both MediaPipe knee labels lie nearer the other leg's mocap knee, which looks like the left/right leg label swaps ML Kit shows on the developer's split squats (M14, `split-squat-leg-swaps.md`). This is a diagnostic, not a check of each frame; without those frames the lunge's MAE is 6.7°.
- **Far knee.** Worse in every comparison (lunge 11.5°, bias +10.5°), and in the squat 87% of frames have a far-side landmark below 0.5. The app measures the near side only (D15), so this supports that choice.
- **Elbow, Arm VW (front).** 6.1° in A. Against 3D the error is 8.4°, and the 2D view alone, with no pose estimate, already differs from 3D by 5.4° (median 2.5°, 95th percentile 20.6°): when the arms move towards or away from the camera, the front view does not show the true elbow angle. This matters for module E2's second candidate cue (the rep's largest elbow angle, front view).
- **Elbow, push-up (front).** 12.1° in A, over the provisional limit, and 31.0° against 3D; the 2D view alone already differs from 3D by 22.7°. The two arms differ a lot: the view alone gives 34.0° on the left arm and 11.5° on the right (B: 40.0° and 22.3°). That fits camera 18 not facing the push-ups square-on, so one arm is seen more end-on than the other, but this was not checked. The landmarks are also less sure (4.5% of left-arm frames below 0.5). The dataset's push-ups are against a table (D3 note). Module E3's candidate measurements use shoulder and wrist heights, not the elbow angle.
- **Alignment.** Shifting mocap by one frame either way changes the pooled MAEs by at most 0.52°, and the unshifted alignment gives the lowest MAE in every case, so the ±1 frame uncertainty from D3 does not change the result.

## Limitations

- **MediaPipe, not ML Kit.** The landmarks come from MediaPipe Pose Landmarker full, run offline on the dataset videos. ML Kit uses the same 33-landmark BlazePose family but a different model and input size; the app's own accuracy may differ. The iPhone check in each E module remains the final word.
- **Joint centres against surface landmarks.** Mocap joint centres come from a skeleton fitted to markers and sit inside the body; pose landmarks are estimated from the visible body surface. Part of every difference here is this systematic offset, not error in either.
- **Camera distance and setting.** The dataset's fixed room cameras (1920 × 1080) stand further away than a phone at 2–2.5 m, and the subjects wear mocap suits; module D6 measures that gap.
- **Frames pooled.** Successive frames are strongly correlated, so pooled statistics weigh long recordings more and the limits of agreement are per frame, not per rep. The per-subject MAE range is given for that reason.
- **Placeholder likelihood threshold.** 0.5 is the app's current placeholder (`TODO(threshold)`), not a measured value.
- **The 10° limit is provisional** (NF-3), and pooling the elbow's two exercises was decided before the run; read on its own, the push-up elbow is over it.
- **Reference angle.** The 3D mocap angle is the angle between skeleton segments, not a clinical goniometer reading.
