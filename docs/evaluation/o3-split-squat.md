# O3: split squat partial-depth cue, held-out result (28 Nov 2026)

The second D26 result: how well the split squat's one cue (`partial_depth`, "Lower a little further, if it feels comfortable.") agrees with the developer's own labels on held-out recordings. Rep counting (FC-6) and frame rate (O2, NF-1) on the same takes are reported too. The wall slide result is in [`o3-wall-slide.md`](o3-wall-slide.md).

**Headline (held-out takes 2, 4 and 6):** on the two obvious takes (2 and 4, 22 reps) the app counted 11 of 11 reps each. The cue fired on all 6 partial-depth reps, on none of the 10 good reps and on none of the 6 trunk-lean reps. Cohen's kappa was 1.00. The mild take (6) **could not be scored**: the app counted 12 reps against the script's 11, so its reps cannot be matched to the script by position (the rule fixed in advance, D33). This is one person in one session, scored against the developer's own labels (D21).

**Finding: rep counting failed on the mild take.** Take 6 has four counting errors: two reps merged into one, and three extra reps (see Rep counting). The rep levels also had a margin of only 0.7° on held-out take 4. The perfect cue agreement on takes 2 and 4 depends on the count being right, and that is not yet robust.

**Update, 29 Nov: phantom reps and a minimum excursion.** On the iPhone, standing still with slightly bent knees counted phantom reps with these levels. The fix adds a minimum knee bend each way (30°) to rep counting. Re-run once with it, takes 2 and 4 still count 11 and 11 and keep the same cue result; take 6 now counts 9 (see [Phantom reps and the minimum excursion](#phantom-reps-and-the-minimum-excursion-29-nov)). The sections below are the 28 Nov result as it was run.

**Update, 4 Dec: leg label swaps.** ML Kit sometimes swaps the left and right leg labels on these takes. With the swaps fixed, the rep levels and the threshold below rest on the same figures, but the deepest good tuning rep (75.0°, take 5 rep 5) was a swap artifact: it is 80.6°, and the good-rep range becomes 76.4° to 92.2°. Take 6 still cannot be scored. See [`split-squat-leg-swaps.md`](split-squat-leg-swaps.md). The sections below are unchanged.

**Update, 7 Dec: leg-swap repair built (M14).** The app now repairs those swaps frame by frame. Re-run as a new result in [`o3-split-squat-swap-repair.md`](o3-split-squat-swap-repair.md): takes 2 and 4 give the same counts and cue figures; take 6 counts 11 (10 dips plus the walk to the phone) and still cannot be scored. This document's figures are reproducible from the tag `split-squat-pre-repair`.

## Method

### Recordings

- Six takes of script `split_squat_side_v2`, recorded 28 Nov 2026 from 09:39 to 09:58 UTC in the app's recording mode (D10, section 8.1). iPhone 16 Plus, iOS 27.2.1, front camera, 480×640, side view. Subject: the developer only, left side to the camera, left foot forward (the near knee is the front knee, D15), hands on hips.
- Each take has 11 reps: 5 good, then 3 with the trunk tipped forward (`trunkLean`), then 3 lowered only part way (`partialDepth`). On the mild takes (5 and 6) the faults were smaller.
- Labels come from the script, by position: rep *n* of the app's count is script rep *n*. This only works when the app counts exactly 11 reps. No rep was relabelled or excluded.
- Fixtures: `packages/coach_core/test/fixtures/recorded/split_squat_side_v2_front_developer_20261128T*.json`. The take number, set and fault size were written into each header's notes after recording, from the developer's take log. No frame was changed and no take was trimmed.

| Take | Set | Faults |
| --- | --- | --- |
| 1 (093940Z) | tuning | obvious |
| 2 (094034Z) | held-out | obvious |
| 3 (094115Z) | tuning | obvious |
| 4 (095555Z) | held-out | obvious (re-recorded) |
| 5 (095831Z) | tuning | mild (re-recorded) |
| 6 (095253Z) | held-out | mild |

Take 1 starts with about 23 s of standing before rep 1. Every take ends with the developer walking to the phone.

### Rejected takes (not committed)

Two earlier batches from 28 Nov were rejected before any analysis and are not in the repository:

- **Fault not performed.** In the first batch, the half-depth reps reached about 90° at the knee, about as deep as the good reps, so there was no partial depth to detect. These takes were re-recorded.
- **Phone upside down.** Three takes were recorded with the phone upside down (camera at the bottom). ML Kit returned inverted landmarks (head below the hips), and the rep counter counted 18 and 25 "reps" of 11. The framing check (PP-2) does not catch this. It is in `docs/progress.md`, known issues; the setup text and UAT script say "camera at the top" for now.

### Split, fixed before the data

As for the wall slide, the split was fixed before recording ([`iphone-session-27nov.md`](iphone-session-27nov.md)): odd takes (1, 3, 5) are tuning, even takes (2, 4, 6) are held out. The threshold rule (D33) was agreed on 27 Nov: the highest Youden's J wins, and every rep without the target fault counts as negative, so trunk-lean reps count against the cue. `tool/evaluate.dart` reads each take's set from its notes and refuses the wrong set for `tune` and `evaluate`.

### Tuning, on takes 1, 3 and 5 only

Rep levels and the rule were set from the tuning takes before any held-out figure was produced. The `source` fields in `assets/exercises/split_squat.json` say the same. The settings were recorded with a hash of the exercise file before the held-out run.

1. **Rep levels (FC-6).** The driver is the near-side (front) knee's interior hip–knee–ankle angle. The old levels (top 122, bottom 115) came from the 17 Nov takes. They counted only 9 to 11 of 11 reps here, because many partial-depth reps never went below 115°, so a rep-minimum cue could never fire on them. On the tuning takes, between reps the knee stayed at or above 133.7°, and the shallowest rep (a partial-depth rep) bottomed out at 118.9° (app trace, `tool/rep_trace.dart`). The new levels are **top 129, bottom 125**, which leave margins of 4.7° at the top and 6.1° at the bottom. One bounce after a rep on take 5 dipped to 131.7° between reps; it stays above the top level, so it never starts a rep. All 33 tuning reps count.
2. **Implausible frames (D13).** 8% to 19% of each take's frames fail the side-view plausibility check. Every one of them is before the first rep (turning into position) or after the last (walking to the phone). No rep window on any take has an implausible frame, so every rep's minimum was measured. The exception is take 6's spurious rep 12, which comes from the walk to the phone. The guess that the legs overlapping at the bottom would cause rejections was not borne out.
3. **Threshold.** The rule's per-rep statistic is the rep's lowest near-side knee angle; it fires when that is greater than the threshold. `tool/evaluate.dart tune` chose 110.02 (J 1.00). It was written as **110**, which splits the tuning reps the same way. Good reps bottomed out at 75.0° to 92.2°, trunk-lean reps at 87.3° to 109.2°, and partial-depth reps at 110.9° to 118.9°. The margin is under 1° on each side: a trunk-lean rep at 109.2° (take 1) and a partial-depth rep at 110.9° (take 3).
4. **Cool-down: 4000 ms.** This is about 3.7 of the shortest rep periods on the tuning takes (1.08 s), the same choice as for the wall slide; an enabled rule needs one. Since D34 (merged the same day), rep exercises are cued per rep (a correction, a shorter repeat, then quiet after 3 in a row; D38 removed that limit on 29 Nov), and timed cool-downs apply to holds only (FC-5). A rep rule is checked once per rep, so there is no minimum hold time. Neither affects which reps are flagged, so no figure here changes.

Tuning figures (optimistic by construction, not a result): catch 9/9, cues on good reps 0/15, cues on trunk-lean reps 0/9.

### Against the literature (D21)

With the front thigh parallel to the floor, peak front-knee flexion in a split squat was 95° to 104° in 20 men (3D motion capture). That is about **76° to 85° interior** hip–knee–ankle angle (Song et al., 2023, [L1] in [`../content/external-reference-data.md`](../content/external-reference-data.md)). The developer's good reps (75° to 92° on tuning takes, 81° to 87° on held-out takes) are in or near that range. The threshold of 110° is 25° to 34° shallower than that range, so the cue does not flag reps the literature counts as full depth. **No published numeric definition of "partial depth" was found**: studies define full depth by instruction ("thigh parallel", "front knee at a right angle"). So the threshold itself rests on the developer's data, and the literature is a range check only. It also differs in method: 3D mocap flexion compared with a 2D side-view projection.

### Evaluation, on takes 2, 4 and 6, once

`dart run tool/evaluate.dart evaluate --exercise ../../assets/exercises/split_squat.json --rule partial_depth <takes 2, 4, 6>` was run once, with the threshold read from the shipped JSON. Nothing in the rule or the levels was changed afterwards. A rep counts as "cued" if the rule flagged it when it completed (FC-7).

## Results

### Rep counting (FC-6)

| Take | Set | Counted / scripted | Lowest value between reps | Shallowest rep bottom |
| --- | --- | --- | --- | --- |
| 1 | tuning | 11 / 11 | 133.7 | 118.9 |
| 2 | held-out | 11 / 11 | 147.0 | 116.3 |
| 3 | tuning | 11 / 11 | 148.3 | 112.5 |
| 4 | held-out | 11 / 11 | 140.4 | **124.3** |
| 5 | tuning | 11 / 11 | 144.0 | 118.0 |
| 6 | held-out | **12 / 11** | 122 (not counted) | – |

Degrees, near-side knee interior angle (smoothed, as the app sees it). On held-out take 4, partial-depth rep 10 bottomed out at 124.3°, only 0.7° below the bottom level: it nearly went uncounted.

**Take 6 (held out, mild) counts 12.** The hand count from the trace is 10 clear reps; one more shallow scripted rep may be hidden in the wobbles described below. The take log does not say.

- **Missed:** between good reps 1 and 2 the knee rose only to 122°, below the top level, so the app counted them as one rep.
- **Extra (2):** after the first trunk-lean rep, the knee wobbled between 122° and 143° for about 1.5 s. The app counted two short reps there (bottoms 123.0° and 124.3°). Both were flagged as partial depth.
- **Extra (1):** while the developer walked to the phone, one frame among implausible ones gave a knee angle of 41°, and the next measurable frame was 146°. That counted as rep 12.

The 17 Nov and 26 Oct takes also miscount with the new levels (10, 12 and 10 of 11). On 17 Nov the developer stood at 127.5° to 132° between reps, around the new top level of 129. A user who doesn't straighten up as fully between reps as the developer did on 28 Nov could have reps merged or missed. The top level needs checking on the iPhone and in UAT.

### Phantom reps and the minimum excursion (29 Nov)

**Finding.** In the O2 run on the iPhone ([`o2-timing.md`](o2-timing.md)), standing still in the split stance with slightly bent knees counted reps 0.08–0.58 s apart; one set counted all 10 in under 3 s. None of the tuning takes covered this: in every one the developer stood up to 133.7° or more between reps. The developer then recorded two still takes (28 Nov 16:53:50Z, almost straight, knee median about 149°; 16:55:55Z, a quarter-depth hold, median about 128°, between the two levels). With the levels alone the hold counts **7 reps**. The first is lowering into the hold (161.6° to 106.3°) and rising only part way; the rest are jitter around the hold.

**First attempt, not shipped: a minimum rep duration.** In tuning takes 1, 3 and 5 the quickest rep took 374 ms from leaving the top level to being back at it, and the iPhone phantoms were up to 582 ms apart, so a duration alone could not separate them. The 287 ms value tried was chosen **after the held-out rep durations had been printed**, so it was not blind to them; it was dropped.

**Fix: a minimum excursion each way** (`minExcursion` in the movement data, D12). A rep counts only if the knee bends at least the minimum from the highest angle of the top phase before it to its lowest angle (down), and straightens at least the minimum from there before leaving the top again (up). A rep that has gone down far enough is counted on the first frame at the top that has also come back up far enough. Set from tuning takes 1, 3, 5 and the two still takes only, with `tool/rep_trace.dart` (it lists every cycle through both levels and how far it moved each way):

| Cycles through both levels (levels alone) | Smallest real rep, down / up | Largest phantom, smaller leg |
| --- | --- | --- |
| Tuning takes 1, 3, 5 (33 reps) | 36.1° (take 1, rep 11, down) / 36.2° (take 5, rep 9, up) | – |
| Still, near straight | – | none (0 cycles) |
| Still, quarter-depth hold (7 cycles) | – | 23.1° (lowering into the hold: 28.6° down, 23.1° up); the other six 11.0° or less |

**30°** is the midpoint, rounded: 6.1° below the smallest real rep and 6.9° above the largest phantom. Requiring the up leg as well as the down leg widened the gap: with the down leg alone the largest phantom was 28.6°. With it, tuning takes count 11, 11 and 11 with the same partial-depth flags, and both still takes count 0 (`recorded_still_test.dart`; the hold counts 7 with the shipped levels alone, shown failing). The duration minimum adds nothing on these takes, so it was not kept.

**Cost: later counts.** A rep is now counted when the knee is back up by 30° from its lowest, not when it crosses the top level. On the tuning takes this is the same frame for 21 of 33 reps and 40–169 ms later for the other 12 (mostly the partial-depth reps, which bottom out nearest the top level). The NF-2 speech delay is measured from the frame that completes the rep, so it does not show this; the iPhone check should listen for it.

**Known limitation: form data of a rejected cycle carries over.** A cycle that does not count (too little movement either way) is not a rep for the form rules either, so its frames stay in the window of the next counted rep, as a descent that turns back before the bottom always has. Lowering into a hold at about 106° and then doing a real shallow rep to 115° would give that rep a minimum of 106°, so `partial_depth` would not flag it; a `trunk_lean` firing during a rejected cycle would flag the next real rep. On the recorded takes this changes no flag. Clearing the form state on a rejected cycle is a follow-up.

**Held-out re-run, once, after the value was fixed** (split_squat.json sha256 `88f88ccf04732ca3…`, 2026-11-28T17:00:37Z; the only change since is the wording of one figure in `source`, 11.8 to 11.0, after review):

| Take | Before (levels alone) | With the minimum excursion | Partial-depth cue |
| --- | --- | --- | --- |
| 2 | 11 / 11 | 11 / 11 | unchanged: flags reps 9, 10, 11 |
| 4 | 11 / 11 | 11 / 11 | unchanged: flags reps 9, 10, 11 |
| 6 | 12 / 11 | **9 / 11** | flags reps 6, 7, 8 |

Takes 2 and 4, and so the O3 kappa of 1.00 on them, are unchanged. On take 4, partial-depth rep 10 moved only 32.0° down and 31.6° up, **1.6° above the minimum**: like its 0.7° bottom-level margin, it nearly went uncounted. On take 6 the two wobble reps (13.2° and 9.7° down) no longer count, but neither does one real dip at 10.47 s (29.1° down and 44.7° up; the take can't be matched to the script, so which scripted rep it was is not known), and the walk to the phone (rep 12 before) still counts. Take 6 still can't be scored. These are reported, not tuned away: the held-out takes were not used to choose 30°.

Older takes with 30°: 17 Nov take 2 now counts 11 of 11 (the bounce after rep 1, 9.1° down, no longer counts); 17 Nov take 1 and the 26 Oct front take still count 10; the retired 26 Oct rear take counts 8 (was 9). Wall slide: no phantom reps were seen in the O2 run (reps at least 0.97 s apart), and between reps the arms stayed at or below 0.90 shoulder widths against a top level of 1.05, so no minimum was added (shortest tuning rep 561 ms, take 1 rep 4).

### Partial-depth cue (O3, D26)

Per-rep statistic: the rep's lowest knee angle (degrees). Cued above 110.

| Take | Good reps 1–5 | Trunk-lean reps 6–8 | Partial-depth reps 9–11 |
| --- | --- | --- | --- |
| 2 (obvious) | 81.4, 84.5, 85.4, 86.7, 84.1 | 108.7, 98.1, 98.1 | **116.3, 114.6, 115.7** |
| 4 (obvious) | 82.5, 82.0, 81.4, 85.3, 85.4 | 86.5, 91.2, 90.1 | **113.2, 124.3, 118.1** |

Bold means cued.

| Measure (held-out) | Scored takes (2, 4) | Obvious (2, 4) | Mild (6) |
| --- | --- | --- | --- |
| Partial-depth reps caught (D26 a) | 6/6 (100%, 95% CI 61%–100%) | 6/6 (100%, 61%–100%) | not scored (count 12/11) |
| Cues on good reps (D26 b) | 0/10 (0%, 0%–28%) | 0/10 (0%, 0%–28%) | not scored |
| Cues on trunk-lean reps | 0/6 (0%, 0%–39%) | 0/6 (0%, 0%–39%) | not scored |
| Cues on all reps without the fault (D33) | 0/16 (0%, 0%–19%) | 0/16 (0%, 0%–19%) | not scored |
| Cohen's kappa, all reps | 1.00 (n = 22) | 1.00 (n = 22) | not scored |

Proportion intervals are Wilson 95%. With perfect agreement the large-sample kappa interval has width 0 and means nothing. With 6 positive reps, the lower limit of the catch rate is 61%.

**Reading.** On the obvious takes the cue matched the labels on every rep. The margins were wider than on the tuning takes: the deepest held-out partial-depth rep was 113.2° (3.2° above the threshold), and the shallowest trunk-lean rep was 108.7° (1.3° below it).

**Trunk lean sometimes came with less depth.** On held-out take 2, trunk-lean reps bottomed out at 98° to 109°, against 81° to 87° for its good reps; on take 4 they were 86° to 91°, as deep as good reps. On the tuning takes they ranged from 87.3° to 109.2°. The shallow ones sit just below the threshold. A user who leans and also stops short would be cued to lower further, which is arguably right, but the margin is small. `trunk_lean` itself stays disabled: it cannot be measured from the side view (D26).

**Mild take, descriptive only (not a result).** Take 6 can't be matched to the script. The app did not flag its 5 good-rep dips (79° to 88°) or the next dip (97°, probably the first trunk-lean rep). It flagged the last four dips (112° to 120°, which probably include the three scripted partial-depth reps) and the two wobble reps. Without a reliable count, catch and false-cue rates for mild faults are not reported.

### Frame rate (O2, NF-1)

From fixture timestamps (processed frames), `tool/evaluate.dart fps test/fixtures/recorded/split_squat_side_v2_front_developer_20261128T*.json`:

| Take | Duration (s) | Frames | Mean fps | Lowest second | Longest gap (ms) | With pose | Implausible (D13) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 45.0 | 1080 | 24.0 | 23 | 46 | 100% | 9% |
| 2 | 25.3 | 608 | 24.0 | 24 | 49 | 97% | 11% |
| 3 | 22.3 | 535 | 24.0 | 23 | 48 | 95% | 15% |
| 4 | 22.8 | 548 | 24.0 | 24 | 48 | 100% | 8% |
| 5 | 23.1 | 555 | 24.0 | 24 | 48 | 94% | 19% |
| 6 | 19.5 | 469 | 24.0 | 24 | 46 | 95% | 19% |

The overall mean was 24.0 fps, and the lowest second was 23, which meets NF-1's provisional ≥ 20 fps. The implausible column covers frames with no pose too, and none of them falls inside a scripted rep. These are recording-mode sessions, not coaching sessions. Frames dropped while the detector was busy are not in the files, and cue latency (NF-2) cannot be measured from fixtures.

## Limitations

- **One person, one session.** All 66 reps are the developer, recorded within 20 minutes in one room. Nothing here says how the cue works for other bodies, other cameras or other days.
- **Developer labels (D21).** The labels are the script's, performed by the developer, who also tuned the rule. No physiotherapist or second rater was involved. "Partial depth" means "the developer stopped short on purpose", not a clinical judgement. No published numeric definition exists to check it against.
- **Small n, and only obvious faults scored.** There are 6 positive held-out reps, all obvious. The mild take could not be scored, so nothing is known about mild faults.
- **Minimum excursion from one person.** The 30° minimum comes from the developer's tuning takes and one still session. A user who bends less than 30° and comes back up less than 30° (a shallow rep from a bent stance) is not counted, and a held-out partial rep cleared it by only 1.6°. It needs checking on the iPhone and in UAT.
- **Fragile rep counting.** The top level (129°) is 4.7° below the lowest standing value on the tuning takes. Users who stay a little bent between reps (as on 17 Nov, and between take 6's first two reps) will have reps merged. The bottom level was 0.7° from missing a held-out partial-depth rep. The cue can only be checked on reps that are counted.
- **Small threshold margins on tuning data.** The threshold sits under 1° from a trunk-lean rep and a partial-depth rep on the tuning takes. The held-out margins were 1.3° and 3.2°.
- **Scripted faults in blocks.** The faults came in fixed blocks, always in the same order, and trunk-lean reps were also shallower. In real use, faults would be mixed.
- **Rejected takes.** Two batches were rejected before analysis: the fault was not performed, or the phone was upside down. Both are described under Rejected takes. Neither was scored.
- **Not checked on the device.** All figures come from recorded landmarks run through `coach_core` on the laptop. The new levels and the cue have not been tried live on the iPhone.
