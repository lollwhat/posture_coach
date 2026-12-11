# Pre-registration: REHAB24-6 and the developer's takes for the final sprint (D50)

Written 7 Dec 2026 for sprint module R0 (`docs/sprint-spec-v0.5.md`), **before any dataset landmarks exist**. Only the Zenodo record metadata (`record.json`) has been downloaded so far (module D1). Sprint modules are written "module D1" to "module D8" here, so they are not confused with decisions D1 to D8. Nothing in this file may change after the data it governs has been looked at. A change before then is a new dated entry at the end, with the reason; the original text stays. The one planned addition is the subject table in section 2, filled in from metadata only; it is committed with its date before module D3 converts any recording.

Dataset: Černek, Sedmidubský, Budíková, *REHAB24-6: Physical Therapy Dataset for Analyzing Pose Estimation Methods*, SISAP 2024 (doi 10.1007/978-3-031-75823-2_2; data doi 10.5281/zenodo.13305826), CC BY-NC 4.0. Dataset files and every landmark file derived from them stay in `~/Desktop/fyp-external-data/rehab24-6/`, outside the repository (D50(f)).

## 1. What the data is used for

| Use | Data | Module |
| --- | --- | --- |
| Existing cues and rep levels (split squat, wall slide's elbow measure) | All 10 subjects, all held out: those cues were tuned on the developer (D50(a)) | module D7 |
| O1 angle accuracy | MediaPipe 2D angles against mocap joints (D50(c)) | module D8 |
| Domain-gap gate | Tuning subjects only (section 5) | module D6 |
| New exercises (E1–E4) | Tuning subjects and tuning takes to choose; held-out subjects and held-out takes to report (sections 2, 3) | E1–E4 |

## 2. Subject split

- **Rule.** 5 tuning subjects and 5 held-out subjects. They are chosen from `Segmentation.csv` metadata only (person id, exercise, camera orientation, leg, lighting), so that each exercise E1–E4 uses has enough reps in the camera view it needs (table in section 6) in both halves.
- **Allowed** while choosing: reading the metadata columns and counting reps per subject, exercise, view, leg and correct/incorrect label.
- **Not allowed** while choosing: reading landmarks or joints, running MediaPipe, or computing anything per rep.
- **The split itself** is filled in below once `Segmentation.csv` is downloaded (module D1), and committed before module D3 converts any recording. Every fixture's header carries `set: tuning` or `set: held-out` from this table (module D3), and `tune` and `evaluate` refuse the wrong set (module D5).

| Set | Subjects (person id) |
| --- | --- |
| Tuning | 1, 2, 3, 5, 6 |
| Held-out | 4, 7, 8, 9, 10 |

Filled in 8 Dec 2026 from `Segmentation.csv` metadata only (no landmarks, joints or videos read), developer's decision. Chosen by searching all 252 five-and-five splits for the smallest worst-case tuning/held-out imbalance of in-view reps per exercise and label, with every exercise and label present in both halves. "In view" uses the exclusions as amended on 8 Dec (section 8). In-view reps, tuning / held-out:

| Exercise | Correct | Incorrect |
| --- | --- | --- |
| Ex2 Arm VW (front, cam17) | 18 / 14 | 22 / 19 |
| Ex3 push-ups (front, cam18) | 26 / 26 | 29 / 24 |
| Ex4 leg abduction (front, cam17) | 15 / 20 | 12 / 12 |
| Ex5 lunge (side, cam18) | 17 / 22 | 27 / 22 |
| Ex6 squat (side, cam18) | 40 / 31 | 16 / 10 |

Person 10 has push-ups only; person 1 has no lunges.

## 3. The developer's takes

- For each new exercise, the recording script (`assets/recording_scripts/<id>_<view>_v1.json`) names every take as tuning or held-out **before recording**, as in the 28 Nov protocol (`docs/evaluation/iphone-session-27nov.md`): odd-numbered takes are tuning, even-numbered takes are held-out, and takes with the cue's mistake on purpose fall in both halves.
- Each fixture's notes carry the take number and its set, as on 28 Nov.

## 4. Exclusions (fixed now)

A recording is left out, and listed with the reason, if:

1. it has `mocap_erroneous` set (for module D8 only; its landmarks can still be used elsewhere);
2. a second person is visible in the camera used;
3. no camera has the view the exercise needs (front or side, from `cam17_orientation` and `Segmentation.txt`).

Nothing else is excluded. A recording whose reps cannot be matched to labels is listed and reported as a matching failure (module D5), not dropped quietly.

## 5. Module D6 domain-gap gate (developer's numbers, 7 Dec)

Measured on **tuning subjects only**.

- **Go** (E1–E4 tune on dataset tuning subjects plus the developer's tuning takes) if both hold:
  1. the median absolute difference between MediaPipe 2D angles and mocap joints projected into the same camera is **at most 10°**, for the knee on lunges (side view) and for the elbow on Arm VW (front view), each joint on its own;
  2. **at most 20%** of frames have a landmark the exercise needs below the app's likelihood threshold, pooled over all frames of the same recordings (tuning subjects' lunges, side view, and Arm VW, front view), each exercise on its own.
- **Stop** otherwise: E1–E4 tune and test on the developer's own takes only, as the wall slide and split squat were. The dataset still serves modules D7 and D8.
- The dataset-against-developer comparison (module D6 step 2) and the side-view plausibility check with MediaPipe's z (module D6 step 3) are reported but are not part of the gate.
- Either way, the developer's iPhone check in each E module is the final word.

## 6. Candidate measurements (at most two per new exercise, fixed now)

Only these are screened (`screen`, tuning data only) and tuned. A measurement not on this list is not tried.

| ID | Exercise (app id) | Data | View | Rep driver | Candidate cues |
| --- | --- | --- | --- | --- | --- |
| E1 | Squat (`squat`) | Ex6 and the developer's takes | Side | Near-side knee angle (hip–knee–ankle) | 1. Partial depth: the rep's lowest knee angle (`repMinimum`). 2. Trunk lean at the bottom: torso tilt from vertical |
| E2 | Arm raise from a W to a V (`w_to_v_raise`) | Ex2 and the developer's takes | Front | Wrists above the shoulders, in shoulder widths | 1. Uneven elbow height (the wall slide's measurement, new threshold). 2. Bent elbows at the top: the rep's largest elbow angle (`repMaximum`) |
| E3 | Push-up (`push_up`) | Ex3 if filmed from the front, and the developer's takes | Front | Shoulder drop: shoulder-midpoint height relative to the wrists, in shoulder widths | 1. Leaning to one side: left–right shoulder-height difference. 2. Partial depth: the rep's lowest shoulder drop |
| E4 | Standing hip abduction (`hip_abduction`) | Ex4 and the developer's takes | Front | Tilt of the moving leg (hip–ankle segment) from vertical | 1. Trunk leaning sideways: shoulder-midpoint to hip-midpoint tilt. 2. Bent knee on the moving leg: knee angle |

Threshold choice follows D33 (Youden's J on tuning reps; positives are the incorrect or mistake-on-purpose reps, D50(d)). The minimum duration and cool-down of a frame rule are fixed, with a reason, before tuning. Thresholds and rep levels are written into the exercise file and committed before any held-out data is run (`docs/evaluation/analysis-tool.md`).

## 7. Pass criteria (developer's numbers, 7 Dec)

Held-out data is the held-out subjects' recordings (after section 4) and the developer's held-out takes, counted together. Each source is also reported on its own.

- **The exercise ships** if its rep levels count each held-out recording within **±1 rep** of the labelled count on **at least 80%** of held-out recordings (8 of 10 when there are 10). Otherwise it does not ship, and the developer is told.
- **Its cue ships** if it fires on **at most 10%** of held-out correct reps. Otherwise the rule stays in the file with `threshold: null`, and its note says why.
- The catch rate on incorrect reps is reported as a lower bound (D50(d)), with Cohen's kappa and its CI, per subject and pooled. No minimum is set for it.
- The developer spot-checks about 10 reps the cue flagged and 10 it did not against the video (D50(e)); the agreement is recorded in the exercise's evaluation note.

## 8. Amendments

### 8 Dec 2026: exclusions applied per rep (developer's decision)

Made after reading `Segmentation.csv` metadata only, before any landmark, joint or outcome data was looked at. The original section 4 stays as written; this is a deviation to list in the report.

- **What the metadata showed.** `cam17_orientation` and `extra_person_in_cam17/18` are recorded per rep, not per recording. Most Ex2, Ex4, Ex5 and Ex6 recordings are one block of `front` reps and one block of `half-profile` reps. Ex3 (push-ups) is `profile` on camera 17 throughout, so camera 18 films it from the front. Extra persons are rated 0 (none), 1 (negligible), 2 (noticeable) or 3 (large).
- **Why.** Read per recording, exclusion 2 ("a second person is visible in the camera used") would remove every Ex2 recording (each has at least one rep rated 1–3 on camera 17) and all but one Ex4 recording. Exclusion 3 read per recording would remove nothing and keep half-profile reps, which are neither a front nor a side view.
- **Exclusion 2, amended.** A rep is excluded if the camera used rates an extra person 2 or 3. Reps rated 0 or 1 are kept.
- **Exclusion 3, amended.** A rep is excluded if neither camera gives the view the exercise needs for that rep (`half-profile`). The recording is kept whole; only its in-view, non-excluded reps are labelled. Excluded reps are listed with the reason in each fixture's header and in the run report.
- Exclusion 1 (`mocap_erroneous`, module D8 only) is unchanged; it is also applied per rep.

### 8 Dec 2026: how reps are matched and counted (proposed by module D5; confirmed by the developer on 8 Dec 2026, before any held-out run)

Written with module D5, before any held-out outcome was run. What was seen first: the split squat's rep counts (`count`) on the tuning subjects' lunges (persons 2, 3, 5, 6) with each near side, and one `tune` table of `partial_depth` per-rep values on the same recordings, as a smoke test of the tool. Under section 1 those subjects are held out for the split squat, so this is a deviation to list in module D7's report. No threshold or rep level was changed, and none may be because of it (module D7). Nothing was run on the held-out subjects 4, 7, 8, 9, 10, and nothing for any new exercise.

- **Labelled reps are matched to the app's reps by time overlap,** one to one, largest overlap first, not by position (rules in `docs/evaluation/analysis-tool.md`, code in `packages/coach_core/lib/evaluation/rep_matching.dart`).
- **Section 7's "within ±1 rep of the labelled count"** compares the labelled reps with the app's reps outside excluded reps' time: matched plus extra. An app rep that overlaps no labelled rep and lies in a gap holding an excluded rep is not counted, at most one per excluded rep in that gap.
- **A recording fails matching** when it has no labelled reps or no counted rep overlaps a labelled rep. It is listed and left out of the cue figures (section 4: "listed and reported as a matching failure"); it still counts as a recording in section 7's share, outside ±1 if its counts differ by more.
- **The catch rate** is over matched incorrect reps; missed reps are rep-counting results.


### 8 Dec 2026: how the module D6 gate is measured (developer's decisions, before any D6 measurement)

Written with module D6, before any angle, likelihood or depth was computed for D6. The run-report figures of module D3 (share of frames with a pose, mean likelihood per recording) were already known. Section 5 leaves these open; the developer chose them on 8 Dec 2026.

- **Criterion 1, frames.** Frames inside labelled, kept reps only (no half-profile rep, no rep with an extra person rated 2 or 3, no rep with `mocap_erroneous` set), where both MediaPipe and the mocap joints measure the angle (each of the three points present; MediaPipe points at or above the app's likelihood threshold, 0.5). One median of the absolute differences, pooled over all those frames of the exercise's tuning recordings.
- **Criterion 1, joints.** Lunge: the near-side knee only, as the app measures it. The near side of each recording comes from the mocap 2D joints: the facing direction is the side the toes point to (toe base ahead of the foot joint), and a person facing image right shows the camera their right side (the videos are not mirrored). Arm VW: the left and right elbows pooled into one median, each also reported.
- **Criterion 2, needed landmarks.** The gated angle's points. Lunge: near-side hip, knee and ankle. Arm VW: both shoulders, elbows and wrists. A frame counts against the 20% if any of them is missing or below 0.5. "All frames of the same recordings" is read as written: every video frame of the tuning recordings, in reps or not.
- **Module D6 step 2, the developer's takes.** Tuning takes 1, 3 and 5 of the 28 Nov split squat and wall slide only; held-out takes 2, 4 and 6 are not read.

### 8 Dec 2026: how module D7 is measured (developer's decisions, before any module D7 run)

Written with module D7, before the split squat or the wall slide's elbow measure was run on any held-out subject for D7. Already seen: D5's smoke test on the tuning subjects' lunges (amendment above), D6's figures (tuning subjects only, including the dataset's correct Arm VW reps peaking at 0.08–0.19 shoulder widths of elbow-height difference), D8's figures (all subjects, angles only) and every recording's near side (D6's accepted deviation and D8's `near` column). No threshold or rep level of the split squat or the wall slide is changed because of D7 (sprint spec, module D7).

- **Existing exercises read every subject as held-out.** For `split_squat` and `wall_slide`, `evaluate` and `count` treat a dataset fixture as held-out whatever its subject's split (section 1); the header is still checked against the split, and `tune` and `screen` still refuse them.
- **Near side.** Each lunge recording's near side is D8's `near` column (camera position from the mocap projection), not a new `near_side.py` run. All nine lunge recordings have the left side near.
- **Leading leg nearest the camera or not.** From the recording's `exercise_subtype` (front leg left or right) against its near side. With every near side left, "leading leg near" and "left leg leading" are the same five recordings, and "leading leg far" and "right leg leading" the same four; the report says so rather than giving two splits.
- **Which knee.** Every recording runs with its true near side, so the app measures the near knee as it would for a user standing that way: the front knee when the leading leg is near, the back knee when it is far. The side-view depth check (D12) stays on; the far knee is not measured, because the app cannot measure it with the check on.
- **Split squat figures.** `count` and `evaluate --rule partial_depth` with `assets/exercises/split_squat.json` as on `main`, leg-swap repair included as in the app. Incorrect reps are the positives (section 7, D50(d)).
- **Wall slide's elbow measure, tuning subjects only (deviation from section 1).** Section 1 holds all 10 subjects out for the wall slide, but the same measurement is E2's first candidate cue (section 6), and persons 4, 7, 8, 9 and 10 are E2's held-out subjects. Running it on them now would show E2 held-out results before E2 chooses its threshold, so module D7 runs it on the Arm VW correct reps of persons 1, 2, 3, 5 and 6 only. The held-out subjects are not read for it.
- **Wall slide's elbow measure, method.** `uneven_elbow_height` as written in `assets/exercises/wall_slide.json` (0.19 shoulder widths, 200 ms) on app-smoothed frames, inside each labelled correct rep's time window from `Segmentation.csv` (no wall slide rep counting and no rep phases, because the wall slide's rep levels were not made for Arm VW). A rep "fires" if the measurement stays above 0.19 on consecutive measurable frames for at least 200 ms within the window. The highest value held for 200 ms is also reported per rep. Arm VW is a similar movement, not the wall slide, and the report says so.

### 8 Dec 2026: near sides of the held-out squats (proposed by module E1; confirmed by the developer on 9 Dec 2026, before any held-out run)

Written with module E1, before any E1 measurement and before the developer's squat takes were recorded. What was seen first: module D6's accepted deviation (`rehab24-6-domain-gap.md`), whose first run of `near_side.py` read the held-out squats PM_038, PM_113, PM_118 and PM_126 and found the left side near in every frame. Nothing else has been computed on them.

- **Why.** The app measures the near-side knee in a side view, and `evaluate` takes one near side per run (`--near-side`). The tuning squats' near sides are in `near_side.csv` from module D6; the held-out squats' are not, because that file holds tuning subjects only.
- **Method.** The same as module D6's (section 8, D6 gate amendment, criterion 1): the facing direction from the mocap toes, majority over the frames of the labelled, kept reps, share of agreeing frames reported. `near_side.py --held-out squat` reads only held-out Ex6 side-view fixtures and writes `near_side_held_out_squat.csv`; `near_side.csv` is unchanged.
- **When.** Once, after E1's rep levels and cue thresholds are committed (section 6, `analysis-tool.md`) and before the held-out `evaluate` run.
- **Why this method, not module D8's.** Module D6's notes give this method to E1 (one option per module). D8's camera-position near sides (`o1_angles_all.csv`, all subjects) agreed with it on every recording both cover; the E1 evaluation note will list D8's side next to each held-out squat as a check, without using it.
- **Use.** Each held-out squat recording is evaluated with its own near side. A recording with no near side (a tie, or no frame with a facing) is evaluated with the exercise's setup side (left), and listed with the reason in the E1 evaluation note.

### 8 Dec 2026: how E1's trunk-lean candidate is read per rep (developer's decision, before any E1 data)

Made before any squat landmark, joint or outcome was measured, and before the developer's squat takes were recorded. Section 6 names E1's candidate 2 as "trunk lean at the bottom: torso tilt from vertical". It does not say how a rep's value is taken.

- **Decision.** The rep's value is its largest near-side hip-to-shoulder tilt from vertical (`segmentTilt`, rule evaluation `repMaximum`) over the descending, bottom and ascending phases, the same phases as partial depth. A rep is cued once, at its end (D34).
- **Why.** The screening tool (`screen_candidates.dart`) reads a rep over those phases, so no tool change is needed; in a squat the largest forward tilt is expected near the bottom. The bottom phase alone would need a tool change, and a frame rule would need a minimum duration fixed without data.
- **Difference from the wording.** Lean that peaks as the user starts to rise counts, which "at the bottom" taken literally would not. The E1 note reports this as a deviation from section 6's wording.

### 9 Dec 2026: E1 takes, and how its two cues are tuned (developer's decisions, after the tuning screen, before any held-out run)

Made after module E1 screened its two candidates on tuning data only (the developer's tuning takes and subjects 1, 2, 3, 5 and 6), and before any held-out squat (takes 2, 4, 6; subjects 4, 7, 8, 9, 10) was measured. Of the held-out takes, only their headers were read.

- **Takes (section 3).** The first six takes (9 Dec, 07:13–07:19Z) were set aside before tuning: in tuning takes 3 and 5, ML Kit misplaced the near ankle at knee height at the bottom of almost every rep (95 of 95 and 137 of 140 deep frames), after the developer moved the phone to make room for the trunk lean. All six were recorded again in a second setup (07:29–07:35Z). Its tuning take 3 had 12 reps and full-depth "half-depth" reps, so its script labels did not fit; the developer re-recorded it after take 6 (07:39:44Z) rather than drop a rep by hand. The held-out takes were not reread or replaced for this. Takes and reasons: `fyp-external-data/developer-takes/squat_side_v1/README.txt`. The notes fields were empty on the phone; the take number, set and fault size were written into the tuning takes' notes from the developer's take log, frames unchanged, and are written into the held-out takes' notes the same way when they are committed.
- **Partial depth: tuned on the developer's tuning takes only (deviation from D50(d) for this cue).** On the tuning subjects no incorrect squat is shallow: none was shallower than that subject's shallowest correct rep (lowest knee angle 46.8–69.7° against correct reps up to 106.3°), so they do not show this mistake (module D7, note 1). On the subjects alone Youden's J finds no usable threshold (J −0.03); pooled with the developer's takes it chooses the same 89.23° as the developer's takes alone, but with J 0.20 (9/25 caught) instead of 1.00. So leaving the subjects out changes the reported tuning figures, not the threshold. The subjects' correct reps are not used to choose the threshold either; the E1 note reports what the chosen threshold does on them (it fires on 10 of their 40 correct reps). On held-out data the cue is still judged by section 7 on every held-out correct rep, dataset and developer, and the catch rate on dataset incorrect reps is still reported.
- **Trunk lean: tuned as section 6 says.** Pooled tuning reps, the developer's trunk-lean reps and every dataset incorrect rep as positives (D50(d)). Subject 5's incorrect reps lean less than their correct reps, so their mistake is another one; they stay positives as planned, and the note says so.
- **Rep levels** (top 140°, bottom 125°, minimum excursion 30°) were set from the same tuning data before either threshold; their margins are in `assets/exercises/squat.json` (11 Dec 2026: at tag `e1-squat-final` only; E1 was cut, D60).
