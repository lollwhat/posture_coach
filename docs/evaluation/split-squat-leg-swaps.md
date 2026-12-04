# Split squat: ML Kit leg label swaps (4 Dec 2026)

Found while closing M5. The split squat demonstration clip picked in #44 (28 Nov take 5 rep 5) had the left and right legs swapping in the stick figure. M5's tracking check (#45) keeps such clips out of the app. This note looks at the wider question: do the same swaps change what live coaching counts and cues on the recorded split squat takes?

Status: **finding only.** Nothing in the coaching pipeline was changed. What to do about it is the developer's decision (see the end).

## Method

- **Takes:** all eight `split_squat_side_v2` fixtures in `packages/coach_core/test/fixtures/recorded/`: 28 Nov takes 1 to 6 (tuning 1, 3, 5; held-out 2, 4, 6; D26) and the two 17 Nov takes. Left side near the camera, left foot forward.
- **Swapped frame:** a raw frame where the left and right ankles, or the left and right knees, are in the opposite left-to-right image order from the take's majority. Only landmarks with likelihood at least 0.5 are used. In a split stance held for the whole take, that order should not change, so a flipped frame is taken to be ML Kit swapping the leg labels. With a **minimum gap**, a pair counts only when the two joints are at least that far apart sideways, in body sizes (near-side shoulder to hip), so jitter of nearly level joints is not read as a swap. The results below use no minimum gap; the [detector check](#detector-check) repeats them with one.
- **Three repaired copies of each take, compared with the original:**
  - **Fixed:** in each swapped frame, the left and right hip, knee, ankle, heel and foot index are swapped back.
  - **Lower legs only:** the same, but the hips are left as they are.
  - **Dropped:** each swapped frame is replaced by a frame with no pose.
- **Each copy is run through** the shipped split squat definition (`assets/exercises/split_squat.json`) with `CoachingSession` (near side left), and through `ruleStatistics` for `partial_depth` (the rep's lowest knee angle). Compared: rep count, rep completion times, flagged reps, each rep's lowest knee angle, and the **lowest standing peak**: the highest knee angle reached between two counted reps, lowest over all gaps in the take. That is the figure the top rep level (129°) was set against (`o3-split-squat.md`).
- **Also counted:** how many swapped frames the session accepts as plausible (they pass the side-view plausibility check), and how many of those fall inside a rep (phase not `top` or `waiting`).
- **Script:** `packages/coach_core/tool/leg_swaps.dart`. From `packages/coach_core`:
  `dart run tool/leg_swaps.dart ../../assets/exercises/split_squat.json left partial_depth [--min-gap <body sizes>] <fixtures...>`

## Results

Rep counts against the script's 11 reps. "Same" means identical rep count, rep times, flags and knee angles.

| Take | Swapped frames | Plausible / in a rep | Original | Fixed | Dropped |
| --- | --- | --- | --- | --- | --- |
| 28 Nov 1 (tuning) | 275 of 1080 | 215 / 0 | 11 reps, flags 9–11 | Count, flags and knee angles same; reps 10 and 11 end 0.04 and 0.13 s earlier | Count and flags same; rep 11 ends 0.04 s later |
| 28 Nov 2 (held-out) | 41 of 608 | 27 / 0 | 11 reps, flags 9–11 | Count and flags same; rep 6 ends 0.05 s earlier | Same |
| 28 Nov 3 (tuning) | 40 of 535 | 17 / 0 | 11 reps, flags 9–11 | Same | Same |
| 28 Nov 4 (held-out) | 103 of 548 | 59 / 0 | 11 reps, flags 9–11 | Same | Same |
| 28 Nov 5 (tuning, mild) | 95 of 555 | 76 / 3 | 11 reps, flags 9–11 | Count and flags same; **rep 5 lowest knee 75.0° → 80.6°**; three rep times move by 0.04 s | Count and flags same; rep 5 lowest knee 80.4° |
| **28 Nov 6 (held-out, mild)** | 136 of 469 | 119 / **47** | **9 counted: 8 dips + the walk to the phone**, flags 6–8 | **11 counted: 10 dips + the walk to the phone**, flags 7–10 | 10 counted: 10 dips, flags 7–10 |
| 17 Nov 073602Z | 7 of 437 | 7 / 1 | 10 reps, flag 8 (110.8°) | Same count and flags (rep 8 110.9°) | 9 reps: rep 8 lost, no flags |
| 17 Nov 075158Z | 98 of 692 | 98 / 3 | 11 reps, no flags | Same | Same |

The "walk to the phone" rep on take 6 ends at 17.79 s of 19.50 s and bottoms out at 41.0°, far deeper than any real rep on these takes (71.7° or more). It is the end-of-take walk already reported in `o3-split-squat.md`, not a scripted rep.

### Rep levels and threshold

With the swaps fixed, the figures behind the top level, the bottom level and the `partial_depth` threshold did not move. Only the deepest good rep did (take 5 rep 5). The 30° minimum excursion was not re-checked (see Limits).

| Figure (tuning takes 1, 3, 5) | Original | Fixed |
| --- | --- | --- |
| Lowest standing peak between reps (top level 129°) | 133.7° (take 1) | 133.7° (take 1); takes 3 and 5 unchanged at 148.3° and 144.0° |
| Shallowest partial-depth rep (bottom level 125°) | 118.9° (take 1 rep 9) | 118.9° |
| Trunk-lean rep closest to the threshold (110°) | 109.2° (take 1 rep 6) | 109.2° |
| Partial-depth rep closest to the threshold | 110.9° (take 3 rep 10) | 110.9° |
| Deepest good rep | 75.0° (take 5 rep 5) | 76.4° (take 1 rep 1) |

The standing peaks on the held-out and 17 Nov takes did not change either, except take 6 (130.2° → 138.3°, because the fixed copy counts different reps).

### Detector check

Repeated with a minimum gap of 0.1 and 0.25 body sizes:

- **Most swaps are large.** Most flagged frames have both the knees and the ankles flipped, and most still count at 0.25 body sizes: take 1 has 275 → 213, take 6 has 136 → 125 (44 still inside a rep).
- **One take was mostly jitter.** On 17 Nov 075158Z, 98 flagged frames drop to 11 at 0.25 body sizes, so most of its "swaps" were knees almost level, not swaps.
- **The fixed copy's counts hold.** At both gaps, the fixed copy of every take gives the same rep count, flags and standing peak as with no gap. Other figures move a little: at 0.25, take 6 rep 10 reads 113.6° instead of 117.8°, and the dropped copy of take 6 counts 11 (the walk to the phone kept) instead of 10.

The detector was not checked by eye against the stick figure; see Limits.

### Hips

The "lower legs only" copy matches "fixed" on every take except take 6, where it counts 13 reps (worse than either). Leaving the hips unswapped makes take 6 worse, so in these frames ML Kit seems to swap the whole leg, hips included.

## What this shows

- **Swaps are common in every take.** On all takes but one, most flagged frames are large swaps, and most pass the side-view plausibility check. Almost all happen while the developer stands still between reps or before the first rep, not mid-rep.
- **The rep levels and the threshold are not swap artifacts.** The top level, the bottom level and the `partial_depth` threshold were set from figures that stay the same with the swaps fixed. The deepest good rep does change (75.0° → 76.4°), which only affects the range quoted in `o3-split-squat.md`. The 30° minimum excursion was not re-checked.
- **Obvious takes (1–4): no change** in rep counts or `partial_depth` flags with the swaps fixed.
- **Take 6 (held-out, mild): the swaps cause part of the miscount, not all of it.** As recorded, the app finds 8 of the take's dips; with the swaps fixed it finds 10. Both still count the walk to the phone, and both are short of the script's 11. So fixing the swaps would not have made take 6 scorable: its count of 11 is a coincidence of one missing rep and one extra one. The flags land on 4 of the 10 dips (7–10), against 3 scripted partial-depth reps; which scripted rep each dip is cannot be told. Take 6's O3 figures stay unscored.
- **Take 5 rep 5:** its lowest knee angle of 75.0° (the "deepest" rep, chosen in #44) was a swap artifact. With the swaps fixed it is 80.6°. M5's tracking check already keeps this rep out of the demonstration.
- **"Dropped" is a cruder repair.** Replacing frames with no pose leaves gaps, and on 17 Nov 073602Z that alone loses rep 8. The "fixed" column is the better guide.

## Limits

- **Detector:** a swap is inferred from the left-to-right order of ankles and knees only. A real change of stance (for example while getting into position) would also count. Those moments fall outside reps on these takes. The flagged frames were not checked by eye against the stick figure; the minimum-gap check above only rules out jitter. A frame with only the knees (or only the ankles) flipped still has all five leg joints swapped back, so the other pair ends up in the wrong order. Every swapped frame inside a rep on take 5 has both pairs flipped, so take 5's figures are not affected.
- **Not checked:** the 30° minimum excursion (set from the smallest real rep on the tuning takes, 36.1° down and 36.2° up) and take 5's 131.7° bounce between reps, with the swaps fixed. Take 5 rep 9, one of the two reps behind 36.2°, changes a little with the fix (118.0° → 118.3° at the bottom).
- **Not checked:** how often swaps happen live on the iPhone with other people. Recordings come from one person (the developer), one phone and one room.
- **Wall slide:** not looked at here. It is a front view, and M5's tracking check found no wall slide swaps in the candidate clips.

## The held-out takes are no longer blind to a swap repair

This note ran the held-out takes (2, 4, 6) through candidate repairs and reported the results. If a repair (option 2 below) is adopted, a re-run of the held-out takes is **not blind** under D26: what the repair does to them was seen before it was chosen. Any new evaluation has to say so. Takes 2 and 4 did not change with any repair, so this matters mainly for take 6.

## Implications and options (developer to decide)

- **Live coaching:** the side-view plausibility check does not catch these swaps. Where they fall mid-rep, as on take 6, reps can be missed or the depth reading changed. On the obvious takes they did not change any count or cue, and they did not shift the rep levels or the threshold.
- **Options:**
  1. **Record only.** State it as a limitation in the report, next to the take 6 result.
  2. **Repair swaps in the adapter or `coach_core`** before smoothing, for example by keeping the leg order fixed at setup in a side view. This relies on the stance the app already asks for (left side near, left foot forward, D29), and should swap the hips with the legs (see [Hips](#hips)).
  3. **Reject frames whose leg order flips** in the plausibility check (they become not measurable). The "dropped" copy is close to this, and it lost a real rep on 17 Nov 073602Z. On take 1 it would remove a quarter of the frames.
- **Options 2 and 3 change the coaching pipeline** after the held-out takes were scored once (D26). Either one would need the split squat rep counts and cue figures re-run and reported as a new evaluation, not as a correction of the old one, and with the caveat above.
