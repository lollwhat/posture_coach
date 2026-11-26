# Posture check repeatability spike: protocol and results

Gate for D31 (`docs/requirements.md` section 0). Question: is the side-view posture measurement repeatable enough that a change between two weekly checks could be real, rather than noise?

Status: protocol ready, **not run yet**. Branch: `spike/posture-repeatability`.

## What is measured

The developer screen **Posture check spike** (Developer tools, debug or recording builds only) takes a 3-second capture and keeps, per capture, the median of the per-frame values:

- **Head angle** (degrees): the near shoulder → near ear line above the horizontal, on the side the person faces. 90 means the ear is directly above the shoulder; smaller means the ear is further forward. It stands in for the craniovertebral angle, which photo studies measure from C7 and the tragus. ML Kit has neither, so this is a proxy.
- **Shoulder ahead of hip** (torso lengths): how far the near shoulder sits ahead of the near hip, horizontally.

Both are 2D, in image pixels, after the pipeline's time-based EMA. Upper-back curve is not measured: ML Kit has no spine points.

Across captures, the screen reports n, mean, SD, range and **MDC95 = 1.96 × √2 × SD** (Weir, 2005). This is the smallest change between two checks that is unlikely to be noise. Nothing is stored. The report is copied to the clipboard by hand (NF-4).

## Protocol

Equipment: the iPhone, a shelf or stack of books at about chest height, a piece of tape for the floor.

1. Run a debug build: `flutter run` with the iPhone connected. A profile or recording build also works.
2. Developer tools → **Posture check spike**. Choose **Left side near** (or right; keep it the same all session).
3. Put the phone upright on the shelf, in portrait, front camera facing the room, about 2.5 m from where you will stand. Mark your standing spot with tape.
4. **Condition A: phone left in place.** Select **Phone left in place**. Ten times:
   1. Tap **Measure**, walk to the tape, stand side-on with the chosen side towards the phone, relaxed, the way you normally stand. Look straight ahead.
   2. Stay still through "Hold still" until you hear "Done. Head angle …".
   3. Walk away (out of the picture, a few steps), then come back for the next trial. The point is to re-take your stance each time.
5. **Condition B: phone re-placed.** Select **Phone re-placed**. Ten times: pick the phone up, put it back on the shelf roughly where it was (no special care), then do steps 4.1 to 4.3.
6. Tap **Copy report** and paste it into the results section below. If a trial was clearly a mistake (you were not side-on, someone walked in), tap **Delete last trial** straight away and redo it. Note any deletions.

Same clothing for the whole session (a fitted T-shirt; a hood or loose collar moves the shoulder landmark). Same light. One session of about 30 minutes.

Optional, if there is time: repeat condition A on a second day to see day-to-day variation, which is what a weekly check really faces.

## Decision rule

Fixed on 26 Nov 2026, before any data was collected.

**Reference change: 3.38°.** This is the pooled mean difference in craniovertebral angle (CVA) between exercise and control groups, 95% CI 2.10° to 4.65° (Xing et al., 2026). It is the size of change a corrective exercise programme produces, so a check that cannot detect 3.38° cannot show whether the exercises are working.

| Source | What it gives | Notes |
| --- | --- | --- |
| Xing, Wang, Zhao and Xu (2026), *Therapeutic exercise for forward head posture in neck pain patients: a systematic review and meta-analysis*, J Pain Res 19, doi:10.2147/JPR.S614524 | CVA +3.38° (95% CI 2.10 to 4.65) vs control; 8 RCTs, 420 participants | Adults with neck pain and forward head posture; programmes of 3 to 8 weeks, 3 to 5 sessions a week; I² = 74.6%; certainty "low to moderate" |
| Sheikhhoseini, Shahrbanian, Sayyadi and O'Sullivan (2018), J Manipulative Physiol Ther 41(6):530–539, doi:10.1016/j.jmpt.2018.02.002 | Supports a CVA effect (pooled odds ratio 6.7, 95% CI 2.53 to 17.9; 7 RCTs, 627 participants) | Reported as an odds ratio, not degrees, so it cannot be the reference value |
| Gallego-Izquierdo et al. (2020), *Psychometric properties of a mobile application to measure the craniovertebral angle*, Int J Environ Res Public Health 17(18):6521, doi:10.3390/ijerph17186521 | Benchmark noise of the established method: MDC 4.5° to 5.9° (SEM 1.6° to 2.1°) for hand-marked photos and a phone app, markers on the tragus and C7, re-measured one week apart | 44 adults, mean age 23; MDC = 1.96 × √2 × SEM (4.96 = 1.96 × √2 × 1.79) |

**Decision.**
- **Pass:** MDC95 of a weekly check ≤ 3.38°. The check can then track change over weeks.
- **Partial:** MDC95 above 3.38° but ≤ 5.9°, the worst MDC of the established photo method. The check is no noisier than hand-marked photos, but it cannot show an exercise-sized change. It ships as an awareness snapshot (your side profile, today), with no trend claim.
- **Fail:** above 5.9°. v1 ships coaching only, and this spike is reported as a finding.

**A weekly check can average several captures.** Re-taking your stance is independent noise and shrinks with averaging; the phone's placement is one offset per session and does not. With SD_A from condition A and SD_B from condition B, a check that averages k captures at one phone placement has roughly

SD_check² ≈ (SD_B² − SD_A²) + SD_A² / k, and MDC95_check = 1.96 × √2 × SD_check.

Report MDC95 for k = 1 and k = 3, and the k needed to pass. If the placement term alone is above the pass mark, averaging cannot help; a phone-level check from the motion sensor could, but it needs a new dependency and a change to the NF-4 allow-list.

**Caveats on the comparison.**
- The head angle is a proxy. It uses the ear landmark and the shoulder joint centre, not the tragus and C7, so its degrees are not CVA degrees. A change in head position should move both by a similar amount, but that is an assumption until the agreement check (below) is done.
- The reference effect comes from adults with neck pain, and the review rates its certainty low to moderate, with high heterogeneity. It is the best published figure in degrees, not a precise one.

If it fails: v1 ships coaching only, and this spike is reported as a finding. Condition A against B shows whether the phone's placement is the main cause.

## Known limitations

- One person, one session: it measures this person's repeatability, not anyone else's.
- The value is a proxy and is not compared with a hand-measured photo angle here. That agreement check (a sticker on C7, the angle marked by hand on the same photos) is a separate step if the check goes ahead.
- Standing "naturally" when you know you are being measured is itself a source of variation; the protocol cannot remove it.

## Results

Not run yet.
