# O3: squat rep levels and cues (sprint module E1)

The squat's evidence note. This first part covers tuning only (E1 steps 2 to 4, 9 Dec 2026): the screen of the two pre-registered candidates, the rep levels and the two thresholds, all chosen before any held-out squat was measured. Tuning figures are optimistic by construction and are not a result. The held-out result (step 5) is added below once it is run.

Dataset: Černek, Sedmidubský, Budíková, *REHAB24-6: Physical Therapy Dataset for Analyzing Pose Estimation Methods*, SISAP 2024 (doi 10.1007/978-3-031-75823-2_2; data doi 10.5281/zenodo.13305826), CC BY-NC 4.0. Only summary numbers are in this note; the fixtures and the full tool output stay in `fyp-external-data/rehab24-6/` (D50(f)).

## Method

### Data

- **Developer's takes.** Script `squat_side_v1`, recorded 9 Dec 2026 in the app's recording mode (D10): iPhone 16 Plus, iOS 27.2.1, front camera, 480×640, side view, left side near, arms held straight forward. Each take has 11 reps: 5 ordinary, 3 with the chest tipped forward (`trunkLean`), 3 lowered about half way (`partialDepth`); takes 5 and 6 with mild faults. Labels come from the script by position, so a take is used only if the app counts exactly 11.
- **Dataset.** REHAB24-6 Ex6 (squat), Camera18, MediaPipe landmarks, tuning subjects 1, 2, 3, 5 and 6 (PM_008, PM_022, PM_029, PM_043, PM_105), all with the left side near (`near_side.csv`, module D6). Labelled reps are matched to the app's reps by time (`rehab24-6-plan.md` section 8).

| Take | Set | Faults | File (20261209T…) |
| --- | --- | --- | --- |
| 1 | tuning | obvious | 072931Z |
| 2 | held-out | obvious | 073218Z |
| 3 | tuning | obvious (re-recorded after take 6) | 073944Z |
| 4 | held-out | obvious | 073319Z |
| 5 | tuning | mild | 073457Z |
| 6 | held-out | mild | 073526Z |

The tuning takes are committed in `packages/coach_core/test/fixtures/recorded/`, with the take number, set and fault size written into their notes from the developer's take log (frames unchanged). The held-out takes stay in `fyp-external-data/developer-takes/squat_side_v1/held-out/` until the held-out run; only their headers were read.

### Takes set aside (not committed)

- **First setup, 07:13–07:19Z (six takes).** In tuning takes 3 and 5 ML Kit misplaced the near ankle, heel and toe at knee height at the bottom of the rep (95 of 95 and 137 of 140 deep frames; take 1 of that setup: 0 of 223), with confidence near 0.98, so knee angles of 13 to 22 degrees were reported. The developer had moved the phone to make room for the trunk lean. The whole set was recorded again.
- **A framing test, 07:26:33Z.** Clean ankles, but the near shoulder sat at the top edge of the picture when standing; the phone was moved back. Not kept.
- **Take 3 of the second setup, 07:32:48Z.** 12 reps instead of 11, and its last three ("half depth") reps went as deep as the ordinary ones (knee 72 to 82 degrees), so the script labels did not fit. The developer re-recorded it rather than drop a rep by hand (`rehab24-6-plan.md` section 8, 9 Dec).

### Smoothing and rep windows

All figures use the app's landmark smoothing and its rep phases (`CoachingSession`). A rep's value is read over its descending, bottom and ascending phases.

## Screen (step 2, tuning only)

Working levels top 140, bottom 120, minimum excursion 30: all three developer tuning takes counted 11 of 11. These working levels give a few figures that differ in the second decimal from the final levels' (for example the developer's ordinary tilt up to 55.0° here, 54.9° below).

| Candidate | Data | Ordinary / correct reps | Target reps | Youden threshold | Caught | Others flagged |
| --- | --- | --- | --- | --- | --- | --- |
| Lowest knee angle (`partial_depth`) | developer | 64.4–75.8° | partial depth 90.2–114.0° | 89.2° | 9/9 | 0/24 |
| Lowest knee angle | dataset | 49.2–106.3° | incorrect 46.8–69.7° | none (J −0.03) | 0/16 | 1/40 |
| Largest trunk tilt (`trunk_lean`) | developer | 32.6–55.0° | trunk lean 37.8–56.9° | 37.6° | 9/9 | 8/24 |
| Largest trunk tilt | dataset | 16.7–44.8° | incorrect 27.5–63.6° | 45.1° | 8/16 | 0/40 |

**What the dataset's incorrect reps show (D7 note 1).** Per tuning subject, each rep's lowest knee angle and largest trunk tilt (app smoothing, final levels), as ranges:

| Subject | Correct reps: knee / tilt | Incorrect reps: knee / tilt | Shows |
| --- | --- | --- | --- |
| 1 (PM_008) | 49.2–106.3° / 18.3–44.8° (16 reps) | 69.7° / 53.4° (1 rep) | more lean, depth within the correct range |
| 2 (PM_022) | 60.6–78.4° / 24.1–44.1° (10) | none | – |
| 3 (PM_029) | 71.3–74.0° / 16.6–23.8° (4) | 57.5–67.5° / 37.3–49.5° (5) | more lean, deeper |
| 5 (PM_043) | 84.1–105.5° / 33.8–42.1° (5) | 56.6–68.4° / 27.5–30.3° (5) | deeper, less lean |
| 6 (PM_105) | 68.9–74.5° / 36.7–41.0° (5) | 46.8–69.5° / 46.2–63.6° (5) | more lean, mostly deeper |

No subject's incorrect reps are shallow (none is shallower than that subject's shallowest correct rep), and correct reps of subjects 1 (reps 6 to 12) and 5 (reps 1 to 3) bottomed out at 100.8 to 106.3 degrees: the dataset's physiotherapist accepted shallow squats as correct. Three of four subjects with incorrect reps lean more on them; subject 5 leans less.

**Developer's decisions (9 Dec 2026, `rehab24-6-plan.md` section 8):** partial depth is tuned on the developer's takes only; trunk lean is tuned as pre-registered, pooled, with every dataset incorrect rep as a positive. For partial depth, pooled tuning (developer's takes plus the subjects, incorrect reps as positives) would choose the same 89.23°, with J 0.20 (9/25 caught, 10/55 ordinary reps flagged); the subjects alone give no usable threshold (J −0.03). Leaving the subjects out changes the reported tuning figures, not the threshold.

## Rep levels (step 3)

Top 140°, bottom 125°, minimum excursion 30°, from all tuning recordings with app smoothing:

- the knee stood at or above 149.87° before every rep (developer take 5): margin 9.87°;
- the shallowest scripted or labelled rep bottomed out at 114.02° (developer take 3, a partial-depth rep): margin 10.98°; the dataset's correct reps bottomed out at 106.25° or lower;
- every counted rep moved at least 48.18° each way: margin 18.18° over the minimum excursion, which is the split squat's (29 Nov 2026) against phantom reps.

| Recording | Scripted or labelled | Counted |
| --- | --- | --- |
| developer take 1 | 11 | 11 |
| developer take 3 | 11 | 11 |
| developer take 5 | 11 | 11 |
| subject 1 (PM_008) | 17 | 17 |
| subject 2 (PM_022) | 10 | 10 |
| subject 3 (PM_029) | 9 | 9 |
| subject 5 (PM_043) | 10 | 10 |
| subject 6 (PM_105) | 10 | 10 |

Reps the app counts during an excluded (half-profile) rep are not compared (`rehab24-6-plan.md` section 8): 3, 3, 9, 5 and 10 for subjects 1, 2, 3, 5 and 6, 30 in all against 56 labelled reps compared. The bottom level sits above the dataset's shallowest correct reps on purpose: the dataset's correct squats vary in depth (D7 note 2), and a correct shallow squat that does not reach the bottom level is not counted at all.

## Thresholds (step 4)

Both are rep rules (no minimum duration) with a 4000 ms cool-down, fixed before tuning as for the split squat; since D34 a rep exercise is cued once per rep, so the cool-down changes no figure. Chosen by Youden's J (D33) with `tool/evaluate.dart tune` and the final levels.

| Rule | Tuned on | Threshold | Caught | Ordinary reps flagged | Other fault flagged | J |
| --- | --- | --- | --- | --- | --- | --- |
| `partial_depth` | developer takes 1, 3, 5 | 89.23° | 9/9 | 0/15 | 0/9 trunk lean | 1.00 |
| `trunk_lean` | developer takes 1, 3, 5 + subjects 1, 2, 3, 5, 6 | 40.325° | 18/25 | 12/55 (22%) | 0/9 partial depth | 0.53 |

- **`partial_depth`.** Midway between the shallowest trunk-lean rep (88.28°, take 3 rep 6) and the deepest partial-depth rep (90.18°): a margin under 1°. On the dataset's tuning subjects it would fire on 10 of 40 correct reps (25%), above the 10% pass criterion (section 7), so it may not ship; the held-out run decides.
- **`trunk_lean`.** The developer's ordinary reps lean 32.6 to 54.9°, and the range moves between takes (take 1: 45.8 to 54.9°, so all its ordinary reps flag; take 5: 32.6 to 41.6°). D26 found trunk lean unusable for the split squat; here the rule flags 22% of tuning ordinary reps, so it may also fail section 7. The held-out run decides.
- **Deviation from section 6's wording.** Trunk lean is the rep's largest tilt over the descending, bottom and ascending phases, not the tilt "at the bottom" (amendment of 8 Dec 2026).

Per-rep flags on the tuning takes are pinned in `packages/coach_core/test/fixtures/recorded_squat_9dec_test.dart`.

## Held-out result (step 5)

Run once on 9 Dec 2026, after the thresholds were committed (#79). The full result, the held-out takes and the change to `squat.json` (both cues set to `threshold: null`) are in PR #81; until it merges, `squat.json` on main still has both cues enabled. In short: rep counting 6 of 7 held-out recordings within ±1 (the squat ships on its count); `partial_depth` fired on 16 of 41 held-out correct reps (39%) and `trunk_lean` on 13 of 41 (32%), against at most 10%, so both fail. Subject 10 has no squat in REHAB24-6. The two findings below come from that run.

### What the dataset's "incorrect" squats are

REHAB24-6 labels each rep only correct (1) or incorrect (0) (`raw/Segmentation.txt`: "performed correctly (1) or not (0)"); the squat (Ex6) has no subtype, and nothing names the mistake. What the incorrect reps got wrong can only be read from their angles here, an inference, not a label:

| Held-out subject | Incorrect reps compared | Bottom knee angle, incorrect | Bottom knee angle, correct | Largest trunk tilt, incorrect | Largest trunk tilt, correct |
| --- | --- | --- | --- | --- | --- |
| 8 | 5 | 59.8 to 69.4° (deeper) | 80.7 to 95.0° | 40.0 to 47.4° (less) | 46.0 to 54.3° |
| 7 | 5 | 56.7 to 91.0° (mostly deeper) | 94.1 to 98.6° | 35.3 to 49.6° (more) | 33.6 to 37.7° |
| 4, 9 | 0 (their 3 and 5 incorrect reps are in excluded half-profile reps) | - | - | - | - |

The tuning subjects showed the same: incorrect squats went deeper, not shallower (D7 note 1, sprint spec). So the dataset's incorrect squats are mostly a different way of squatting, not the shallow squat `partial_depth` looks for, and its "caught" figure is a lower bound: the depth cue was in effect judged only on its false alarms.

### What the held-out run shows

- **A fixed threshold from one person does not transfer.** Ordinary squats differ between people by more than the mistakes differ from them: held-out ordinary reps bottomed out from about 60 to 103° and leaned from about 30 to 54°, with build (limb and trunk lengths, ankle mobility, stance) a likely reason. One line cannot mark "too shallow" or "too much lean" for everyone.
- **Within one person the cues worked.** On the developer's held-out takes 2 and 4: no ordinary rep flagged by either cue; trunk lean caught 6 of 6, partial depth 4 of 6.
- **Rep counting does transfer:** 41 of 41 dataset reps matched, 6 of 7 recordings within ±1.
- **Limits.** Four held-out dataset subjects, labels without a mistake type, and one developer. Enough to show the spread is too wide for one threshold; not a precise picture of how people vary.
