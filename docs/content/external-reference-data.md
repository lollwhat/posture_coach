# External reference data for rep levels and form thresholds

28 Nov 2026 · research for D21, D26, O1, O3 · supports, does not replace, the wall slide rep-level and uneven-elbow work

The app's rep levels and its two target cues are set from the developer's own recordings. These are wall slide uneven elbow height (`uneven_elbow_height`) and split squat partial depth (`partial_depth`) (D26). This note looks for outside data so those numbers do not rest on one body. It covers public motion datasets, published angle values, the ethics fit and a recommendation. It changes no asset or code. **No dataset file was downloaded.** Only dataset pages, papers and licences were read. Section 6 lists what each download would involve so the developer can approve it.

> **Update, 28 Nov 2026:** the split squat values below are those at the time of writing. The shipped levels are now top 129 / bottom 125, and `partial_depth` has a threshold of 110° (developer baseline, 28 Nov tuning takes), checked against [L1]. See `docs/evaluation/o3-split-squat.md`.

## Summary

- **Best dataset: REHAB24-6** (Černek et al., 2024) [D1]. It has 10 adults and a **lunge with the front knee at a right angle** plus an **"Arm VW" move** (arms straight up to elbows down, hands up). That move is close to the wall slide arc without the wall. Every rep is labelled correct or incorrect, with mistakes scripted on a physiotherapist's suggestion. It has RGB video from front, profile and half-profile, plus mocap 3D joints and their 2D projection into each camera. Licence CC BY-NC 4.0, direct download of 5.7 GB, no request form. **Catch:** the page does not list which mistakes were made, so shallow-depth and uneven-elbow reps would have to be found and relabelled by the developer.
- **Second choice for the elbow cue: ExeCheck** (Gu et al., 2024) [D2]. 7 subjects did bilateral shoulder abduction and shoulder flexion, with "arms lifted unequally" as a named mistake, and a forward lunge. Sensor is Azure Kinect RGB-D. It is posted on an open Dropbox link, but **no licence is stated**, so the authors would need to be asked first.
- **Key literature value (split squat depth):** with the front thigh parallel to the floor, peak front-knee flexion was **95 to 104°** in 20 men (3D mocap) [L1]. That is roughly an **interior hip–knee–ankle angle of 76 to 85°**, against the app's rep `bottomLevel` of 115°. The literature reviewed gives no numeric definition of "partial depth". Studies define full depth by instruction ("thigh parallel", "front knee at a right angle") [L1, D1].
- **Wall slide:** healthy subjects in a wall slide study were analysed at 90°, 120° and 140° of humeral elevation (abstract only) [L3]. In healthy adults, both arms reached the same mean maximum elevation (143.1° vs 143.0°) [L4]. Scapular upward rotation differed by about 4° between dominant and non-dominant sides in one fluoroscopy study [L5]. **No source was found** that gives a normal left-right difference in elbow height, in pixels or body widths, during a bilateral arm raise. The uneven-elbow threshold cannot be cross-checked against a published number. The dataset route is the only external check.
- **Ethics:** using a public dataset whose subjects consented to its release, under its licence, is likely acceptable, but it is not covered by an ethics approval for surveys alone. **Confirm with the supervisor before downloading.** Do not scrape YouTube or similar sites.
- **Fit before 18 Dec:** the literature cross-check fits now (about 1 hour). The REHAB24-6 check is about 12 to 16 hours and fits only after UAT (week of 7 Dec), and only if the developer's own O3 takes are done first. Otherwise, report it as future work.

## 1. What the app measures (what any external data must match)

From `assets/exercises/wall_slide.json` and `assets/exercises/split_squat.json`:

| Exercise | View | Driver (rep levels) | Target cue measurement |
| --- | --- | --- | --- |
| Wall slide | Front camera, user facing it | Mean height of the wrists above the shoulders, in shoulder widths. `topLevel` 0.2, `bottomLevel` 0.3 (developer baseline, 26 Oct) | `uneven_elbow_height`: absolute left-right difference in elbow-above-shoulder offset. Threshold `null` |
| Split squat | Front camera, user side-on, near (left) leg in front | Near-side hip–knee–ankle interior angle. `topLevel` 122°, `bottomLevel` 115° | `partial_depth`: the rep's minimum near-side knee angle is greater than a threshold. Threshold `null` |

All values are 2D, in image pixels, from ML Kit's 33 landmarks (CLAUDE.md). So any external comparison must produce:

- the same joints (shoulder, elbow, wrist, hip, knee, ankle on both sides);
- in the **same camera view**: a frontal view for the wall slide, a sagittal (side) view for the split squat;
- as 2D image coordinates, so the existing `PoseFrame` fixtures and the offline `tool/evaluate.dart` (#26) can read them.

Two routes get there from a dataset:

- **Route A, project the 3D joints.** If a dataset gives 3D joints and camera parameters (or already gives the 2D projection), project them into the matching view. No ML is involved. But mocap joint centres sit inside the body, while ML Kit estimates landmarks from the visible surface. That gives a systematic offset, which matters most for elbow height and knee angle at the extremes.
- **Route B, run MediaPipe Pose on the videos.** MediaPipe Pose is the BlazePose model family with the same 33-landmark topology as ML Kit's pose detector. Running it offline on a laptop over the dataset's RGB videos gives data closest to what the app sees. It is not identical, because model versions and input sizes differ. It runs only in an offline evaluation script and never in the app, so the "pose estimation is the only ML" rule and NF-4 are unaffected. UCO [D6] found the frontal view the most convenient, and found that 2D pose estimators, MediaPipe included, were adequate for joint angles from their viewpoints. That supports using 2D estimates for this purpose.

Route B is preferred where videos exist. Route A is a useful cross-check of Route B on the same reps: it shows how far the estimated landmarks drift from the mocap joints, which is a small extra O1-style result.

## 2. Public motion datasets

Reading level: **F** = full text or full dataset page read; **P** = partly read; **S** = only described in another paper (secondary); **X** = could not be read.

### 2.1 Summary table

| Dataset | Close movements | Subjects / reps | Correct vs incorrect labels | Sensor and 2D data | Licence and access | Fit to this app |
| --- | --- | --- | --- | --- | --- | --- |
| **REHAB24-6** [D1] (F, Zenodo page) | Ex5 **leg lunge** ("back knee pushed down, right angle kept at the front knee"); Ex2 **Arm VW** (V arms straight up ↔ W elbows down, hands up); Ex1 one-arm abduction; Ex6 squat | 10 (6 M, 4 F, aged 25–50); 65 recordings; 1,072 annotated reps; at least 5 correct and 5 incorrect reps per exercise per subject (about 90 per class per exercise) | Yes, per rep, binary. A physiotherapist instructed subjects and "suggested different exercise mistakes for each subject" (scripted). **The error types are not listed on the page** | 2 RGB cameras (30 fps) plus 16-camera OptiTrack mocap; 26 3D joints; **2D joints projected into each camera** are provided; views front, profile and half-profile depending on facing direction | **CC BY-NC 4.0**, "academic or non-profit organization noncomercial research use only"; cite the SISAP 2024 paper; direct download, no form | **High.** Both target movements, both views, video for Route B, 2D projections for Route A |
| **ExeCheck** [D2] (F, arXiv HTML; release page read) | 1-FL **forward lunge**; 5-SA **shoulder abduction, both arms**; 7-SF **shoulder flexion, both arms**; squat, side-step squat | 7 healthy; each exercise 5 correct then 5 incorrect reps, paired by subject | Yes. Scripted by subjects; exercises and mistakes chosen and demonstrated by a physical therapist. Mistakes include "knee past toe" and leaning forward (lunge), "arms lifted unequally" (SA), and not lifting arms equally high (SF) | Azure Kinect RGB-D (.mkv) plus Azure Body Tracking 3D joints (.json); camera view not stated | Open Dropbox link; **no licence stated** on the release page or paper; IRB consent noted. Ask the authors before use | **Medium-high** for the elbow cue (a labelled asymmetry fault), but straight arms, not a wall slide. Licence unclear |
| **UI-PRMD** [D3] (F, PMC author manuscript) | m03 **inline lunge**; m07 standing shoulder abduction; m10 standing shoulder scaption (both **one arm**); m01 deep squat | 10 healthy (mean age 29.3); 10 reps correct plus 10 incorrect per movement | Incorrect reps were done "arbitrarily in a suboptimal manner" by the subjects. The inline lunge's non-optimal definition is trunk not upright, rear knee touching the floor, or lateral deviation, **not depth**. Not labelled per fault | Vicon (100 Hz, 39 markers) and Kinect v1 skeleton (30 Hz, 22 joints); positions and Euler angles; **no RGB video** | Paper CC BY. Site moved: the old URL redirects to a 404, so the current host is unknown. IRB-approved consent | **Low.** No video; one-arm raises cannot show left-right asymmetry; the lunge fault is not depth |
| **EC3D** [D4] (F, GitHub, arXiv) | **Lunges** (labels Correct, "Not low enough", "Knee passes toe"); squats ("Not low enough" among others); planks | 4 subjects; 127 lunge sequences, 132 squat, 103 plank | Yes, per sequence, annotated manually (annotator not named) | 4 GoPro views around the subject; 3D from triangulated OpenPose 2D; `data.pickle` holds 2D and 3D per frame plus camera parameters; 25 joints | Google Drive; **no licence stated**; cite ACCV 2022 | **Medium** for depth: the only dataset with a named "not low enough" lunge label. But only 4 subjects, OpenPose 2D (not BlazePose), and no licence |
| **UL-RED** [D5] (F, Sci Data, PMC) | **ArmRaise** (both arms sideways, straight, to overhead); ForwardArmRaise (both arms to shoulder height); MiniSquat. **No lunge** | 10 healthy; 22 exercises; 1,320 recordings; normal, fast and slow pace | **No** correct/incorrect labels; "labelled repetitions" means segmented | OptiTrack (29 markers) plus Orbbec/Nuitrack marker-less 3D; depth 160 × 120; AVI renders of the data, **not camera RGB** | Paper CC BY; data on the University of Liverpool data catalogue (doi 10.17638/datacat.liverpool.ac.uk/2729); dataset terms not read; subjects consented to sharing | **Low-medium.** A healthy-adult reference for natural left-right symmetry in bilateral arm raises (Route A only). No fault labels |
| **UCO Physical Rehabilitation** [D6] (F, PMC) | Ex09/13 seated, both arms straight up; Ex10/14 standing, both arms open and close straight; leg exercises seated or lying | 27 subjects; 2,160 videos | **No** correctness labels found in the text | 5 RGB cameras (1280 × 720) at three angles and heights; OptiTrack ground truth | "available … under request" (GitHub AVAuco/ucophyrehab); paper CC BY | **Low** for thresholds (no fault labels). Useful only as evidence that 2D estimates from a frontal view are adequate |
| **Fitness-AQA** [D7] (P) | Back squat ("shallow squat" error, "knees inward", "knees forward"); overhead press ("elbow" and "knees" errors); barbell row | Not found in the part read | Yes, by "two professional gym trainers", per error | RGB video taken from Instagram and YouTube, many viewpoints; **no pose data** | Request via Google form; "only be used for non-commercial purposes"; licence PDF not read | **Low.** No lunge, no bent-arm raise; videos come from social media (see section 4) |
| **MM-Fit** [D8] (P) | **Lunges**, dumbbell shoulder press, seated lateral raises, squats | Not on the page ("over 800 minutes") | **No** form labels; rep counts only | Multi-view RGB-D (Orbbec) with 2D and 3D pose estimates, plus phones, watches and earbud IMUs | No licence on the page; direct S3 zip plus Zenodo RGB-D | **Low** for form cues. Possible later check of lunge rep counting only |
| **Fit3D / AIFit** [D9] (P) | 37 or 47 gym exercises (the pages disagree); names are in an image that was not read | 11 subjects; 611 sequences, at least 5 reps each | None stated | Vicon plus 4 RGB views (900 × 900, 50 fps), 25 joints, SMPL-X | Non-commercial research licence; no redistribution; account login; 18 GB train set | **Low.** No fault labels; large download |
| **Penn Action** [D10] (F) | 15 classes; squats closest; no lunge or arm raise | 2,326 clips | None | RGB frames, 13 2D joints | No licence stated; cite ICCV 2013 | **None** |
| **KIMORE** [D11] (S, site refused connection, IEEE page empty) | 5 exercises for low back pain | 44 healthy, 34 with motor dysfunction | Clinical scores from an expert, not per-rep fault labels | Kinect v2 RGB-D | Not read | **Low**, and only from secondary descriptions |
| **IntelliRehabDS** [D12] (S, MDPI 403) | 9 exercises (7 arm, 2 leg) | 29 (15 patients, 14 controls) | Correct (1) / incorrect (0) per movement, heavily imbalanced | Kinect | Not read | **Low.** Patients with neurological conditions; secondary description only |
| **MobiPhysio** [D13] (P, abstract and table) | Shoulder abduction among 9 range-of-motion exercises (front and side angles) | 58; 3,686 videos | Scores on a questionnaire built with physiotherapists, not per-fault labels | Smartphone 2D video | Article CC BY; dataset terms not read; faces fully visible in the released videos | **Low.** No lunge, no bilateral bent-arm move |

Also checked, with nothing usable found:

- **M3GYM** (CVPR 2025): the PDF returned 403, so it was not read.
- **ALEX-GYM-1**: named in a search summary, but the arXiv id given (2506.06480) belongs to a different paper (LiFT, Postlmayr et al., 2025), so it was not located.
- **Keraal**: known only from the UL-RED paper's related-work section, which says 3 upper-body low-back-pain exercises, Kinect plus OpenPose 2D, and faults time-labelled by two physiotherapists. Not read directly.

### 2.2 REHAB24-6 in detail

- **Lunge vs this app's split squat.** The instruction is "back knee pushed down, right angle kept at the front knee". That is a static split stance, so it matches the app's split squat (D15, D29) better than a stepping lunge does. A profile view exists for recordings where the subject faces sideways. Which camera has the profile for each lunge recording is in the direction labels, which are visible only after download.
- **Arm VW vs the wall slide.** Going from W (elbows down, hands up) to V (arms straight overhead) is the wall slide's arc. Two differences: there is no wall, and the top is straight arms rather than a sliding forearm. The app's driver (wrists above shoulders, in shoulder widths) and its elbow-offset measurement can both be computed on it from a frontal view.
- **Labels.** Labels are binary and per rep. The mistakes were suggested per subject by a physiotherapist and acted out by the subject. The page does not say which mistakes were made. So "incorrect" lunges may be trunk lean or knee position rather than shallow depth. The developer would have to watch each incorrect lunge and VW rep and label the specific fault (shallow, uneven elbows, other), using the same rules as the developer's own O3 labels. Correct reps can be used as they are: they are the ordinary reps for a false-cue rate.
- **What it would let the report say,** with thresholds tuned on the developer's own tuning takes only (D26) and REHAB24-6 used purely as extra held-out data:
  - "On 10 other adults (REHAB24-6), the partial-depth cue flagged *x* of *y* lunges that the developer labelled shallow, and fired on *z* of *w* reps labelled correct by the dataset."
  - "On REHAB24-6 Arm VW reps labelled correct, the left-right elbow-offset difference exceeded the app's threshold on *p*% of frames." This is an external false-cue rate for the elbow cue.
  - "The rep levels counted *n* of *m* REHAB24-6 lunge reps." This is external rep-counting evidence for O3.
  - From Route A vs Route B: "MediaPipe landmarks differed from mocap-projected joints by a mean of *e* degrees in knee angle at the bottom of the lunge." This is an O1-style figure from someone other than the developer.

## 3. Published angle and range values

### 3.1 Split squat and lunge depth

| Source | Method | Value | Use |
| --- | --- | --- | --- |
| Song et al., 2023 [L1] (F) | 20 male students (23.9 ± 3.7 y), 3D mocap (8 cameras, 200 Hz), barbell at 10RM. Instructed to keep the torso upright and lower until the **front thigh was parallel to the floor**; a side video checked it | Peak front-knee flexion by step length (% leg length): 50% **104.0 ± 9.3°**, 70% **102.1 ± 7.9°**, 100% **96.3 ± 7.2°**, 120% **95.4 ± 8.7°** | The best numeric "full depth" reference found. Interior angle ≈ 180° − flexion ≈ **76 to 85°** |
| REHAB24-6 [D1] | Dataset instruction | "right angle kept at the front knee" | Interior angle ≈ 90° as the instructed bottom |
| Escamilla et al., 2008, 2010 [L2] (abstracts only) | 18 subjects, forward lunge at 12RM, mocap; loads analysed as a function of knee angle **0 to 90°** (2010) and up to **100°** (2022, 16 subjects) | Range analysed, not the subjects' depth | Shows a loaded lunge in healthy adults commonly reaches about 90 to 100° of flexion |

**Comparing these with the app.** Flexion in mocap is the angle between the thigh and shank segments (0° = straight). The app's driver is the 2D interior angle at the knee (180° = straight). For a split squat filmed exactly side-on, interior ≈ 180° − flexion. That holds only if the knee moves mainly in the camera plane; a camera turned away from side-on or knee valgus shrinks the projected flexion. So the literature numbers are a **range check, not a threshold**.

- The app's rep `bottomLevel` (115°, about 65° of flexion) is well above parallel. That is correct for a counting level, which must catch shallow reps too.
- The developer's shallowest scripted reps (101.7° and 111.7° interior, about 68 to 78° of flexion) are shallower than the parallel-thigh range (76 to 85° interior).
- A `partial_depth` threshold set from the developer's data near or above 100° interior would be consistent with the literature's idea that full depth is "thigh parallel / knee at about 90°". A threshold below about 85° would flag reps that the literature counts as full depth.

**"Partial depth"** has no numeric definition in the sources read. EC3D labels "not low enough" without a number [D4]. UI-PRMD's inline-lunge faults do not include depth [D3]. Partial depth is best defined in the report as "did not reach the instructed thigh-parallel or right-angle position", with the literature range above as context.

Not used: a "60° of knee flexion" criterion for single-leg squats appeared only in a search-engine summary and was not read. The single-leg squat is a different exercise in any case.

### 3.2 Wall slide range and left-right symmetry

| Source | Method | Value | Use |
| --- | --- | --- | --- |
| Hardwick et al., 2006 [L3] (abstract only) | 20 healthy subjects, wall slide vs other serratus exercises; 3D thorax, scapula and humerus tracking plus EMG | EMG quantified at **90°, 120° and 140° of humeral elevation** in the wall slide | Implies healthy subjects reached at least about 140° of humeral elevation in a wall slide. Context for the `partial_range` cue (not a D26 target) |
| Lee et al., 2013 [L4] (F, main text) | 20 healthy subjects, **both arms raised together**, seated; optical tracking; 5 reps each of sagittal flexion, scapular-plane and coronal abduction | Mean maximum arm–trunk angle: dominant **143.1°** (range 132–157), non-dominant **143.0°** (136–160). No dominant vs non-dominant difference in scapular upward or internal rotation; posterior tilt differed in coronal abduction (p = 0.018) | At group level, healthy adults raise both arms to the same height. Individual differences were not reported |
| Matsuki et al., 2011 [L5] (abstract only) | 12 healthy men, bilateral fluoroscopy with CT bone models, scapular-plane elevation | Dominant scapula **10° more downwardly rotated at rest** and **4° more upwardly rotated during elevation**; no other differences | Small, normal side-to-side scapular differences exist. They cannot be converted into elbow-height pixels |

**Gap:** no source was found for a normal left-right difference in **elbow or wrist height** during a bilateral arm raise or wall slide, in any unit. A search for this turned up only a conference abstract on scapular asymmetry with no degree values, which was not used. The scapular-angle differences above are 3D bone rotations, and they cannot be mapped to a 2D elbow offset in shoulder widths without a body model. So the report should say the uneven-elbow threshold rests on the developer's data. The literature only supports the idea that healthy adults raise both arms to about the same height on average [L4]. The REHAB24-6 correct VW reps (or UL-RED ArmRaise, Route A) are the only way to measure a normal spread in the app's own units.

## 4. Ethics and fit

- **What approval covers.** Per D21 and D23, the approval covers surveys only, and participants are never recorded. Analysing a public dataset records nobody, so D23 is not broken. It is still research use of other people's motion data, which the survey approval does not mention.
- **Why a public dataset is likely acceptable.** The leading candidates were collected under their own approvals, with consent to share:
  - REHAB24-6: subjects "consented to public release" [D1].
  - UL-RED: ethics reference #10259, signed consent to sharing through the data catalogue [D5].
  - UI-PRMD: IRB 16–124 with written consent [D3].
  - ExeCheck: IRB-approved consent [D2].

  Non-commercial academic use fits CC BY-NC 4.0 [D1]. Many universities treat secondary analysis of public, de-identified data as low risk or exempt. **APU's rule was not checked**, which is why the supervisor must confirm it.
- **Ask the supervisor:**
  1. Does using a public, consented dataset (name it: REHAB24-6, CC BY-NC 4.0) need an ethics amendment or a note, or is it outside the approval's scope?
  2. Is a non-commercial licence acceptable for an FYP submission? (It should be: the FYP is academic and non-commercial.)
  3. Can stills from the dataset videos appear in the report? Safer not: use plotted landmarks or the app's skeleton overlay instead of faces.
  4. For ExeCheck, which states no licence: is a written reply from the authors enough?
- **Handling rules if approved:**
  - Keep dataset files outside the repository (add the folder to `.gitignore`). Never commit or redistribute them; Fit3D and the CC BY-NC terms both restrict redistribution [D9, D1].
  - Cite the dataset paper.
  - Commit only derived summary numbers and the conversion script.
  - None of this touches the app: no dataset file or model ships, so NF-4 is unaffected.
- **Why not scrape YouTube or similar sites:**
  - **Terms of service.** Video platforms' terms generally restrict downloading except through the means they provide. The current YouTube terms were not re-read for this note; check the exact text before quoting it in the report.
  - **No consent.** The people filmed did not agree to research use. This is the same reason D23 forbids recording participants.
  - **Unknown labels.** Nobody has said whether a clip shows a correct or a faulty rep. The developer would be labelling strangers' videos with no ground truth, which adds nothing over the developer's own labels.
  - **Uncontrolled views.** Camera angle and distance vary, while the app's cues assume a front or exact side view.
  - **Fitness-AQA has the same problem.** It is itself built from Instagram and YouTube videos [D7]; its request-form licence does not remove the consent question for the people in the clips. That is a further reason to rank it low.

## 5. Recommendation

1. **Now (about 1 hour, fits before UAT):**
   - Add the literature range to the split squat notes and the report: thigh-parallel depth is about 95 to 104° of flexion, about 76 to 85° interior, 3D mocap [L1].
   - When the developer's `partial_depth` threshold is set, state where it falls against that range.
   - For the elbow cue, state plainly that no published normal range exists in the app's units, and cite [L4] for equal mean arm elevation.
   - This needs no download and no ethics question.
2. **After UAT, if the supervisor agrees (about 12 to 16 hours, fits in the week of 7 Dec only if O3 on the developer's own takes is finished):** use **REHAB24-6** as extra held-out data for both cues and for rep counting. Thresholds stay tuned on the developer's tuning takes only (D26); REHAB24-6 is never used for tuning.
3. **Only if REHAB24-6 has too few uneven-elbow reps:** ask the ExeCheck authors about a licence and use its "arms lifted unequally" shoulder flexion and abduction reps (about 4 to 6 extra hours, after the reply).
4. **Do not use** UI-PRMD (no video, one-arm raises, no depth fault), Fit3D or Penn Action (no fault labels), or Fitness-AQA (social-media clips, no lunge). EC3D's "not low enough" lunge label is tempting, but 4 subjects and no licence make it a weak, unclear-terms source. Mention it in the report as related work only.

**Effort for item 2:**

| Step | Hours |
| --- | --- |
| Supervisor confirmation; read the Zenodo file list and `Segmentation.csv` format | 0.5 |
| Download (videos 2.7 GB, 2D joints 0.7 GB, segmentation) and pick the lunge (profile camera) and VW (front camera) recordings | 1 |
| Python script: MediaPipe Pose on those videos → `PoseFrame` JSON fixtures in image pixels, with front-camera mirroring and anatomical left handled as in the adapter. Route A: map the 26 projected joints to `Joint` | 4–6 |
| Developer labels the specific fault on each incorrect lunge and VW rep (about 180 reps) | 3–4 |
| Run `tool/evaluate.dart` (`evaluate`, plus rep counts) on the fixtures; Route A vs B comparison | 1–2 |
| Write-up for the report | 2 |
| **Total** | **about 12–16** |

**Risks:**

- The scripted mistakes may include few shallow lunges or uneven-elbow VW reps. Check after download, before labelling.
- REHAB24-6 subjects wear mocap suits with markers, which may affect MediaPipe slightly.
- The lunge's profile camera may not be exactly side-on.
- If any step slips into the week of 14 Dec, drop it and report the dataset as future work. The literature cross-check alone already answers "not only the developer's body" for depth, though not for the elbow cue.

**Honest bottom line:** no external source gives a ready-made threshold for either cue in the app's 2D units.
- **Depth:** the literature gives a defensible range check.
- **Elbow asymmetry:** only a dataset check can add outside evidence, and REHAB24-6 is the one dataset that fits the views, the licence and the time. It is optional, and its value depends on what mistakes its subjects happened to perform.

## 6. What downloading would involve (for approval)

Nothing below has been downloaded.

| Dataset | Where | Files and size | Terms to accept |
| --- | --- | --- | --- |
| REHAB24-6 | Zenodo record 13305826 (doi 10.5281/zenodo.13305826), direct links | Needed: `videos.zip` 2.7 GB, `2d_joints.zip` 693.4 MB, `Segmentation.csv` 53.3 kB, `joint_names.txt`. Optional: `3d_joints.zip` 551.3 MB. Not needed: `2d_markers.zip` 1.1 GB, `3d_markers.zip` 668 MB. All files: 5.7 GB | CC BY-NC 4.0, non-commercial research only, cite Černek et al. (SISAP 2024, doi 10.1007/978-3-031-75823-2_2). No form or account |
| ExeCheck (fallback) | Dropbox folder linked from cs.bu.edu/faculty/betke/ExeChecker | `raw_data` (RGB-D .mkv plus joint .json), `processing_scripts` (`RepSeg.csv`), `processed_dataset`. Sizes not stated | No licence stated: email the authors first; cite Gu et al., arXiv 2412.10573 |

## 7. Sources

Reading level: F = full text, P = part, A = abstract only, S = secondary description only.

**Datasets**

- [D1] Černek A., Sedmidubský J., Budíková P. REHAB24-6: Physical Therapy Dataset for Analyzing Pose Estimation Methods. SISAP 2024, doi 10.1007/978-3-031-75823-2_2. Dataset: Zenodo, doi 10.5281/zenodo.13305826, https://zenodo.org/records/13305826. *Zenodo page read (F); paper not read.*
- [D2] Gu Y., Patel M., Betke M. ExeChecker: Where Did I Go Wrong? arXiv:2412.10573 (v2 Jun 2025), https://arxiv.org/html/2412.10573. Release page http://www.cs.bu.edu/faculty/betke/ExeChecker. *F (arXiv HTML), release page read.*
- [D3] Vakanski A., Jun H., Paul D., Baker R. A Data Set of Human Body Movements for Physical Rehabilitation Exercises. Data 2018; 3(1):2, doi 10.3390/data3010002 (PMC5773117). *F (PMC author manuscript). The site https://webpages.uidaho.edu/ui-prmd/ now redirects to a 404.*
- [D4] Zhao Z. et al. 3D Pose Based Feedback for Physical Exercises. ACCV 2022, arXiv:2208.03257; https://github.com/Jacoo-Zhao/3D-Pose-Based-Feedback-For-Physical-Exercises. *F (README, arXiv HTML Table 1).*
- [D5] Reji N., Paoletti P., D'Août K., Fichera S. A Human Motion Data Capture Study: The University of Liverpool Rehabilitation Exercise Dataset. Scientific Data 2025, doi 10.1038/s41597-025-05099-1 (PMC12062305). Data doi 10.17638/datacat.liverpool.ac.uk/2729. *F.*
- [D6] Aguilar-Ortega R. et al. UCO Physical Rehabilitation: New Dataset and Study of Human Pose Estimation Methods on Physical Rehabilitation Exercises. Sensors 2023; 23(21):8862, doi 10.3390/s23218862 (PMC10648737). *F (PMC).*
- [D7] Parmar P., Gharat A., Rhodin H. Domain Knowledge-Informed Self-Supervised Representations for Workout Form Assessment. ECCV 2022, arXiv:2202.14019; https://github.com/ParitoshParmar/Fitness-AQA. *P (README, about two-thirds of the paper; licence PDF not read).*
- [D8] Strömbäck D., Huang S., Radu V. MM-Fit: Multimodal Deep Learning for Automatic Exercise Logging across Sensing Devices. IMWUT 2020; https://mmfit.github.io/. *P (project page; the PDF could not be read).*
- [D9] Fieraru M. et al. AIFit: Automatic 3D Human-Interpretable Feedback Models for Fitness Training. CVPR 2021; https://fit3d.imar.ro/ (plus /legal and /download). *P (pages and licence; paper not read).*
- [D10] Zhang W., Zhu M., Derpanis K. From Actemes to Action. ICCV 2013; https://dreamdragon.github.io/PennAction/. *F (project page).*
- [D11] Capecci M. et al. The KIMORE Dataset. IEEE TNSRE 2019, doi 10.1109/TNSRE.2019.2923060. *S (via [D5], [D2]); site and IEEE page could not be read.*
- [D12] Miron A. et al. IntelliRehabDS. Data 2021; 6(5):46, doi 10.3390/data6050046. *S (via [D5]); MDPI page returned 403.*
- [D13] Iqbal M.T.B. et al. MobiPhysio: A 2D video dataset of physiotherapy exercises for AI-driven assessment and monitoring. Data in Brief 2026, doi 10.1016/j.dib.2026.112635 (PMC12992533). *P (abstract, Table 1, file naming).*

**Literature**

- [L1] Song Q., Ma M., Liu H., Wei X., Chen X. Effects of step lengths on biomechanical characteristics of lower extremity during split squat movement. Front Bioeng Biotechnol 2023; 11:1277493, doi 10.3389/fbioe.2023.1277493 (PMC10667687). *F, including Table 1.*
- [L2] Escamilla R.F. et al. Patellofemoral joint force and stress between a short- and long-step forward lunge. JOSPT 2008, doi 10.2519/jospt.2008.2694. Escamilla R.F. et al. Cruciate ligament tensile forces during the forward and side lunge. Clin Biomech 2010, doi 10.1016/j.clinbiomech.2009.11.003. Escamilla R.F. et al. Patellofemoral joint loading in forward lunge with step length and height variations. J Appl Biomech 2022, doi 10.1123/jab.2021-0313. *A (all three).*
- [L3] Hardwick D.H., Beebe J.A., McDonnell M.K., Lang C.E. A comparison of serratus anterior muscle activation during a wall slide exercise and other traditional exercises. JOSPT 2006, doi 10.2519/jospt.2006.2306. *A.*
- [L4] Lee S.K., Yang D.S., Kim H.Y., Choy W.S. A comparison of 3D scapular kinematics between dominant and nondominant shoulders during multiplanar arm motion. Indian J Orthop 2013, doi 10.4103/0019-5413.108882 (PMC3654462). *F (main text; per-angle tables and figures not extracted).*
- [L5] Matsuki K. et al. In vivo 3-dimensional analysis of scapular kinematics: comparison of dominant and nondominant shoulders. J Shoulder Elbow Surg 2011, doi 10.1016/j.jse.2010.09.012. *A.*

Search method, 28 Nov 2026: web search, the Europe PMC REST API (full text taken from PMC open-access XML), and four page-reading subagents for dataset pages. MDPI pages blocked automated reading; open PMC copies were used where they exist. No physiotherapist has reviewed this note (D21).
