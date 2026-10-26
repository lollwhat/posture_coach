# Increment 1 pose spike: results

Step 2 of Increment 1 (`docs/requirements.md` section 11.1). Goal: check that live on-device pose estimation is fast enough (NF-1, O2), that the overlay lines up with the body (FC-1), and how visible each exercise's required joints are per camera and view, before form rules and thresholds are built.

Date: 26 Oct 2026. Branch: `claude/pose-adapter-spike-7c0fe1`.

## Setup

| Item | Value |
| --- | --- |
| Device | iPhone 16 Plus (`iPhone17,4`), iOS 27.0.1 |
| Build | Flutter profile build (debug builds are slower and not representative) |
| Detector | ML Kit pose, `PoseDetectionMode.stream`, base model |
| Capture | `ResolutionPreset.medium`, BGRA, upright 480x640 portrait |
| Pipeline | Busy flag: frames arriving while the detector is busy are dropped, never queued |
| Subject | One person (the developer), one session, indoor room light |
| Runs | 6 runs, 15.6 to 21.1 s each (shorter than the planned 30 to 40 s) |

Only aggregate metrics were kept (counts, latency percentiles, likelihood histograms). No frames or landmark streams were stored or sent (NF-4).

How each metric is measured:
- **Processed fps** is detector results per second. Means divide the frame count by the time from first to last frame, which overstates fps by about one frame per run (about 0.05 fps on a 20 s run). `min 1s` is the lowest count in any whole 1-second window, which is the "sustained" figure for NF-1.
- **Latency** is the time from handing a frame to ML Kit to receiving its result. It includes the plugin's platform-channel copy and image conversion.
- **Visibility** is the share of processed frames in which a joint's likelihood was at or above a level. Frames with no pose count as not visible. "All" means every required joint cleared the level in the same frame.

## Frame rate and latency (NF-1, O2)

| Run | Camera fps | Processed fps (mean) | Processed fps (min 1 s) | Dropped | Latency p50 / p95 / max (ms) |
| --- | --- | --- | --- | --- | --- |
| Split squat, side, front cam | 26.5 | 26.6 | 24 | 0 | 17.2 / 19.8 / 24.6 |
| Split squat, side, rear cam | 24.1 | 24.1 | 23 | 1 | 16.7 / 19.7 / 47.7 |
| Wall slide, front, front cam | 25.0 | 25.0 | 24 | 0 | 17.7 / 19.6 / 20.9 |
| Wall slide, front, rear cam | 24.0 | 24.1 | 23 | 0 | 18.2 / 21.5 / 28.3 |
| Wall slide, side, front cam | 25.0 | 25.0 | 24 | 0 | 21.9 / 25.1 / 27.9 |
| Wall slide, side, rear cam | 24.2 | 24.1 | 24 | 0 | 23.5 / 27.5 / 36.2 |

- **NF-1 (≥ 20 fps sustained, provisional) is met under spike conditions** on this device in every run: the lowest whole second was 23 fps. Spike conditions means pose detection and overlay only, with no smoothing, rules or voice cues running yet, and six runs of 21 s or less. NF-1 is defined "during coaching", so it must be re-checked once those are in.
- **The camera, not the detector, limits the rate.** Detector latency (p95 ≤ 27.5 ms) is well under the ~40 ms between frames, so almost no frames were dropped. The camera delivered only 24 to 26.5 fps. A likely cause, not yet tested, is auto-exposure lengthening frame time in indoor light; a run in bright light would confirm it. The margin over 20 fps is therefore small and depends on lighting, not on processing.
- Detector latency of about 17 to 24 ms leaves room for smoothing, angles and rules inside the frame budget. This is not cue latency (NF-2); that is measured once cues exist.

## Landmark visibility

The likelihood level that will gate coaching (PP-2) is still `TODO(threshold)`. The tables give the distribution at four reporting levels so it can be chosen. The levels are reporting cut points, not proposed thresholds.

### Raw: share of all processed frames, all required joints at once (≥ 0.5 / 0.7 / 0.8 / 0.9)

| Exercise and view | Front camera | Rear camera |
| --- | --- | --- |
| Split squat, side | 68 / 51 / 39 / 18 % | 68 / 57 / 41 / 27 % |
| Wall slide, front view | 97 / 95 / 94 / 93 % | 83 / 82 / 82 / 80 % |
| Wall slide, side view | 100 / 99 / 97 / 96 % | 69 / 68 / 68 / 67 % |

Frames with a pose detected: front camera 99 to 100 % in every run; rear camera 84 %, 87 % and 79 %.

### Rear-camera runs counted over frames with a pose only

On the rear camera you can't see the screen, so you have to walk to the phone to tap Measure and Stop. Those runs include seconds with nobody in frame, which shows up as an equal drop across every joint at every level. Dividing by the share of frames with a pose removes most of that setup time:

| Exercise and view (rear camera) | All required joints, frames with pose (≥ 0.5 / 0.7 / 0.8 / 0.9) |
| --- | --- |
| Split squat, side | 81 / 68 / 49 / 32 % |
| Wall slide, front view | 95 / 94 / 94 / 92 % |
| Wall slide, side view | 87 / 86 / 86 / 84 % |

This correction is approximate: walking in and out also produces partial-body frames, which it does not remove.

### Per joint, split squat (side view)

| Joint | Front cam (≥ 0.5 / 0.7 / 0.8 / 0.9) | Rear cam, frames with pose (≥ 0.5 / 0.7 / 0.8 / 0.9) |
| --- | --- | --- |
| Shoulders | 96 / 96 / 96 / 96 % | 95 / 95 / 94 / 94 % |
| Hips | 95 / 93 to 94 / 92 to 93 / 90 to 91 % | 95 / 94 / 94 / 94 % |
| Knees | 89 / 83 to 84 / 78 / 70 % | 94 to 95 / 92 to 93 / 89 to 91 / 84 to 86 % |
| Ankles | 70 to 71 / 54 to 59 / 43 to 47 / 22 to 27 % | 84 / 69 to 73 / 53 to 61 / 35 to 42 % |

The wall slide joints (shoulders, elbows, wrists, hips) were at 94 to 100 % at every level on the front camera, in both views. The appendix has the full per-joint figures for each run.

### What the distributions show

- **Upper-body joints split cleanly into high and low.** For shoulders, elbows, wrists and hips, the share barely changes between 0.5 and 0.9, so the gating threshold matters little for wall slide.
- **Ankles, and to a lesser degree knees, vary across the whole range.** For split squat the threshold choice decides how often coaching can run. On the front camera, all required joints clear 0.9 in only 18 % of frames, and 0.5 in 68 %. The ankle is the limiting joint, and the knee angle needs it.
- **Likelihood does not detect occlusion.** In side views the far-side joints (hidden behind the body) scored as high as the near side, for example 100 % for both elbows in wall slide side view. ML Kit's likelihood means "in frame", not "visible", so far-side positions in a side view are estimates. The subject confirmed being fully side-on, with the far arm hidden behind the body, for the side-view runs. Side-view rules must use only the near side, chosen by the setup (PP-1 placement guidance), not by likelihood.

## Overlay alignment, rotation and mirroring (FC-1)

Checked live on the device:
- **Alignment:** the skeleton sits on the body on both cameras.
- **Mirroring:** raising the anatomical left arm moves the orange (left) limb on both cameras. The front preview is mirrored like a selfie; the rear preview is not.
- **Rotation:** frames arrive upright at 480x640.

How mirroring and rotation are handled:
- **Mirroring:** on iOS the camera plugin mirrors front-camera frames (`isVideoMirrored`), so ML Kit labels the user's left as "right". The adapter (`lib/platform/pose/mlkit_pose_converter.dart`) undoes this once: it flips x and swaps left/right. `PoseFrame`s are therefore always in non-mirrored camera coordinates with anatomical labels. The overlay mirrors x again for display only.
- **Rotation:** the iOS plugin rotates frames through the capture connection, and ML Kit's iOS bytes path ignores the rotation field. The app UI and capture orientation are therefore locked to portrait-up, and frames arrive upright at 480x640.
- **Android** uses a different path: rotation passed to ML Kit, frames not mirrored. That path is implemented and unit-tested but **not run on a device** (NF-12).

## Problems found

1. **Crash on camera switch (fixed).** The preview could rebuild from a camera controller that had already been disposed. The preview now follows a notifier that is cleared, and a frame awaited, before disposal.
2. **Live fps readout froze after a camera switch (fixed).** The pipeline clock restarted while the live stats window did not, so timestamps went backwards and the per-second calculation threw. The clock is now monotonic, live stats reset on restart, and `PoseStreamStats` skips out-of-order timestamps, with a regression test. These runs were made on the build that still had this bug. Measurement reports were not affected, because each one starts after the switch; only the on-screen readout was.
3. **Rear-camera runs include setup time.** See the visibility section above. A countdown before Measure (and auto-stop) would remove this in later measurements.
4. **Far-side joints in side views are estimates** with high likelihood (see above).
5. **Portrait only.** FC-1's acceptance mentions both orientations. Landscape needs rotation handling for the iOS bytes path and is not done.
6. **Untethered testing needs a profile build.** A debug build depends on the Mac connection, which dropped once over Wi-Fi.
7. **Minor:** a run can count one more processed frame than delivered frames, when a frame delivered just before Measure finishes after it. This is negligible.
9. **Fixed after the runs** (from code review): two overlapping camera starts, such as a quick double tap on Switch camera, could leave an old camera streaming; a non-platform detection error could block camera teardown; and a report's `image` field showed `-` if nobody was in frame when Stop was pressed (two of the appendix reports). None of these affected the measured numbers.
8. **Plugin overhead:** the ML Kit iOS plugin copies each frame and builds a `CIContext` per call. That cost is inside the measured latency, which is still well within budget.

## Recommendations

### Wall slide view: front view

- The wall slide arm movement (arms sliding up the wall) happens mostly in the frontal plane. That is the camera plane in a front view, so 2D angles (CLAUDE.md: angles are 2D) can measure it.
- In side view the same movement is largely toward and away from the camera, so 2D angles would distort it, and the far arm is hidden.
- Front-view visibility was 93 % of frames with every required joint at ≥ 0.9 on the front camera. Both sides are genuinely visible.
- Side view scored higher on paper, but that comes from occluded far-side joints still reporting high likelihood, so it is not a point in its favour.

### Default camera: front, provisionally

- **Frame rate:** front and rear both met NF-1, and fps is camera-limited on both.
- **Visibility:** the corrected rear numbers are similar for wall slide. They look better for split squat ankles (≥ 0.9: 35 to 42 % vs 22 to 27 %), but that comes from one short run each, with an approximate correction and uncontrolled distance and framing. It is not enough to choose a camera.
- **Usability:** the front camera lets the user see the overlay and start and stop without walking to the phone, which is how coaching will be used. The rear camera needs voice-only feedback and a countdown.
- **Proposal:** default to the front camera, keep the toggle, and re-check split squat ankle visibility in a controlled front-vs-rear comparison (same distance, framing and light, ≥ 30 s, countdown start) before the split squat rules are finalised.

### Next steps for thresholds and exercises (for the developer to decide)

- Choose the PP-2 likelihood threshold from the distributions above, separately for ankles if needed. Upper-body joints are insensitive to the choice.
- Split squat is the weaker exercise because of ankle visibility. If ankle visibility stays low in the controlled re-test, consider the risk in section 11.2 ("drop or replace weak exercises early").
- Repeat on a mid-range Android phone. O2 is about a mid-range phone, and the iPhone 16 Plus is high-end.

## Limitations

- Single subject, single session, single device, uncontrolled lighting and distance.
- Short runs (15.6 to 21.1 s instead of 30 to 40 s) and one run per cell.
- Rear-camera runs contain setup time (corrected approximately).
- The optional high-resolution run was not done, so the fps cost of 720x1280 is unknown.
- Likelihood is ML Kit's in-frame likelihood. Angle accuracy (O1) is not measured here; that is the Increment 1 baseline step.

## Follow-up: split squat front vs rear camera, from fixtures (26 Oct)

This is the controlled re-test that the default-camera recommendation asked for. It uses the first recorded fixtures (step 3a, `packages/coach_core/test/fixtures/recorded/`, format D11). Both takes were recorded on the same day, iPhone 16 Plus, 480x640, base model. The plan asked for at least 30 s per take. These have about 12 to 19 s of reps because the developer's reps take 1 to 2 s; the developer accepted the shorter takes.

**Setup.** Split squat, side view, left side to the camera, 11 reps per the script `split_squat_side_v1`. Same taped foot positions, phone position, distance and room light for both takes; only the camera changed, with the phone upright in portrait. One take per camera, about 12 to 19 s of reps each. The rear take was faster (reps about 1.2 s against about 1.8 s).

**Rep window, share of all frames (≥ 0.5 / 0.7 / 0.8 / 0.9):**

| | Front camera (2.0 to 21.0 s, 465 frames) | Rear camera (3.0 to 15.8 s, 307 frames) |
| --- | --- | --- |
| Frames with a pose | 100 % | 87 % |
| Each knee | 100 / 100 / 100 / 100 % | 87 / 87 / 87 / 87 % |
| Each ankle | 100 / 100 / 100 / 100 % | 87 / 87 / 87 / 87 % |
| All 8 split squat joints | 100 / 100 / 100 / 100 % | 87 / 87 / 87 / 87 % |
| Facing (nose vs shoulders) consistent, pose frames | 100 % | 74 % |

What this shows:
- **Ankle visibility is no longer the limiting factor on the front camera.** In the spike, all required joints cleared 0.9 in only 18 % of front-camera frames, with the ankles limiting. Here every joint cleared 0.9 in every frame. The spike's distance and framing were not controlled, and this take had the whole body in frame from the start, so framing is the likely cause. That is a hypothesis, not a measurement.
- **The rear camera did worse, not better,** reversing the spike's tentative result. It lost the pose in 13 % of rep-window frames. In 26 % of its pose frames, the facing direction flipped, which is a likely left/right swap, yet likelihood stayed near 1.
- **Likelihood was close to all-or-nothing in both takes.** The levels from 0.5 to 0.9 give the same shares. So, with these takes, the PP-2 threshold choice matters little, and likelihood does not catch wrong estimates such as left/right swaps. A plausibility check (for example, near-side joints staying on the expected side) may be needed alongside it. That is a design question, not a threshold.
- **Recommendation unchanged: keep the front camera as the default.** These takes add evidence for it. They are still one take per camera, by one person.

Also seen in the fixtures:
- **Phone orientation matters.** An earlier rear take had the phone in landscape. The app assumes portrait, so the body lay sideways in the image and ML Kit's output was unusable: knee angles jumped between 0 and 175°. That take was not committed. PP-1 placement guidance should say to keep the phone upright.
- **Deliberate trunk lean (reps 6 to 8) barely shows in 2D.** Trunk tilt from vertical was 8 to 21°, the same range as the good reps. Partial depth (reps 9 to 11) is clear: the front knee bottomed out at about 100 to 110° against 65 to 90°. Before a trunk-lean rule's threshold is chosen, check whether lean is measurable from this view at all.
- **Wall slide (front view) faults:**
  - Uneven elbow height (reps 6 to 8) is clear: about 25 to 45 px between the elbows, against about 5 to 10 px in the good reps.
  - Partial range is modest and visible only in reps 10 and 11, not rep 9: wrists peaked about 32 to 35 px above the shoulders, against about 40 to 43 px.
  - The developer's comfortable range topped out with the wrists at about nose height, not overhead.

The rep-window figures were computed from the committed fixture JSON over the windows stated in the table, chosen by eye from the knee-angle trace. `dart run tool/fixture_report.dart` gives whole-take figures, including the standing time at the start and end.

The pixel distances and angles above describe one person at one distance, so they don't carry over to other distances or bodies. They show only whether a deliberate fault is visible in 2D. **They are not candidate thresholds.** Form-rule thresholds stay `TODO(threshold)` until the baseline and physiotherapist review set them.

## Appendix: raw reports

Reports as produced by the app, aggregates only.

```text
=== POSE_SPIKE_REPORT ===
setup: splitSquatSide camera: front resolution: medium image: 480x640
os: ios Version 27.0.1 (Build 24A446)
duration_s: 19.7
frames: delivered=522 dropped=0 processed=523 with_pose=520
fps: camera=26.5 processed_mean=26.6 processed_min_1s=24 processed_p10_1s=24
latency_ms: p50=17.2 p95=19.8 max=24.6
likelihood >= 0.5 / 0.7 / 0.8 / 0.9 (share of processed frames):
  leftShoulder: 96% / 96% / 96% / 96%
  rightShoulder: 96% / 96% / 96% / 96%
  leftHip: 95% / 94% / 93% / 90%
  rightHip: 95% / 93% / 92% / 91%
  leftKnee: 89% / 83% / 78% / 70%
  rightKnee: 89% / 84% / 78% / 70%
  leftAnkle: 70% / 59% / 47% / 22%
  rightAnkle: 71% / 54% / 43% / 27%
  ALL tracked: 68% / 51% / 39% / 18%
  ALL left side: 70% / 59% / 47% / 22%
  ALL right side: 71% / 54% / 43% / 27%
=== END ===

=== POSE_SPIKE_REPORT ===
setup: splitSquatSide camera: back resolution: medium image: -
os: ios Version 27.0.1 (Build 24A446)
duration_s: 15.6
frames: delivered=376 dropped=1 processed=376 with_pose=315
fps: camera=24.1 processed_mean=24.1 processed_min_1s=23 processed_p10_1s=24
latency_ms: p50=16.7 p95=19.7 max=47.7
likelihood >= 0.5 / 0.7 / 0.8 / 0.9 (share of processed frames):
  leftShoulder: 80% / 80% / 79% / 79%
  rightShoulder: 80% / 80% / 80% / 79%
  leftHip: 80% / 79% / 79% / 79%
  rightHip: 80% / 79% / 79% / 79%
  leftKnee: 80% / 78% / 76% / 72%
  rightKnee: 79% / 77% / 75% / 70%
  leftAnkle: 70% / 58% / 44% / 29%
  rightAnkle: 70% / 61% / 51% / 35%
  ALL tracked: 68% / 57% / 41% / 27%
  ALL left side: 70% / 58% / 44% / 29%
  ALL right side: 70% / 61% / 51% / 35%
=== END ===

=== POSE_SPIKE_REPORT ===
setup: wallSlideFront camera: front resolution: medium image: 480x640
os: ios Version 27.0.1 (Build 24A446)
duration_s: 18.3
frames: delivered=457 dropped=0 processed=458 with_pose=458
fps: camera=25.0 processed_mean=25.0 processed_min_1s=24 processed_p10_1s=25
latency_ms: p50=17.7 p95=19.6 max=20.9
likelihood >= 0.5 / 0.7 / 0.8 / 0.9 (share of processed frames):
  leftShoulder: 100% / 100% / 100% / 100%
  rightShoulder: 100% / 100% / 100% / 100%
  leftElbow: 100% / 98% / 98% / 97%
  rightElbow: 99% / 99% / 98% / 96%
  leftWrist: 99% / 98% / 97% / 97%
  rightWrist: 98% / 97% / 95% / 94%
  leftHip: 100% / 100% / 100% / 100%
  rightHip: 100% / 100% / 100% / 100%
  ALL tracked: 97% / 95% / 94% / 93%
  ALL left side: 99% / 98% / 97% / 97%
  ALL right side: 98% / 97% / 95% / 94%
=== END ===

=== POSE_SPIKE_REPORT ===
setup: wallSlideFront camera: back resolution: medium image: 480x640
os: ios Version 27.0.1 (Build 24A446)
duration_s: 21.1
frames: delivered=508 dropped=0 processed=509 with_pose=445
fps: camera=24.0 processed_mean=24.1 processed_min_1s=23 processed_p10_1s=23
latency_ms: p50=18.2 p95=21.5 max=28.3
likelihood >= 0.5 / 0.7 / 0.8 / 0.9 (share of processed frames):
  leftShoulder: 84% / 83% / 83% / 83%
  rightShoulder: 85% / 84% / 83% / 83%
  leftElbow: 84% / 83% / 82% / 82%
  rightElbow: 84% / 83% / 83% / 83%
  leftWrist: 83% / 83% / 82% / 82%
  rightWrist: 83% / 83% / 82% / 81%
  leftHip: 83% / 83% / 83% / 82%
  rightHip: 83% / 83% / 83% / 83%
  ALL tracked: 83% / 82% / 82% / 80%
  ALL left side: 83% / 83% / 82% / 81%
  ALL right side: 83% / 83% / 82% / 81%
=== END ===

=== POSE_SPIKE_REPORT ===
setup: wallSlideSide camera: front resolution: medium image: 480x640
os: ios Version 27.0.1 (Build 24A446)
duration_s: 16.9
frames: delivered=423 dropped=0 processed=423 with_pose=423
fps: camera=25.0 processed_mean=25.0 processed_min_1s=24 processed_p10_1s=25
latency_ms: p50=21.9 p95=25.1 max=27.9
likelihood >= 0.5 / 0.7 / 0.8 / 0.9 (share of processed frames):
  leftShoulder: 100% / 100% / 100% / 100%
  rightShoulder: 100% / 100% / 100% / 100%
  leftElbow: 100% / 100% / 100% / 99%
  rightElbow: 100% / 100% / 100% / 99%
  leftWrist: 100% / 100% / 98% / 96%
  rightWrist: 100% / 99% / 98% / 97%
  leftHip: 100% / 100% / 100% / 100%
  rightHip: 100% / 100% / 100% / 100%
  ALL tracked: 100% / 99% / 97% / 96%
  ALL left side: 100% / 100% / 98% / 96%
  ALL right side: 100% / 99% / 98% / 97%
=== END ===

=== POSE_SPIKE_REPORT ===
setup: wallSlideSide camera: back resolution: medium image: -
os: ios Version 27.0.1 (Build 24A446)
duration_s: 20.9
frames: delivered=505 dropped=0 processed=504 with_pose=400
fps: camera=24.2 processed_mean=24.1 processed_min_1s=24 processed_p10_1s=24
latency_ms: p50=23.5 p95=27.5 max=36.2
likelihood >= 0.5 / 0.7 / 0.8 / 0.9 (share of processed frames):
  leftShoulder: 72% / 71% / 71% / 70%
  rightShoulder: 72% / 71% / 71% / 71%
  leftElbow: 72% / 71% / 70% / 69%
  rightElbow: 72% / 71% / 70% / 69%
  leftWrist: 72% / 72% / 71% / 70%
  rightWrist: 72% / 71% / 71% / 70%
  leftHip: 70% / 69% / 69% / 69%
  rightHip: 70% / 69% / 69% / 69%
  ALL tracked: 69% / 68% / 68% / 67%
  ALL left side: 70% / 69% / 68% / 67%
  ALL right side: 70% / 69% / 68% / 67%
=== END ===
```
