# Analysing recorded takes (O1, O2, O3)

`packages/coach_core/tool/evaluate.dart` turns the takes from the iPhone session ([`iphone-session-27nov.md`](iphone-session-27nov.md)) into the numbers for the report. It is pure Dart, runs on the laptop, and prints Markdown tables. Run every command from `packages/coach_core`.

## Before you look at any take: fixed rules

**Status:** the threshold rule was agreed on 27 Nov as D33, before any new take was analysed. Don't change it after running `tune`.

- **Split (D26).** A take's set comes from its notes: `tuning` or `held-out`. `tune` refuses held-out takes, and `evaluate` refuses tuning takes.
- **Which reps count as negative (D33).** A rep is *positive* if its script (or relabel) gives it the cue's fault. Every other rep counts as negative, whether it is ordinary or has the other fault (the stricter option). The output still reports ordinary and other-fault reps separately.
- **Choosing the threshold (D33).** The tool tries every threshold that splits the tuning reps differently. It takes the one with the highest Youden's J (catch rate minus the share of negative reps flagged). On a tie it takes the one that flags fewer negative reps. If the best J is 0 or less, it prints a warning.
- **Miscounted takes.** If the app counted a different number of reps from the script, its reps can't be matched by position. That take is listed and left out, not guessed at, and the miscount is reported as a rep-counting result. A take with the right count but one rep missed and another double-counted would still be mismatched; check the rep statistics if a take looks odd.
- **Frame rules** (wall slide `uneven_elbow_height`) also need a minimum hold time. It is a form-rule setting (FC-3), so it needs a source or a stated reason before tuning, like the threshold. Give it to `tune` with `--min-duration-ms`, or set `minDurationMs` in the exercise JSON.

## Reps that went wrong

Don't delete takes. If the notes say a rep went wrong, put a sidecar next to the fixture with the same name and `.relabel.json` on the end:

```json
{"reason": "lost count at rep 7", "exclude": [7], "relabel": {"9": null}}
```

`exclude` drops a rep from the figures. `relabel` gives it a different label: a fault name, or `null` for an ordinary rep. Rep numbers are script positions starting at 1, and the reason is required.

## O3: one cue per exercise (D26)

Tune on the tuning takes:

```bash
dart run tool/evaluate.dart tune --exercise ../../assets/exercises/wall_slide.json --rule uneven_elbow_height --min-duration-ms <MS> test/fixtures/recorded/
```

Replace `<MS>` with the minimum hold time agreed before tuning.

Then write the chosen threshold, the minimum hold time and a cool-down into the rule in the exercise JSON, with the take names as its `source`. Commit that before running the held-out takes. `evaluate` reads those values from the JSON and refuses `--threshold` or `--min-duration-ms`. That way it can't be used to try thresholds on held-out takes, and the setting evaluated is the one that ships:

```bash
dart run tool/evaluate.dart evaluate --exercise ../../assets/exercises/wall_slide.json --rule uneven_elbow_height test/fixtures/recorded/
```

The output gives:
- the share of labelled deviations caught;
- the share of ordinary reps cued, and separately the share of reps with the other fault cued;
- Cohen's kappa with a 95% interval, plus any label corrections and their reasons.

Proportions use Wilson intervals. The kappa interval is the large-sample approximation and is rough with 33 held-out reps; with perfect agreement its width is 0 and means nothing.

For split squat use `--exercise ../../assets/exercises/split_squat.json --rule partial_depth`. It is a per-rep rule, so it doesn't need a minimum hold time. A misspelt `--fault` or relabel label is refused.

`--any-take` accepts takes marked neither tuning nor held-out, and prints a "dry run" banner. Use it only to try the tool on old takes.

## O1: knee angle against the photos

List the still periods in the O1 recording and match them to the photos by time:

```bash
dart run tool/evaluate.dart holds --exercise ../../assets/exercises/split_squat.json ../../evaluation/o1/
```

Then compare. Give the hand-measured angles in pose order, and pass the matching hold numbers if there are extra holds:

```bash
dart run tool/evaluate.dart angles --exercise ../../assets/exercises/split_squat.json --reference <ANGLES> --use-holds <HOLDS> ../../evaluation/o1/
```

`<ANGLES>` is your 10 hand-measured angles, comma-separated, in pose order. `<HOLDS>` is the matching hold numbers from `holds`, comma-separated.

The output gives the mean absolute error against the provisional ≤ 10° target, the largest error, the bias, and Bland–Altman 95% limits of agreement. A hold is a stretch of at least 2 s within 4°. Those are settings for finding still periods, not form thresholds; change them with `--min-hold-ms` and `--max-range`.

## O2: frame rate

```bash
dart run tool/evaluate.dart fps test/fixtures/recorded/
```

For each take it gives the mean fps, the lowest whole second, the longest gap between frames, and the share of frames with a pose. Frames dropped while the detector was busy are not in the files. Cue latency (NF-2) can't be measured from fixtures.

For dropped frames, long sets, camera start and cue latency, use the timing logs from a recording build instead: `dart run tool/evaluate.dart timing <logs...>`. The protocol is in [`o2-timing.md`](o2-timing.md).

## How the tool is checked

- `test/evaluation/rule_statistic_equivalence_test.dart` runs the app's own `CoachingSession` with each candidate threshold written into the exercise data, on every committed recording. It checks that the tool's per-rep prediction matches the app's flags. It covers both comparison directions, per-rep and frame rules, and minimum durations of 0 to 800 ms.
- The other tests check the counting, intervals, kappa, hold finding and frame rate against hand-worked values.

## Screening candidate measurements for a fault

`tool/screen_candidates.dart screen` tries several candidate per-rep measurements for one fault on **tuning takes only** (it refuses held-out takes). Each candidate is a form rule written in a candidates file (for the wall slide half range: `tool/wall_slide_range_candidates.json`), with its comparison fixed before the takes are screened. For each candidate it prints the value's range for ordinary reps and for each scripted fault, and the threshold, J, catch and flagged negatives that D33 would choose. A candidate that separates still has to be written into the exercise JSON with its source and evaluated once with `evaluate`. `spoken` lists, rep by rep, the rules that flagged and the cue the app speaks with an exercise file as written (D34). First use and results: [`o3-wall-slide-partial-range.md`](o3-wall-slide-partial-range.md).
