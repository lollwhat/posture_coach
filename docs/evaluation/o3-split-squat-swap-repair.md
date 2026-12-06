# O3 and FC-6: split squat with the leg-swap repair (7 Dec 2026)

A new result, not a correction of [`o3-split-squat.md`](o3-split-squat.md) (D26). Since M14, `CoachingSession` repairs ML Kit left/right leg label swaps in split stances before the plausibility check and the smoother (`repairLegSwap` in `packages/coach_core/lib/coaching/leg_swap_repair.dart`, the "stance" rule of [`split-squat-leg-swaps.md`](split-squat-leg-swaps.md)). This document re-runs the split squat rep counts (FC-6) and the `partial_depth` cue (O3) with the repair. The 28 Nov figures stay as they were. They come from the code at tag `split-squat-pre-repair`.

**Headline.**
- **Held-out takes 2 and 4: no change.** The app counts 11 of 11 on each, and the cue result is identical to the 28 Nov result digit for digit: 6/6 partial-depth reps caught, 0/10 cues on good reps, 0/6 on trunk-lean reps, kappa 1.00 (n = 22).
- **Held-out take 6 is still not scored.** It now counts 11: 10 real dips plus the walk to the phone. That matches the script's 11 by coincidence.
- **The repair is not blind.** The rule was chosen after its effect on the held-out takes had been seen (`split-squat-leg-swaps.md`, "The held-out takes are no longer blind to a swap repair"). Takes 2 and 4 did not change under any repair tried, so this caveat matters mainly for take 6.

Settings unchanged: rep levels 129 and 125, minimum excursion 30° (developer's decision, 4 Dec), `partial_depth` threshold 110. Nothing was re-tuned.

## Method

- **Code:** branch `m14-leg-swap-repair`; the shipped `assets/exercises/split_squat.json`. Its values are unchanged; only the `source` wording was updated.
- **Takes:** the six 28 Nov takes (tuning 1, 3, 5; held-out 2, 4, 6), the two 17 Nov takes, the two 28 Nov still takes, and the two 26 Oct `split_squat_side_v1` takes (wrong foot forward, see below). Near side left for v2, right for v1, as in `coaching_session_test.dart`.
- **Before and after:**
  - "Before" is the same command run on a checkout of `split-squat-pre-repair`.
  - Rep counts, times, flags and knee angles come from `tool/leg_swaps.dart`. Its "original" copy now runs through the repairing session.
  - O3 comes from `tool/evaluate.dart evaluate --exercise ../../assets/exercises/split_squat.json --rule partial_depth --near-side left <takes 2, 4>`.
  - Framing pauses come from replaying each take through `LiveCoach` with default settings (a scratch script, not committed).
- **Check against the prototype:** with the repair, every v2 take and both still takes give exactly the "stance" copy of `tool/leg_swaps.dart` at the tag. That covers rep count, every rep time, flags, every per-rep knee angle and the lowest standing peak (10 of 10 takes identical).

## Rep counting (FC-6)

`CoachingSession` alone, as the regression tests run it.

| Take | Set | Before | With the repair | What changed |
| --- | --- | --- | --- | --- |
| 28 Nov 1 | tuning | 11 / 11, flags 9–11 | 11 / 11, flags 9–11 | Rep times up to 0.13 s earlier (reps 10, 11); angles same |
| 28 Nov 2 | held-out | 11 / 11, flags 9–11 | 11 / 11, flags 9–11 | One rep time 0.05 s; angles same |
| 28 Nov 3 | tuning | 11 / 11, flags 9–11 | 11 / 11, flags 9–11 | Nothing |
| 28 Nov 4 | held-out | 11 / 11, flags 9–11 | 11 / 11, flags 9–11 | Nothing |
| 28 Nov 5 | tuning | 11 / 11, flags 9–11 | 11 / 11, flags 9–11 | Rep 5 lowest knee 75.0° → 80.6°; reps 9 and 10 by 0.3° and 0.1°; times up to 0.04 s |
| 28 Nov 6 | held-out | 9 (not alignable) | **11 (not alignable)** | See below |
| 17 Nov 073602Z | – | 10 / 11, flag 8 | 10 / 11, flag 8 | Rep 8 110.8° → 110.9° |
| 17 Nov 075158Z | – | 11 / 11 | 11 / 11 | Nothing |
| Still, near straight | – | 0 | 0 | – |
| Still, quarter-depth hold | – | 0 | 0 | – |

On the tuning takes the lowest standing peak between reps is unchanged (133.7°, take 1), and so is the shallowest partial-depth rep (118.9°). The figures behind the rep levels and the threshold are therefore unchanged too, as the swap note found.

### Take 6 (held out, mild): not alignable, not scored

| | Reps (time: lowest knee angle) | Flags |
| --- | --- | --- |
| Before | 1 3.67 s: 79.4 · 2 4.75: 84.3 · 3 5.84: 83.4 · 4 7.04: 87.8 · 5 8.38: 97.3 · 6 12.67: 112.2 · 7 13.67: 119.5 · 8 14.59: 113.5 · 9 17.79: 41.0 | 6, 7, 8 |
| With the repair | 1 2.38 s: 87.7 · 2 3.50: 87.1 · 3 4.63: 84.3 · 4 5.84: 83.8 · 5 6.96: 87.9 · 6 9.42: 104.9 · 7 10.59: 114.1 · 8 12.59: 119.5 · 9 13.50: 121.2 · 10 14.54: 117.8 · 11 17.79: 41.0 | 7, 8, 9, 10 |

What happened, checked against these rep times and knee angles:
- **Reps 1 to 10 are the 10 clear dips** of the trace (hand count 10). Before the repair the swaps hid 2 of them (8 found), as the swap note reported. Among the dips now found is the one at 10.47 s (rep 7, 10.59 s), which the 29 Nov re-run had listed as missed. Most rep times move too: before the repair, swapped frames inside reps changed the knee trace. So the 8 old reps can't be paired one to one with the new 10.
- **Rep 11 is the walk to the phone:** one 41° frame among implausible ones at 17.79 s, as before.
- **Between good reps 1 and 2 of the script the knee rose only to 122°,** so those two scripted reps are still one dip. Which scripted rep each dip is cannot be told.

So the count of 11 is one merged pair plus one extra, not 11 scripted reps. It is reported as not alignable, as D33 requires, and no catch or false-cue rate is given. Descriptively, the flags land on the last four real dips (114° to 121°), against 3 scripted partial-depth reps. The regression tests keep it as a known miscount, asserted at 11 (`coaching_session_test.dart`, `recorded_split_squat_28nov_test.dart`).

### Wrong foot forward: the two 26 Oct v1 takes

These are the only recordings of a wrong-foot stance. Right side near the camera, **left** (far) foot forward, a setup retired under D15. The repair assumes the near foot leads (`leadingFoot: near`), so it relabels the legs in **492 of 515** frames of the front-camera take and 353 of 432 of the rear-camera take.

| Take | Before | With the repair |
| --- | --- | --- |
| v1 front camera | 10 / 11, no flags | 9 / 11, flag on rep 8 (111.7°) |
| v1 rear camera (D14, not used) | 8 / 11, flag on rep 7 | 5 / 11, no flags |

With the legs relabelled, the "near" knee the driver measures is the other leg's. The front-camera take still counts most reps, at different depths (rep 6 goes from 91.3° to 69.4°), and gains a `partial_depth` cue. No figures are given for a user who stands this way. The setup tells the user to put the near foot forward. A wrong-foot stance is listed for the iPhone check.

## Partial-depth cue (O3, held-out takes 2 and 4)

Identical to the 28 Nov result. Per-rep statistics, flags and every measure match digit for digit (`diff` of the tool's output before and after: no difference).

| Measure (held-out, takes 2 and 4) | Result |
| --- | --- |
| Partial-depth reps caught (D26 a) | 6/6 (100%, 95% CI 61%–100%) |
| Cues on good reps (D26 b) | 0/10 (0%, 0%–28%) |
| Cues on trunk-lean reps | 0/6 (0%, 0%–39%) |
| Cohen's kappa, all reps | 1.00 (n = 22) |

Wilson 95% intervals. With perfect agreement the kappa interval has width 0 and means nothing. Single person (developer), developer's own labels (D21).

## Framing (live coach)

The repair runs once in `LiveCoach.addFrame`, and the framing check and the session both see the repaired frame. Replaying each take through `LiveCoach`:

- **Pauses and start times are unchanged on every v2 take** and both still takes. The one exception is take 1, where coaching starts at 4.50 s instead of 4.37 s.
- **More frames fail the side-view check.** The repair swaps the hips, which the depth check reads:

| Take | Wrong-side frames, before → with the repair |
| --- | --- |
| 1 | 90 → 124 |
| 4 | 46 → 53 |
| 5 | 19 → 21 |
| 6 | 16 → 29 |

  None of these changes a pause or a count. On take 5 the first frame becomes implausible, as the swap note predicted; it falls before coaching starts.
- **Take 6 under `LiveCoach` counts 10, not 11** (8 before the repair). Coaching pauses at 16.50 s, before the walk to the phone.
- **v1 rear take:** 21 → 51 wrong-side frames, counts 8 → 5.

## Frame rate (O2, NF-1)

Unaffected. Per frame the repair adds a few comparisons and, on a swapped frame, one copy of a 33-entry map. The O2 figures in [`o2-timing.md`](o2-timing.md) stand, and no re-run is needed.

## Demonstration clip (M5)

- **The split squat clip is still 28 Nov take 1 rep 1, the top-ranked candidate.** Regenerated with the repair (developer's choice, 7 Dec), it has the same 52 frames. 28 points in its first 6 frames move by at most 0.2 px, because the smoother's history before the rep now sees repaired frames.
- **Take 5's tracking glitches are gone.** With the repair its 5 normal reps pass the tracking check, with a fastest move of 4.1 to 9.0 body sizes per second (18.5 before). That is still above the 4.6 of real movement seen in M5: some jitter is left that the rule does not catch.
- **The tracking-check tests keep their real failing case.** They now run take 5 through the split squat with no leading foot, so with the repair off (developer's choice, 7 Dec).

## Limitations

- **Not blind** (see the headline). Takes 2 and 4 are unaffected; take 6 is unscored either way.
- **One person, one phone, one room.** Swaps with other people and rooms are unknown.
- **The rule decides from signs alone,** with no minimum foot length or ankle gap: `TODO(threshold): source needed` in `leg_swap_repair.dart`. Feet close together (stepping into position) and toes hidden or out of frame were not recorded.
- **The rule's in-rep evidence comes mainly from take 6** (47 in-rep swaps). The other takes have 3 or fewer.
- **The repair can make a frame fail the side-view check** (more wrong-side frames on takes 1, 4, 5 and 6, see Framing). The repair swaps the hips, and on those frames the hips' depth then disagrees with the shoulders'. No pause or count changed on the recordings.
- **What is pinned by tests:** the `CoachingSession` figures (counts, flags, take 5 rep 5, take 6 at 11), and the framing check seeing the repaired frame (take 5's first frame). The `LiveCoach` replay figures (start and pause times, wrong-side counts, take 6 counting 10) and the v1 wrong-foot counts come from tool runs; the v1 counts appear in tests only as skip reasons.
- **The live overlay draws the frame as detected,** not the repaired one (the platform adapter is unchanged, as the spec says). On a swapped frame the skeleton's legs may swap while counting uses the repaired legs: something to watch on the iPhone.
- **Not checked on the iPhone** until the developer reports the M14 device check.
