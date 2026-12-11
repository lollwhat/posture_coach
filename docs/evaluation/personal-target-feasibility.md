# Personal target: feasibility check on tuning data (11 Dec 2026)

> **Exploratory. Tuning data only. Outside the pre-registered measures (`rehab24-6-plan.md` section 6). Not a held-out result.**
> This note answers one question for the developer's proposal of 9 Dec 2026, "personal target coaching" (not committed; status: idea, not agreed): is it worth building? The proposal compares each rep with the user's own earlier reps instead of a fixed angle, and asks for a 2–3 hour check on tuning data before any building (its section 7). It changes no app code, asset, threshold or decision. Nothing here can be reported as a test of the cue. Tuning figures are optimistic by construction.

Dataset: Černek, Sedmidubský, Budíková, *REHAB24-6: Physical Therapy Dataset for Analyzing Pose Estimation Methods*, SISAP 2024 (doi 10.1007/978-3-031-75823-2_2; data doi 10.5281/zenodo.13305826), CC BY-NC 4.0. Only summary numbers are in this note. The fixtures and the full tool output stay outside the repository (D50(f)).

## Verdict: unclear. Do not build it before the freeze; make it the report's next step

- **It removes the between-person false flags in the one case the data has.** Tuning subject 5's first three correct squats bottomed at 102.4–105.5° at the knee. The fixed 89.23° threshold flagged all three; against their own reps none of their correct reps was flagged. That is one subject, and a weak test: under median3 those three reps set the reference and are never judged, and under the first rep only two are. For subjects 2, 3 and 6 neither rule flags anything (the personal reference at any T from 5° to 20°). On the split squat, the first-rep reference flags the same two reps of subject 5 as the fixed threshold does.
- **It does not fix depth that changes within a set, and the dataset's correct reps do change.** Subject 1's correct squats went from about 80° (reps 1–5) to about 104° (reps 6–12), then down to 49–75°. All the personal-reference false flags on squats come from that one recording: 7 of 15 judged reps (first rep, T 5–15°), 7 of 13 (median3, T 3–20°), 5–6 of 15 (running median, T 5–15°). Across the five subjects the rate is 17–32% at the chosen T, depending on the variant, against 25% for the fixed threshold. Like for like, on the reps median3 judges, median3 (T 3–20°) and the fixed threshold both flag **7 of 25** dataset correct reps. That is no gain, and it is well above the 10% that `rehab24-6-plan.md` section 7 asks of a new cue.
- **Catches across people cannot be measured on this data.** None of the dataset's incorrect squats or lunges are shallow: the personal reference flagged none of those it judged (36–38 of the 40, depending on the variant), and the fixed thresholds flagged none of the 40. The only shallow reps are the developer's scripted ones. Those it catches 9 of 9 for each exercise at any T up to 15°, but so does the fixed threshold, on the developer.
- **The split squat's tuning subjects are too few to say anything** (16 correct reps in view, 3 subjects). Their one problem is the same kind of within-set change (subject 5's first two correct lunges were 116° and 122°, then 93–104°).

So the tuning data are consistent with the reasoning behind the idea (one subject's steady shallow depth stops being flagged), but they cannot show that the cue would pass. Its remaining false flags come from a source a personal reference cannot remove. Its catches on other people are untested, because no one but the developer did a deliberately shallow rep. With the freeze on 13 Dec, about 2 days to build (the proposal's estimate) and no unread data to test it on (below), it is best written up as the designed next step, with these figures. If it is built later, use **the median of the first 3 reps** (it survives a bad first rep; see Risks).

## Method

### Data (tuning only)

| Exercise | Developer (labels by script position: reps 1–5 ordinary, 6–8 trunk lean, 9–11 partial depth) | REHAB24-6 tuning subjects (Camera18, side view, MediaPipe landmarks, left side near) |
| --- | --- | --- |
| Squat | `squat_side_v1` takes 1, 3, 5 of 9 Dec (072931Z, 073944Z, 073457Z; take 5 mild), read from tag `e1-squat-final` with `squat.json` from the same tag | Ex6: subjects 1, 2, 3, 5, 6 (PM_008, PM_022, PM_029, PM_043, PM_105) |
| Split squat | `split_squat_side_v2` takes 1, 3, 5 of 28 Nov (093940Z, 094115Z, 095831Z; take 5 mild), `split_squat.json` as on `main` (leg-swap repair on) | Ex5 lunge: subjects 2, 3, 5, 6 (PM_021, PM_028, PM_042, PM_104; subject 1 has no lunges). Subject 3's in-view reps are all incorrect, so it adds no correct rep. PM_028 and PM_042 have the right leg leading, so the app measures the back knee there |

Not read: the developer's held-out takes (squat 2, 4, 6 of 9 Dec; split squat 2, 4, 6 of 28 Nov) and the held-out subjects 4, 7, 8, 9 and 10. The tool refuses any fixture outside the tuning set. Its guard uses `TakeSet.of`, which checks a dataset header against the subject split. It was shown refusing a tuning take whose notes were relabelled held-out, and a dataset fixture whose subject was changed to 4, both scratch copies outside the repository. Two things were seen before this check and are disclosed: the held-out per-rep values that `o3-split-squat.md` and `o3-squat.md` print, read while reading those notes for labels; and D7's per-subject summary in `o3-rehab24-6.md`. None was used here.

**Deviation.** For the split squat, `rehab24-6-plan.md` section 1 holds every dataset subject out, because its fixed cue was tuned before the dataset existed. Module D7 has already run the fixed cue on all of them. Here the tuning subjects' lunges are used as tuning data for a new, non-pre-registered measure, as the brief for this check asked (it named the tuning subjects' squat and lunge side views). The developer agreed to this deviation on 11 Dec 2026, after the check was run (developer's decision: keep the lunges, disclosed). The tool refuses dataset fixtures for an exercise with existing cues (split squat, wall slide), as `screen_candidates.dart` does, unless it is run with `--existing-cue-dataset yes`, which prints the deviation in its output. Held-out subjects are refused either way.

### Reps and values

`packages/coach_core/tool/personal_target.dart` (new; its reference logic is tested in `test/evaluation/personal_target_tool_test.dart`). It calls `observeTake`, the same path as `evaluate.dart` and `screen_candidates.dart`: the app's smoothing, rep counting, phases and `partial_depth`'s `repMinimum` (the rep's lowest near-side knee angle over the descending, bottom and ascending phases). Dataset reps are matched to the labelled reps by time. Squat: every recording counted exactly (developer 11/11/11; dataset 17, 10, 9, 10, 10 labelled reps, all matched). Split squat: developer 11/11/11; dataset 10, 8, 13 and 9 reps matched. The app missed labelled reps 1–3 of PM_028 and rep 1 of PM_104, as in D7 (`o3-rehab24-6.md`), so those sets start at labelled rep 4 and rep 2. That gives 16 of 17 in-view correct lunges and 24 of 27 incorrect ones.

Each recording is treated as one set: its reps in time order. For a dataset recording this means its in-view, matched reps only. Half-profile reps are left out, because their camera view differs.

### Rule compared

- **Fixed:** the rep is flagged if its lowest knee angle is above the threshold. Squat 89.23° (as tuned on 9 Dec, before it was disabled); split squat 110° (as shipped).
- **Personal:** deviation = the rep's lowest knee angle − the reference (degrees shallower). The rep is flagged if the deviation is greater than T. Three references:
  - **first**: the first rep; that rep is not judged.
  - **median3**: the median of the first 3 reps; those three are not judged.
  - **running**: the median of all earlier reps in the set, flagged or not; rep 1 is not judged.
- Denominators are the reps each method judges, so median3 judges fewer. The fixed threshold is also given on the reps median3 judges, for a like-for-like count.

### How T was chosen

Decided before the first run, but not written down before it (the tool prints T and the dataset figures in the same run). Taken from the developer's ordinary reps only: **T = the smallest whole degree at or above the largest deviation any of the developer's ordinary tuning reps shows from its reference**. That is the developer's own rep-to-rep spread; by construction no developer ordinary rep is flagged. Dataset correct reps were not used to choose T, because they are what the false-flag rate is measured on. Results are also given for T from 3° to 25°.

| | Developer ordinary reps: pooled within-take SD | Largest deviation: first / median3 / running | T chosen: first / median3 / running |
| --- | --- | --- | --- |
| Squat | 1.7° | 4.3 / 1.1 / 5.1° | 5 / 2 / 6 |
| Split squat | 2.5° | 6.4 / 4.6 / 4.6° | 7 / 5 / 5 |

The developer's spread is small (SD 1.1–2.6° per take), so the chosen T values are small too. Some dataset subjects vary more within a set (below). T near 10° is closer to the proposal's guess ("roughly 10° or more"); on this data the false-flag counts barely change between T = 5° and T = 15° (tables below).

## Results

### Squat

| Method | T | Developer ordinary flagged | Developer partial depth caught | Developer trunk lean flagged | Dataset correct flagged | Dataset incorrect flagged |
| --- | --- | --- | --- | --- | --- | --- |
| Fixed, every rep | 89.23° | 0/15 | 9/9 | 0/9 | 10/40 (25%) | 0/16 |
| Fixed, reps 4 on | 89.23° | 0/6 | 9/9 | 0/9 | 7/25 (28%) | 0/16 |
| First rep | 5 (chosen) | 0/12 | 9/9 | 8/9 | 7/35 (20%) | 0/16 |
| First rep | 10 / 15 / 20 | 0/12 | 9/9 / 9/9 / 9/9 | 4/9 / 1/9 / 0/9 | 7/35 / 7/35 / 2/35 | 0/16 |
| Median of first 3 | 2 (chosen) | 0/6 | 9/9 | 9/9 | 8/25 (32%) | 0/16 |
| Median of first 3 | 10 / 15 / 20 | 0/6 | 9/9 / 9/9 / 9/9 | 1/9 / 1/9 / 0/9 | 7/25 / 7/25 / 7/25 | 0/16 |
| Running median | 6 (chosen) | 0/12 | 9/9 | 6/9 | 6/35 (17%) | 0/16 |
| Running median | 10 / 15 / 20 | 0/12 | 9/9 / 9/9 / 7/9 | 2/9 / 1/9 / 0/9 | 6/35 / 5/35 / 2/35 | 0/16 |

Dataset correct reps flagged, per subject:

| Method | T | Subject 1 | 2 | 3 | 5 | 6 |
| --- | --- | --- | --- | --- | --- | --- |
| Fixed, every rep | 89.23° | 7/16 | 0/10 | 0/4 | **3/5** | 0/5 |
| First rep | 5–15 | 7/15 | 0/9 | 0/3 | **0/4** | 0/4 |
| Median of first 3 | 3–20 | 7/13 | 0/7 | 0/1 | 0/2 | 0/2 |
| Running median | 6–10 | 6/15 | 0/9 | 0/3 | 0/4 | 0/4 |

- **Separation on the developer.** Ordinary reps lay at most 5.1° past their reference; partial-depth reps lay at least 20.7° past it (16.1° for the running median, which lets earlier partial reps into the reference). The fixed threshold separated the developer's ordinary reps from the partial-depth ones just as well: ordinary up to 75.8°, partial from 90.2°. Its weak spot was a margin under 1° to a trunk-lean rep (88.3°). So within one person both rules work, as `o3-squat.md` found on held-out takes. The personal reference's gain can only show across people.
- **Trunk-lean reps** were 4.7–18.5° shallower than the reference (3.8–18.0° for the running median), so a low T flags most of them. This is the same issue the fixed cue had, in a milder form.
- **Without subject 1:** fixed 3/24, personal 0/20 (first rep), 0/12 (median3), 0/20 (running), at every T from 5° to 20°.
- **Within-person spread of correct reps (SD):** subjects 2, 3 and 6: 6.1°, 1.3° and 2.1°. Subject 2's depth changed, but deeper (74.5° to 60.6°), which a "shallower than" rule ignores. Subject 5: 10.4°, also deeper (102.4–105.5° to 84–86°). Subject 1: 19.0°.

### Split squat

| Method | T | Developer ordinary flagged | Developer partial depth caught | Developer trunk lean flagged | Dataset correct flagged | Dataset incorrect flagged |
| --- | --- | --- | --- | --- | --- | --- |
| Fixed, every rep | 110° | 0/15 | 9/9 | 0/9 | 2/16 (13%) | 0/24 |
| Fixed, reps 4 on | 110° | 0/6 | 9/9 | 0/9 | 0/8 | 0/20 |
| First rep | 7 (chosen) | 0/12 | 9/9 | 7/9 | 2/14 | 0/22 |
| First rep | 10 / 15 / 20 | 0/12 | 9/9 / 9/9 / 7/9 | 5/9 / 3/9 / 3/9 | 2/14 / 1/14 / 0/14 | 0/22 |
| Median of first 3 | 5 (chosen) | 0/6 | 9/9 | 7/9 | 1/8 | 0/20 |
| Median of first 3 | 10 / 15 / 20 | 0/6 | 9/9 / 9/9 / 7/9 | 5/9 / 3/9 / 3/9 | 0/8 | 0/20 |
| Running median | 5 (chosen) | 0/12 | 9/9 | 7/9 | 4/14 | 0/22 |
| Running median | 10 / 15 / 20 | 0/12 | 9/9 / 9/9 / 6/9 | 6/9 / 3/9 / 3/9 | 2/14 / 0/14 / 0/14 | 0/22 |

- **Dataset false flags all come from two subjects.** Subject 5 (back knee): the fixed cue and the first-rep reference flag the same two reps, its second and third, at 116° and 122°; its later correct reps were 93–104°. Subject 6: at T = 5, one rep 5.6° past its reference under median3, and two of its three judged reps under the running median (4/14 in all, with subject 5's two). Subject 2: none.
- **Developer:** ordinary reps lay at most 6.4° past their reference; partial-depth reps lay at least 19.1° past it (15.7° running). Take 3's partial reps were the closest, because that take's ordinary reps were shallow (87–92°). Trunk-lean reps were 3.4–32.8° shallower than the reference: in the split squat, leaning came with less depth (`o3-split-squat.md`).
- With 16 correct reps from three subjects, these rates mean little.

## Known risks, measured where the data allow

1. **A bad first rep spoils the reference.**
   - *Measured by injection*: rep 1 of each developer take was replaced with 18°, inside the 13–22° knee angles ML Kit gave when it placed the ankle at knee height (E1's first setup, `o3-squat.md`). Effect on the developer's ordinary reps, at the chosen T (catches stay 9/9):

     | Reference | Squat | Split squat |
     | --- | --- | --- |
     | First rep | 12/12 flagged, at every T | 12/12 flagged, at every T |
     | Running median | 6/12 (reps 2 and 3 of each take) | 6/12 (reps 2 and 3 of each take) |
     | Median of first 3 | 3/6 at T = 2 (the median moves by up to 1.7°); 0/6 at T ≥ 3 | 0/6, unchanged |

   - *Seen in the data*: the first in-view rep of lunge subject 5 is an incorrect rep (105.6°), and the first-rep reference flags the next two correct reps against it. Median3 does not.
   - *The cost of median3*: the first three reps of every set go unjudged, so a set that starts shallow is not caught, and a 3-rep set gets no cue at all.
   - *Untested here*: in the developer's script the partial-depth reps always come last, so the first three reps were always ordinary. That is the best case.
2. **Within-person drift.** REHAB24-6 subject 1's correct squats: reps 1–5 at 75.6–84.8°, reps 6–12 at 100.8–106.2°, reps 13–16 at 49.2–74.9°.
   - Reps 6–12 are 16–27° shallower than any reference built from the start of the set. The first-rep and running references flag them up to T = 15°, and median3 up to T = 20°. The running median catches up after a few reps (6 flagged instead of 7), so it adapts to drift. That also means it would adapt to a user who slowly goes shallower.
   - The proposal estimated about 7 of the 40 correct tuning reps; the count is 7 (first and median3), or 6 (running).
   - To the app this is a real drop in depth; the dataset labels it correct. No depth rule, fixed or personal, can remove it. It is a question of what the cue is for.
3. **Between-take drift of the developer's own depth.** Mean ordinary depth per take, same day and same setup: squat 71.9°, 69.9°, 66.6°; split squat 80.6°, 89.5°, 83.6°. A reference taken afresh in each set (the proposal's option A) is not affected. A target saved once and reused across sessions (its option B) would have been off by up to 9° for the split squat on the same day.

## What a later held-out test would need

- **No unread data is left for either exercise:**
  - Squat: the held-out takes and subjects 4, 7, 8 and 9 were run on 9 Dec (E1).
  - Split squat: the held-out takes 2, 4 and 6 were run on 28 Nov, and every REHAB24-6 lunge, held-out subjects included, was run on 8 Dec (D7).
  - Their per-rep depths are partly printed in the O3 notes. For example, D7's split squat false flags were mostly held-out person 9, whose correct lunges were all at 115–120°: the kind of steady shallow depth a personal reference is meant to accept, but not measured here. A re-run on that data would not be blind and would have to say so.
- **New recordings:**
  - New developer takes, with the partial-depth reps at varied positions, including within the first three reps, and the order fixed in the script before recording.
  - Ideally, other people doing their own ordinary depth plus deliberately shallow reps. Only that measures catches across people, which REHAB24-6 cannot (its incorrect reps are not shallow). It needs their consent, and recording mode is a dev build (D10).
- **A dated amendment to `rehab24-6-plan.md`, or a new pre-registration, written before recording.** It would fix the reference (median of first 3, by this check), T and its source, which reps are judged, whether trunk-lean reps count against the cue, and the pass criterion. Section 7's 10% false-flag limit would need a stated answer for within-set depth changes like subject 1's.

## Reproduce

From `packages/coach_core`. `$D` is `~/Desktop/fyp-external-data/rehab24-6/fixtures/mediapipe`. `$SQ` is a folder holding `assets/exercises/squat.json` and the three squat tuning takes, extracted from tag `e1-squat-final` with `git show` (the squat is not on `main`, D60).

```bash
dart run tool/personal_target.dart --exercise $SQ/squat.json --rule partial_depth --fault partialDepth --fixed 89.23 --near-side left --glitch 18 $SQ/squat_side_v1_front_developer_20261209T072931Z.json $SQ/squat_side_v1_front_developer_20261209T073944Z.json $SQ/squat_side_v1_front_developer_20261209T073457Z.json $D/squat_side_rehab24-6_PM_008_c18.json $D/squat_side_rehab24-6_PM_022_c18.json $D/squat_side_rehab24-6_PM_029_c18.json $D/squat_side_rehab24-6_PM_043_c18.json $D/squat_side_rehab24-6_PM_105_c18.json
```

```bash
dart run tool/personal_target.dart --exercise ../../assets/exercises/split_squat.json --rule partial_depth --fault partialDepth --fixed 110 --near-side left --glitch 18 --existing-cue-dataset yes test/fixtures/recorded/split_squat_side_v2_front_developer_20261128T093940Z.json test/fixtures/recorded/split_squat_side_v2_front_developer_20261128T094115Z.json test/fixtures/recorded/split_squat_side_v2_front_developer_20261128T095831Z.json $D/split_squat_side_rehab24-6_PM_021_c18.json $D/split_squat_side_rehab24-6_PM_028_c18.json $D/split_squat_side_rehab24-6_PM_042_c18.json $D/split_squat_side_rehab24-6_PM_104_c18.json
```

The tool prints every rep's value and deviation, the within-person spread, the T sweep and the per-subject table. That full output contains dataset-derived per-rep values, so it stays outside the repository.
