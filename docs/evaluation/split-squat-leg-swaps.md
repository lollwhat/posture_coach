# Split squat: ML Kit leg label swaps (4 Dec 2026)

Found while closing M5. The split squat demonstration clip picked in #44 (28 Nov take 5 rep 5) had the left and right legs swapping in the stick figure. M5's tracking check (#45) keeps such clips out of the app. This note looks at the wider question: do the same swaps change what live coaching counts and cues on the recorded split squat takes?

Status: **finding only.** Nothing in the coaching pipeline was changed. What to do about it is the developer's decision (see the end).

## Method

- **Takes:** all eight `split_squat_side_v2` fixtures in `packages/coach_core/test/fixtures/recorded/`: 28 Nov takes 1 to 6 (tuning 1, 3, 5; held-out 2, 4, 6; D26) and the two 17 Nov takes. Left side near the camera, left foot forward.
- **Swapped frame:** a raw frame where the left and right ankles, or the left and right knees, are in the opposite left-to-right image order from the take's majority. Only landmarks with likelihood at least 0.5 are used. In a split stance held for the whole take, that order should not change, so a flipped frame is taken to be ML Kit swapping the leg labels.
- **Two repaired copies of each take, compared with the original:**
  - **Fixed:** in each swapped frame, the left and right hip, knee, ankle, heel and foot index are swapped back.
  - **Dropped:** each swapped frame is replaced by a frame with no pose.
- **Each copy is run through** the shipped split squat definition (`assets/exercises/split_squat.json`) with `CoachingSession` (near side left), and through `ruleStatistics` for `partial_depth` (the rep's lowest knee angle). Compared: rep count, rep completion times, flagged reps, and each rep's lowest knee angle.
- **Also counted:** how many swapped frames the session accepts as plausible (they pass the side-view plausibility check), and how many of those fall inside a rep (phase not `top` or `waiting`).
- **Script:** a scratch Dart script against `coach_core` (not committed). The steps above are enough to rebuild it.

## Results

Rep counts against the script's 11 reps. "Same" means identical rep count, rep times, flags and knee angles.

| Take | Swapped frames | Plausible / in a rep | Original | Fixed | Dropped |
| --- | --- | --- | --- | --- | --- |
| 28 Nov 1 (tuning) | 275 of 1080 | 215 / 0 | 11 reps, flags 9–11 | Count and flags same; reps 10 and 11 end 0.04 and 0.13 s earlier | Count and flags same; rep 11 ends 0.04 s later |
| 28 Nov 2 (held-out) | 41 of 608 | 27 / 0 | 11 reps, flags 9–11 | Count and flags same; rep 6 ends 0.05 s earlier | Same |
| 28 Nov 3 (tuning) | 40 of 535 | 17 / 0 | 11 reps, flags 9–11 | Same | Same |
| 28 Nov 4 (held-out) | 103 of 548 | 59 / 0 | 11 reps, flags 9–11 | Same | Same |
| 28 Nov 5 (tuning, mild) | 95 of 555 | 76 / 3 | 11 reps, flags 9–11 | Count and flags same; **rep 5 lowest knee 75.0° → 80.6°**; two rep times move by 0.04–0.05 s | Count and flags same; rep 5 lowest knee 80.4° |
| **28 Nov 6 (held-out, mild)** | 136 of 469 | 119 / **47** | **9 reps**, flags 6–8 | **11 reps**, flags 7–10 | 10 reps, flags 7–10 |
| 17 Nov 073602Z | 7 of 437 | 7 / 1 | 10 reps, flag 8 (110.8°) | Same count and flags (rep 8 110.9°) | 9 reps: rep 8 lost, no flags |
| 17 Nov 075158Z | 98 of 692 | 98 / 3 | 11 reps, no flags | Same | Same |

What this shows:

- **Swaps are common in every take.** Between 7 and 275 frames per take are swapped, and most of them pass the side-view plausibility check. Almost all happen while the developer stands still between reps or before the first rep, not mid-rep.
- **Obvious takes (1–4): no change** in rep counts or `partial_depth` flags with the swaps fixed. These are the takes the rep levels and the cue threshold were tuned on (1, 3) and the obvious takes they were judged on (2, 4), as reported in `o3-split-squat.md`.
- **Take 6 (held-out, mild): the swaps seem to cause most of the known miscount.** It counts 9 of 11 as recorded and 11 of 11 with the swaps fixed. 47 swapped frames fall inside reps. With the swaps fixed the flags land on reps 7–10, not the scripted partial-depth reps 9–11. So how counted reps line up with the script on this take is still unclear, and its O3 figures are not re-scored here.
- **Take 5 rep 5:** its lowest knee angle of 75.0° (the "deepest" rep, chosen in #44) was a swap artifact. With the swaps fixed it is 80.6°. M5's tracking check already keeps this rep out of the demonstration.
- **"Dropped" is a cruder repair.** Replacing frames with no pose leaves gaps, and on 17 Nov 073602Z that alone loses rep 8. The "fixed" column is the better guide.

## Limits

- **Detector:** a swap is inferred from the left-to-right order of ankles and knees only. A real change of stance (for example while getting into position) would also count. Those moments fall outside reps on these takes.
- **"Fixed" swaps hips too.** If ML Kit only swaps the lower legs in some frames, those frames' hips are now wrong. The near-side knee angle uses the hip, so the fixed figures carry that uncertainty.
- **Not checked:** whether the swaps shifted the split squat rep levels (top 129°, bottom 125°, from tuning takes 1, 3 and 5). Their margins are tight (`docs/progress.md`).
- **Not checked:** take 6's O3 figures re-scored with the swaps fixed.
- **Not checked:** how often swaps happen live on the iPhone with other people. Recordings come from one person (the developer), one phone and one room.
- **Wall slide:** not looked at here. It is a front view, and M5's tracking check found no wall slide swaps in the candidate clips.

## Implications and options (developer to decide)

- **Live coaching:** the side-view plausibility check does not catch these swaps. Where they fall mid-rep, as on take 6, reps can be missed or the depth reading changed. On the obvious takes they did not change any count or cue.
- **Options:**
  1. **Record only.** State it as a limitation in the report, next to the take 6 result.
  2. **Repair swaps in the adapter or `coach_core`** before smoothing, for example by keeping the leg order fixed at setup in a side view.
  3. **Reject frames whose leg order flips** in the plausibility check (they become not measurable).
- **Options 2 and 3 change the coaching pipeline** after the held-out takes were scored once (D26). Either one would need the split squat rep counts and cue figures re-run and reported as a new evaluation, not as a correction of the old one.
