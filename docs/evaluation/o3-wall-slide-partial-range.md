# O3: can the wall slide detect half-range reps? (7 Dec 2026)

**Question.** Does any measurement the code already has tell the scripted half-range wall slide reps from full reps on the 28 Nov recordings? Only recordings already committed were used; nothing new was recorded. This is a follow-up to [`o3-wall-slide.md`](o3-wall-slide.md), whose figures are unchanged, and to D44.

**Answer: no.** No measurement separates them in a form the app could cue.

- **Peak measures (how high the rep went) do not separate at all.** On the tuning takes the best Youden's J of any peak measure was 0.17 (wrist above shoulder, the existing `partial_range` measurement). The half-range reps went as high as the good reps. Their upper arms were even slightly *more* raised (lowest upper-arm tilt 14° to 26°, against 17° to 40° on good reps).
- **Start measures (how far down the arms came before the rep) separate partly** (J 0.65 to 0.69), but only because the developer's good reps went *below* the start position the app asks for. The half-range reps started near that position (upper arms about at shoulder height). A threshold here would cue a user for returning exactly to the start the setup text describes. On take 3, where the developer's own start was closest to that position, the first rep is one of the two negatives the best start rule flags.
- **So `partial_range` stays disabled** with its `TODO(threshold)`. No new rule was chosen, so none was run on the held-out takes. The held-out takes were not used for anything in this analysis, apart from the "what a user hears today" table below, which uses the shipped rules unchanged.

**What a user hears today on a half rep** (held-out takes 2, 4, 6, shipped rules; see the last section): "keep your elbows level" on 5 of 9, **"That's it." on 3 of 9**, and nothing on 1. "That's it." confirms that the elbow correction on the rep before worked. The elbows were level by then, but the rep was still a half rep, and the user hears nothing about range. This is the behaviour already shipped, now listed rep by rep.

## Method

### Takes, split and labels

- The six wall slide takes of 28 Nov (`packages/coach_core/test/fixtures/recorded/wall_slide_front_v1_front_developer_20261128T*.json`), as described in [`o3-wall-slide.md`](o3-wall-slide.md). The 26 Oct take was not used.
- **Split, as fixed before the 28 Nov data (D26):** tuning takes 1, 3, 5 (085543Z, 085648Z, 085812Z); held-out takes 2, 4, 6 (085619Z, 085744Z, 085843Z). Each take's notes name its set. The tool reads the set from the notes and refuses held-out takes for screening.
- **Labels** come from the script `wall_slide_front_v1`, by position: reps 1 to 5 ordinary, 6 to 8 `unevenElbowHeight`, 9 to 11 `partialRange` ("Slide only about half way up, then back to the start"). Every tuning take has three labelled half-range reps, and the app counted 11 of 11 reps on all three, so every rep could be matched. There are no relabel sidecars.

### Candidates, fixed before running

The candidates are in [`packages/coach_core/tool/wall_slide_range_candidates.json`](../../packages/coach_core/tool/wall_slide_range_candidates.json). Each is a form rule built only from measurement types the code already has (joint angle, segment tilt from vertical, vertical offset, section 7.4; 2D only, no z). Each rule's direction was written down before the takes were screened, from what a shorter slide should do:

- **Peak** (the rep's extreme in the phases above the top rep level: descending, bottom, ascending, as `partial_range` reads): wrist above shoulder (mean, left, right; the existing measure), wrist above nose, wrist above eye, elbow above shoulder, upper-arm tilt from vertical (mean, left, right; the lowest tilt is the most raised arm) and elbow angle (mean, left, right; the highest is the straightest). The rule fires if the peak is lower, or the tilt larger.
- **Start** (the same, plus the top phase, so a rep's window also holds the lowering after the previous rep and the start position before it): the lowest wrist and elbow height, the highest upper-arm tilt and the smallest elbow angle. The rule fires if the arms stayed higher.
- **Range** (peak minus start, for wrist height and upper-arm tilt): **analysis only.** No rule evaluation in the code subtracts two per-rep values, so a range rule could not ship without new code.

Each rep's value is the statistic the app's rule compares with its threshold (`ruleStatistics`, the same code `tool/evaluate.dart` uses, checked against the app by `rule_statistic_equivalence_test.dart`). Its threshold was chosen by D33: the highest Youden's J, with every rep without `partialRange` (ordinary and uneven-elbow) counted as negative, and ties going to fewer flagged negatives (`tuneThreshold`).

To reproduce (from `packages/coach_core`):

```bash
dart run tool/screen_candidates.dart screen --exercise ../../assets/exercises/wall_slide.json --candidates tool/wall_slide_range_candidates.json test/fixtures/recorded/wall_slide_front_v1_front_developer_20261128T085543Z.json test/fixtures/recorded/wall_slide_front_v1_front_developer_20261128T085648Z.json test/fixtures/recorded/wall_slide_front_v1_front_developer_20261128T085812Z.json
```

Add `--detail <candidate id>` for one candidate's value on every rep.

## Results on the tuning takes (1, 3, 5)

33 reps: 15 ordinary, 9 uneven-elbow, 9 half-range. Wrist and elbow heights are in shoulder widths; tilts and angles in degrees.

| Candidate | Fires when | Ordinary (15) | Half range (9) | Uneven elbow (9) | Youden threshold | J | Half reps caught | Negatives flagged |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Peak wrist above shoulder, mean (`partial_range` today) | lower | 1.52 to 3.15 | 1.68 to 1.82 | 1.52 to 1.84 | 1.830 | 0.17 | 9/9 | 20/24 |
| Peak wrist above shoulder, left | lower | 1.50 to 3.08 | 1.65 to 1.79 | 1.53 to 1.84 | 1.792 | 0.17 | 9/9 | 20/24 |
| Peak wrist above shoulder, right | lower | 1.54 to 3.22 | 1.69 to 1.86 | 1.47 to 1.84 | 1.875 | 0.13 | 9/9 | 21/24 |
| Peak wrist above nose | lower | 0.98 to 2.34 | 1.20 to 1.38 | 1.09 to 1.29 | 1.396 | 0.13 | 9/9 | 21/24 |
| Peak wrist above eye | lower | 0.89 to 2.13 | 1.08 to 1.27 | 0.99 to 1.17 | 1.275 | 0.13 | 9/9 | 21/24 |
| Peak elbow above shoulder | lower | 0.62 to 1.38 | 0.77 to 0.91 | 0.63 to 0.88 | 1.142 | 0.04 | 9/9 | 23/24 |
| Peak upper-arm tilt, mean | less raised | 16.8 to 40.3 | 13.9 to 26.2 | 19.2 to 38.6 | 39.45 | −0.04 | 0/9 | 1/24 |
| Peak upper-arm tilt, left | less raised | 19.7 to 41.5 | 18.1 to 31.4 | 22.1 to 40.8 | 20.05 | −0.03 | 8/9 | 22/24 |
| Peak upper-arm tilt, right | less raised | 8.0 to 38.5 | 9.8 to 21.1 | 16.2 to 36.5 | 8.88 | 0.04 | 9/9 | 23/24 |
| Peak elbow angle, mean | less straight | 128.9 to 161.1 | 137.8 to 151.4 | 128.4 to 139.8 | 156.28 | 0.04 | 9/9 | 23/24 |
| Peak elbow angle, left | less straight | 126.5 to 154.9 | 134.7 to 150.7 | 129.6 to 139.9 | 152.79 | 0.04 | 9/9 | 23/24 |
| Peak elbow angle, right | less straight | 131.8 to 174.4 | 139.7 to 153.4 | 127.3 to 141.4 | 163.91 | 0.04 | 9/9 | 23/24 |
| Start wrist above shoulder, mean | higher | 0.02 to 0.70 | 0.33 to 0.90 | 0.02 to 0.69 | 0.616 | **0.69** | 7/9 | 2/24 |
| Start elbow above shoulder | higher | −0.76 to −0.08 | −0.44 to 0.15 | −0.74 to −0.11 | −0.192 | 0.65 | 7/9 | 3/24 |
| Start upper-arm tilt, mean | more raised | 96.3 to 151.6 | 78.8 to 127.4 | 98.3 to 150.2 | 105.24 | 0.65 | 7/9 | 3/24 |
| Start elbow angle, mean | straighter | 47.2 to 71.1 | 55.5 to 88.1 | 48.3 to 72.5 | 68.23 | 0.65 | 7/9 | 3/24 |
| Range of wrist height (analysis only) | smaller | 1.04 to 2.88 | 0.81 to 1.42 | 1.04 to 1.62 | 1.037 | 0.67 | 6/9 | 0/24 |
| Range of upper-arm tilt (analysis only) | smaller | 76.6 to 118.0 | 64.9 to 107.3 | 76.4 to 122.0 | 94.71 | 0.60 | 8/9 | 7/24 |

The 3.15 (and 3.08, 3.22, 2.34, 2.13, 1.38) on ordinary reps is the one tracking spike on take 5 rep 4, also noted in `o3-wall-slide.md`. Leaving it out would not change any finding: the half-range ranges would still sit inside the other reps' ranges.

### Reading

**Peak.** Every peak range for half-range reps lies inside the range for the other reps, so no threshold catches them without flagging most other reps (J 0.17 at best, flagging 20 of 24 negatives). This repeats the D44 finding with every peak measure the code can make, not only the wrist. The half-range reps were not short at the top. By upper-arm tilt they were slightly higher than the good reps:

| Peak upper-arm tilt, mean (°) | 1 | 2 | 3 | 4 | 5 | 6 (u) | 7 (u) | 8 (u) | 9 (h) | 10 (h) | 11 (h) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Take 1 | 19.5 | 34.5 | 34.1 | 40.3 | 30.4 | 28.2 | 24.2 | 27.1 | 20.1 | 18.5 | 19.7 |
| Take 3 | 19.7 | 29.9 | 22.7 | 23.6 | 27.7 | 26.6 | 19.2 | 21.9 | 17.2 | 13.9 | 20.4 |
| Take 5 | 26.3 | 28.3 | 26.1 | 16.8 | 18.6 | 38.6 | 28.1 | 36.4 | 26.2 | 23.2 | 24.7 |

(u: uneven elbow, h: half range; lower is more raised.)

**Start.** Here the half-range reps do differ: they did not come down as far. (The `partial_range` source in `wall_slide.json` gives the half-range start as 0.65 to 0.90. That covers reps 10 and 11 only. The 0.33 to 0.90 here includes rep 9, whose window holds the lowering after the last uneven rep.) The best rule ("start wrist height above 0.616") catches 7 of 9 and flags 2 of 24 other reps, a J close to the shipped elbow rule's tuning J (0.76). But look at where the reps started:

| Start upper-arm tilt, mean (°) | 1 | 2 | 3 | 4 | 5 | 6 (u) | 7 (u) | 8 (u) | 9 (h) | 10 (h) | 11 (h) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Take 1 | 122.5 | 151.6 | 132.2 | 146.2 | 148.4 | 150.2 | 110.1 | 122.0 | 127.4 | 91.6 | 85.6 |
| Take 3 | 96.3 | 124.6 | 131.9 | 126.1 | 127.6 | 124.0 | 102.0 | 98.3 | 102.9 | 78.8 | 86.5 |
| Take 5 | 116.3 | 131.1 | 127.1 | 131.1 | 132.5 | 146.2 | 107.6 | 112.9 | 120.9 | 96.6 | 102.2 |

A tilt of 90° is the upper arm level with the shoulder: the start position in the app's setup text and the script ("upper arms at shoulder height"). Between good reps the developer lowered the upper arms to 125° to 152°, 35° to 62° *below* that start. The half-range reps 10 and 11 returned to about 79° to 102°, which is close to the scripted start. So in these takes "half range" mostly means "returned to the start the app asks for", and "good" means "went lower than that". The same holds for the elbow height (scripted start about 0; good reps −0.44 to −0.76, half-range reps 10 and 11 −0.16 to +0.15) and for the wrist height.

Rep 1 is the clearest case, because its window holds the start position the developer stood in before the first slide, with no earlier rep. That start was not the same on every take (`tool/rep_trace.dart --frames`):

- **Take 3:** held at 0.70 to 0.71 shoulder widths (wrist above shoulder), upper-arm tilt 96°, close to the scripted 90°. This rep is one of the two negatives the 0.616 rule flags, and the 105° tilt rule flags it too.
- **Take 1:** a plateau of 0.70 to 0.72 before the first slide, but the rep's lowest value is 0.37 (tilt 122°), from the arms still rising at the very start of the recording.
- **Take 5:** held at about 0.44 to 0.52 (tilt 116°), below shoulder height.

So the developer's own start varied, and only take 3 is close to the scripted one. The argument rests on the setup text plus take 3, not on all three takes: a user who starts and returns exactly as the setup describes (upper arms at shoulder height, tilt about 90°) is past every start threshold in the table and would be told about it on most reps. The cue would also have to say "lower your arms further", not "slide higher". Nothing in the evidence notes ([`docs/content/exercise-evidence.md`](../content/exercise-evidence.md)) supports going below shoulder height. The one source on elevation (Hardwick et al. 2006 [20]) describes the exercise working "at and above 90°", which is the scripted start. A threshold that asks for more would be invented, so no start rule was taken to the held-out takes.

**Range.** Peak minus start is no better. It needs new code (a per-rep range evaluation), and it inherits the start problem: take 3 rep 1, which started from the scripted start, is the ordinary rep with the smallest wrist range (1.04), level with the threshold.

**Why nothing works.** The 28 Nov half-range reps were short at the *bottom* of the slide, not at the top. None of the recordings has a rep that stops short of full height, which is the fault the `slide_higher` cue ("Slide your arms a little higher") is about. Such a rule cannot be tuned or tested from these takes.

## What a user hears on a half rep today

This uses the **shipped** `wall_slide.json` unchanged (`uneven_elbow_height` at 0.19, `partial_range` disabled) on held-out takes 2, 4, 6. Those takes' elbow-cue flags were already reported on 28 Nov (5 of 9 half-range reps cued). Nothing was tuned on them, and no candidate above was computed on them. The new information is which words are spoken (D34: one cue per rep, from the highest-priority flagged rule; a repeat form after a correction; "That's it." on the next unflagged rep the rule could measure).

```bash
dart run tool/screen_candidates.dart spoken --exercise ../../assets/exercises/wall_slide.json test/fixtures/recorded/wall_slide_front_v1_front_developer_20261128T085619Z.json test/fixtures/recorded/wall_slide_front_v1_front_developer_20261128T085744Z.json test/fixtures/recorded/wall_slide_front_v1_front_developer_20261128T085843Z.json
```

| Take | Rep 9 (half) | Rep 10 (half) | Rep 11 (half) |
| --- | --- | --- | --- |
| 2 | "Wait. Keep your elbows level." | "Wait. Keep your elbows level." | "That's it." |
| 4 | "Wait. Keep your elbows level." | "That's it." | "Wait, one elbow is lower. Keep them level." |
| 6 | "Wait. Keep your elbows level." | "That's it." | (nothing) |

This is the cue sequence over one continuous 11-rep scripted take, not literally the speech of a set in the app. Set lengths come from progression (D30), and the last rep of a set gets "N. Done." without "Wait" (D34).

On 3 of 9 half-range reps the app says "That's it." That cue confirms the previous elbow correction worked. The elbows were level by then, but the rep was still a half rep. On the 28 Nov iPhone check, half-height reps tried live were not counted as reps at all, so in real use the result may differ (see `progress.md`, 28 Nov).

If a half-range rule is ever enabled, priority matters: today `uneven_elbow_height` has priority 1 and `partial_range` 2, so on a rep that both flag, the elbow cue is spoken. Rep 9 of every held-out take would be such a rep.

## Limitations

- **One person, one session, scripted blocks** (as in `o3-wall-slide.md`). How the developer performed "half range" decides this result. Another person, or the same person told "stop half way up", might produce reps that are short at the top, which a peak measure could catch.
- **Developer labels only (D21).** No physiotherapist or second rater.
- **Many candidates, one small set.** Eighteen candidates were screened on 33 tuning reps. Had one separated, its tuning J would have been optimistic for that reason too, which is why a held-out run is required before any rule ships. None did, so no held-out run was made.
- **The start measures' problem is a validity argument, not a held-out result.** It rests on the scripted start (upper arms at shoulder height) and on what the good reps did, both from the tuning takes and the script. It was not tested on other users.
- **Not checked on the device.** Everything here is offline, from recorded landmarks.

## Decision for the developer

The data support one option: keep `partial_range` disabled and report this as a finding. In the report, half reps go under the limitations already noted in FC-7 and D44, with the reason now known: the recorded half reps differed only at the start of the slide.

A working half-range cue would need new recordings of reps that stop short at the top, and possibly a range rule (peak minus the user's own start), which needs new code. Both are outside "no new recordings" and the remaining days. Nothing in `wall_slide.json` was changed.
