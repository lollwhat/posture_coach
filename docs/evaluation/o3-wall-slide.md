# O3: wall slide uneven-elbow cue, held-out result (28 Nov 2026)

The first D26 result: how well the wall slide's one cue (`uneven_elbow_height`, "Keep both elbows at the same height.") agrees with the developer's own labels on held-out recordings. Rep counting (FC-6) and frame rate (O2, NF-1) on the same takes are reported too.

**Headline (held-out takes 2, 4 and 6, 33 reps):** the app counted 11 of 11 reps on every take. The cue fired on 8 of 9 uneven-elbow reps and on none of the 15 good reps. It also fired on 5 of the 9 half-range reps. Cohen's kappa was 0.60 (95% CI 0.31 to 0.89). This is one person in one session, scored against the developer's own labels (D21).

**Finding: the cue fired on 5 of 9 half-range reps (56%, 95% CI 27%–81%).** That is a false-cue rate on half-range reps, reported as found; the threshold was not changed after it was seen. Three of the five were the first half-range rep, straight after the uneven reps (see Reading).

## Method

### Recordings

- Six takes of script `wall_slide_front_v1`, recorded 28 Nov 2026 from 08:55 to 08:59 UTC in the app's recording mode (D10, section 8.1). iPhone 16 Plus, iOS 27.2.1, front camera, 480×640, front view, about 2 m from a wall. Subject: the developer only.
- Each take has 11 reps: 5 good, then 3 with one elbow kept lower (`unevenElbowHeight`), then 3 sliding only about half way up (`partialRange`). Start position (from the script): upper arms at shoulder height, elbows bent, forearms up the wall.
- Labels come from the script, by position: rep *n* of the app's count is script rep *n*. This only works when the app counts exactly 11 reps (it did on all six takes). No rep was relabelled or excluded.
- Fixtures: `packages/coach_core/test/fixtures/recorded/wall_slide_front_v1_front_developer_20261128T*.json`. The take number, set, fault size and low elbow were written into each header's notes after recording, from the developer's confirmation. No frame was changed. Each take's tail was trimmed with `tool/trim_fixture.dart`, because the developer lowered the arms and walked to the phone to stop recording after the last rep. The cut is 0.2 s before the mean wrist offset first falls below 0 after the last rep; the notes record it.

| Take | Set | Faults | Low elbow (uneven reps) |
| --- | --- | --- | --- |
| 1 (085543Z) | tuning | obvious | right |
| 2 (085619Z) | held-out | obvious | left |
| 3 (085648Z) | tuning | obvious | left |
| 4 (085744Z) | held-out | obvious | left |
| 5 (085812Z) | tuning | mild | right (barely visible) |
| 6 (085843Z) | held-out | mild | left |

The low elbow differs from the session plan's table (which alternated left and right). The table above is what the developer confirmed was done.

### Split, fixed before the data

The session plan ([`iphone-session-27nov.md`](iphone-session-27nov.md)) fixed the split before recording: odd takes (1, 3, 5) are tuning, even takes (2, 4, 6) are held out. The threshold rule (D33) was agreed on 27 Nov, before any take was analysed. The highest Youden's J wins, and every rep without the target fault counts as negative. `tool/evaluate.dart` reads each take's set from its notes and refuses the wrong set for `tune` and `evaluate`.

### Tuning, on takes 1, 3 and 5 only

Rep levels and the rule were set from the tuning takes before any held-out figure was produced. The `source` fields in `assets/exercises/wall_slide.json` say the same.

1. **Rep levels (FC-6).** The driver is the mean wrist height above the shoulders, in shoulder widths. The old levels (top 0.2, bottom 0.3) came from the 26 Oct take, which started with the hands at shoulder height (driver about 0 to 0.5). They counted 0 to 4 of 11 reps on these takes, which start with the forearms up the wall. On the tuning takes the driver stayed at or below 0.90 between reps, and the lowest rep peaked at 1.52 (app trace, `tool/rep_trace.dart`). The new levels are **top 1.05, bottom 1.35**, which leaves margins of 0.15 and 0.17. The higher wrist (gap 0.97 to 1.54) and the lower wrist (0.84 to 1.47) were also checked. Neither separates the phases better than the mean (0.91 to 1.52 in the same check), so no new side selector was added.
2. **Fixed before tuning the threshold:** `minDurationMs` 200 and `coolDownMs` 4000. 200 ms is 5 frames at 25 fps, enough to ignore one-frame spikes (FC-3). It was fixed against the shortest phase above the top level on the tuning takes (0.56 s); with `top` added later, the active window is longer still. 4000 ms is about three and a half of the shortest rep periods (1.12 s), so a persistent fault is not cued every rep (FC-5). The cool-down affects only the spoken cue, not which reps are flagged, so it does not change any figure here.
3. **Active phases.** With the rule active only in descending, bottom and ascending (above the new top level), good and uneven reps overlapped. The best J was 0.11, with uneven reps at 0.05 to 0.28 and good reps at 0.09 to 0.18. The uneven elbow showed mainly in the lower part of the slide, which the new levels now count as `top`. With `top` added to the active phases, the best J was 0.76. This choice was made on tuning takes only.
4. **Threshold.** The tool chose 0.193. It was written as **0.19**, which splits the tuning reps the same way. Good reps peaked at 0.09 to 0.18 (the developer's natural asymmetry), and 8 of 9 uneven reps reached 0.20 to 0.60. The margin is about 0.01 to 0.02 on each side, which is small.

Tuning figures (optimistic by construction, not a result): catch 8/9, cues on good reps 0/15, cues on half-range reps 3/9. All three of those were the first half-range rep, straight after the uneven reps.

### Evaluation, on takes 2, 4 and 6, once

`dart run tool/evaluate.dart evaluate --exercise ../../assets/exercises/wall_slide.json --rule uneven_elbow_height <takes 2, 4, 6>` was run once, with the threshold, minimum duration and active phases read from the shipped JSON. Nothing in the rule was changed afterwards. A rep counts as "cued" if the rule fired at any point in its window: from the previous rep's completion to its own, so firings at the top before a rep count for that rep (FC-7).

## Results

### Rep counting (FC-6)

| Take | Set | Counted / scripted | Highest value between reps | Lowest rep peak |
| --- | --- | --- | --- | --- |
| 1 | tuning | 11 / 11 | 0.88 | 1.52 |
| 2 | held-out | 11 / 11 | 0.89 | 1.72 |
| 3 | tuning | 11 / 11 | 0.90 | 1.63 |
| 4 | held-out | 11 / 11 | 0.99 | 1.56 |
| 5 | tuning | 11 / 11 | 0.71 | 1.52 |
| 6 | held-out | 11 / 11 | 0.80 | 1.62 |

On the held-out takes the app counted 33 of 33 reps. The tightest margin was on take 4: 0.99 against the top level of 1.05, a margin of only 0.06. A user who starts with the forearms slightly lower than the developer could miss reps; this needs checking on the iPhone and in UAT. The 26 Oct take (other start position) counts 0 of 11 with the new levels.

### Uneven-elbow cue (O3, D26)

Per-rep statistic: the highest elbow-height difference held for 200 ms (shoulder widths). It is cued above 0.19.

| Take | Good reps 1–5 | Uneven reps 6–8 | Half-range reps 9–11 |
| --- | --- | --- | --- |
| 2 (obvious) | 0.16, 0.18, 0.15, 0.15, 0.14 | **0.32, 0.96, 0.47** | **0.47, 0.22**, 0.19 |
| 4 (obvious) | 0.13, 0.16, 0.18, 0.17, 0.15 | **0.64, 0.88, 0.45** | **0.53**, 0.17, **0.21** |
| 6 (mild) | 0.10, 0.14, 0.13, 0.10, 0.10 | 0.18, **0.57, 0.48** | **0.49**, 0.15, 0.14 |

Bold means cued. (Take 2 rep 11 is 0.186, below the threshold.)

| Measure (held-out) | All (2, 4, 6) | Obvious (2, 4) | Mild (6) |
| --- | --- | --- | --- |
| Uneven-elbow reps caught (D26 a) | 8/9 (89%, 95% CI 57%–98%) | 6/6 (100%, 61%–100%) | 2/3 (67%, 21%–94%) |
| Cues on good reps (D26 b) | 0/15 (0%, 0%–20%) | 0/10 (0%, 0%–28%) | 0/5 (0%, 0%–43%) |
| Cues on half-range reps | 5/9 (56%, 27%–81%) | 4/6 (67%, 30%–90%) | 1/3 (33%, 6%–79%) |
| Cues on all reps without the fault (D33) | 5/24 (21%, 9%–40%) | 4/16 (25%, 10%–49%) | 1/8 (12%, 2%–47%) |
| Cohen's kappa, all reps | 0.60 (95% CI 0.31 to 0.89, n = 33) | 0.62 (0.28 to 0.96, n = 22) | 0.54 (−0.03 to 1.00, n = 11) |

Proportion intervals are Wilson 95%. The kappa intervals use the large-sample approximation and are rough at this n.

**Reading.** The kappa of 0.60 is in the "moderate" band and meets O3's provisional κ ≥ 0.41, but the lower limit of its interval (0.31) does not. The cue never fired on a good rep. All of its false cues were on half-range reps:

- **Segment change (3 of 5).** On every take, the first half-range rep (rep 9) was cued. Its window starts at the top, straight after the last uneven rep, while the developer was still levelling the elbows. Arguably the elbows really were uneven then, but the script labels the rep as half range.
- **Half range done high (2 of 5).** Take 2 rep 10 (0.22) and take 4 rep 11 (0.21) were just over the threshold. The half-range reps were done high up the wall (see below), where the developer's natural asymmetry is largest.
- **Missed rep.** The one uneven rep missed was the first mild one, take 6 rep 6 (0.18). As on the tuning takes, the first uneven rep of a segment scores lowest, because the fault starts partway through it.

The mild take shows the cue catching 2 of 3 noticeable-but-not-exaggerated uneven reps. With 3 reps, that is too few to say more.

### Half range (`partial_range`): a finding, rule stays disabled

The scripted half-range reps still reached nearly full height. Their rep maximum was 1.68 to 1.82 shoulder widths, against 1.52 to 1.86 on good reps (tuning takes; one 3.15 spike on take 5 excluded). The shortened range showed at the *start* of the slide instead (lowest point 0.65 to 0.90, against 0.02 to 0.70). A rep-maximum rule cannot separate them, so `partial_range` keeps its `TODO(threshold)` and stays disabled. Telling them apart would need a range measure (peak minus start), which is a new rule design and was not tried here.

### Frame rate (O2, NF-1)

From fixture timestamps (processed frames), `tool/evaluate.dart fps test/fixtures/recorded/wall_slide_front_v1_front_developer_20261128T*.json`, on the committed (trimmed) fixtures:

| Take | Duration (s) | Frames | Mean fps | Lowest second | Longest gap (ms) | With pose |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 20.4 | 510 | 24.9 | 24 | 46 | 100% |
| 2 | 19.8 | 494 | 24.9 | 24 | 47 | 100% |
| 3 | 16.9 | 423 | 25.0 | 24 | 48 | 100% |
| 4 | 16.5 | 412 | 25.0 | 24 | 44 | 100% |
| 5 | 16.4 | 409 | 25.0 | 24 | 44 | 100% |
| 6 | 17.2 | 429 | 25.0 | 24 | 43 | 100% |

The untrimmed takes give the same picture (24.9 to 25.0 fps, lowest second 24). The overall mean was 25.0 fps, and the lowest second was 24, which meets NF-1's provisional ≥ 20 fps. These are recording-mode sessions, not coaching sessions. Frames dropped while the detector was busy are not in the files, and cue latency (NF-2) cannot be measured from fixtures.

## Limitations

- **One person, one session.** All 66 reps are the developer, recorded in four minutes in one room, with one set of clothing and lighting. Nothing here says how the cue works for other bodies, other cameras or other days.
- **Developer labels (D21).** The labels are the script's, performed and confirmed by the developer, who also tuned the rule. No physiotherapist or second rater was involved. "Uneven" means "the developer kept one elbow lower on purpose", not a clinical judgement.
- **Small n.** There are 9 positive held-out reps (3 of them mild). The intervals are wide; the lower kappa limit is below 0.41.
- **Scripted faults in blocks.** The faults came in fixed blocks, so the order is the same in every take. The segment-change effect (rep 9) comes from this design and might not appear in real use. It does show that a fault carried over between reps is cued on the next rep.
- **Design choices made on tuning data.** Adding `top` to the active phases was decided after seeing that the original phases failed on the tuning takes. This makes the tuning figures more optimistic, but the held-out figures were produced afterwards, once, with the rule unchanged.
- **Small margins.** The threshold (0.19) sits about 0.01 to 0.02 from the good and uneven reps on the tuning takes. The top rep level was 0.06 from the highest between-rep value on held-out take 4. Both are provisional and need checking on the device.
- **Start and end of a set not evaluated.** The takes go almost straight into rep 1, and the walk to the phone was trimmed off. With `top` active, the rule also runs at the start position and while lowering the arms. On the untrimmed takes the rep count stayed 11 on all six, but 4 of 6 (takes 1, 2, 3, 5) gave a spoken elbow cue in the tail, after the last rep, while the developer walked to the phone. Those firings belong to no rep, so the figures above are unchanged. A live set ends by itself at its prescribed rep count, but a cue while getting into position, or after the last rep before the set ends, is possible and has to be listened for on the iPhone.
- **Not checked on the device.** All figures come from recorded landmarks run through `coach_core` on the laptop. The new levels and the cue have not been tried live on the iPhone.
