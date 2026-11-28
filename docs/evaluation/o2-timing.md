# O2: frame rate and cue latency on the iPhone (NF-1, NF-2)

Objective O2 says coaching runs in real time on a mid-range phone: **≥ 20 fps** (NF-1) and **cue latency ≤ 500 ms** (NF-2). Both targets are *provisional* (requirements section 10). The fixtures already give the processed frame rate of short takes (24–25 fps, 28 Nov), but not dropped frames, long sets or cue latency. This protocol measures all three in the live coaching path.

## What the app logs

Recording builds only (`kTimingLogEnabled = kRecordingMode`, `lib/app/build_flags.dart`) save one JSON timing log per coaching screen, when the screen closes, to `Documents/timing/timing_<exercise>_<UTC time>.json`. That is the Documents folder recording mode uses (D10). A normal build has no timing log path: the writer is compiled out and the guard `test/architecture/timing_log_guard_test.dart` checks this. The log holds counts and times only, never landmarks or images, and nothing is sent anywhere (NF-4).

All times are on one monotonic clock that starts when the coaching screen opens.

| Measure | From | To | Notes |
| --- | --- | --- | --- |
| Cue delay (NF-2) | the camera frame that completed a rep with a form cue (D34: cues are decided when the rep ends), at the moment it reached the app | the speech engine reporting it started speaking | Also reported from the moment the rep engine decided, so the detector's share shows separately |
| Count delay | the same, for a rep without a cue (the spoken rep number) | the same | A count the speaker dropped because a cue was still playing shows as "never started" (by design, D34) |
| Camera start | tapping "I'm set up" (also Retry after camera access was denied, and returning from the background; a return while the camera has not delivered a frame yet, as after the first-use permission prompt, stays part of the same start) | the first camera frame the app receives, and the first frame with a pose | The first camera frame stands in for the first preview frame: the preview is drawn natively, so the app cannot see when it appears |
| Frame rate (NF-1) | each whole second from the first camera frame | | Frames delivered, processed, with a pose, and dropped by the busy flag. Only 10-second windows wholly in the coaching stage (after the framing check) count for min and median |

Limits:

- **The camera's own delay** from the sensor to the app (camera pipeline and platform channel) is not in the cue delay: "frame received" is when the image reached the app.
- **Start reports can be credited to the wrong utterance** if two are asked for within a few milliseconds (the engine has one start callback). The summary counts any delay below zero as "negative" and leaves it out of the statistics; a non-zero count is worth a note.
- **Speech start** is the engine's own start callback (`AVSpeechSynthesizer` on iOS, through `flutter_tts`). Any delay between that callback and sound from the speaker is not measured.
- **The last rep's speech** ("8. Done.", with the cue if there is one) is logged as `lastRep` and counted with the others.
- A log is saved when the screen closes. If the app is killed during a set, that set's log is lost.
- **Profile builds only count.** Debug builds run unoptimised code, so the summary warns when a log isn't from a profile build.

## Before the session

Build and install a recording build (profile mode), as for the fixture sessions:

```bash
cd ~/Desktop/posture_coach && git pull && flutter build ios --profile --dart-define=RECORDING_MODE=true
```

```bash
xcrun devicectl device install app --device 00008140-00023DA81493001C build/ios/iphoneos/Runner.app
```

- Note the phone's battery level and whether it is charging. Charging and a warm phone both affect the frame rate, so don't charge during the run.
- Close other apps. Turn the volume up, so you can hear that cues are spoken.
- Camera at the top of the phone (see the known issue about an upside-down phone).

## The run

Use the normal programme flow (Start on the programme screen, then "I'm set up") for sets 1–6. The prescribed reps end each set by themselves. After each set, tap Done on the summary (on iOS the edge swipe is off on that step). Each set saves its own log.

| # | Exercise | What to do | Why |
| --- | --- | --- | --- |
| 1 | Wall slide | Prescribed reps, all good | Count delay, camera start |
| 2 | Wall slide | Prescribed reps, uneven elbows on about every other rep | Cue delay |
| 3 | Wall slide | Prescribed reps, uneven elbows on the last 3 reps | Cue delay, including the last rep's cue with "Done." |
| 4 | Split squat (left side) | Prescribed reps, all to full depth | Count delay, camera start |
| 5 | Split squat (left side) | Prescribed reps, about half of them partial depth | Cue delay |
| 6 | Split squat (left side) | Prescribed reps, partial depth on the last 3 reps | Cue delay, last-rep cue |
| 7 | Wall slide, long set | Developer tools → Pose spike → Coaching button → "Finish button" → Wall slide. Keep going for about 2 minutes, with some faulty reps, then tap Finish | Frame rate over a long set (the posture spike saw about 29 fps fall to 20 fps as the phone warmed up) |

For the split squat right side, tap Skip. The right side isn't timed, since the camera is off.

Write down anything odd: a cue that was not heard, a count said over a cue, the phone getting warm, an interruption.

## After the session

1. Copy the logs off the phone into a fresh folder:

```bash
xcrun devicectl device copy from --device 00008140-00023DA81493001C --domain-type appDataContainer --domain-identifier com.leechenwei.posturecoach --source Documents/timing --destination ~/Desktop/timing-o2
```

2. Summarise them (from `packages/coach_core`):

```bash
dart run tool/evaluate.dart timing ~/Desktop/timing-o2
```

The output is Markdown. It has a speech-delay table (n, median, 90th percentile and max, for cues and counts, from the frame reaching the app and from the rep decision, plus "never started" and "negative"), the camera start times, and the processed fps for each 10-second window of each set, with the minimum and median over full coaching windows and the frames dropped by the busy flag. Paste it into the results section below.

3. Don't commit the logs to `test/fixtures/`. They are not fixtures. Keep them under `evaluation/o2/` with the session notes if they are needed later.

## How to read the targets

The rule below is a proposal for the developer to confirm before the run, and to record as a decision in `docs/requirements.md` section 0 if accepted. NF-2 itself only says "≤ 500 ms"; using the 90th percentile is looser than "every cue". Once results exist, don't change it.

- **NF-1 frame rate:** met if the lowest full coaching window (10 s) in every set is ≥ 20 fps. The median is reported too.
- **NF-2 cue latency:** met if the 90th percentile of cue delay (from the frame reaching the app) is ≤ 500 ms. The maximum is reported and discussed, not used as the pass mark, because with about 10–15 cues a single slow utterance would decide it.
- **Camera start:** no target in the spec. Report it for the "lag before the camera preview appears" known issue.

## Results

*Not run yet. To be filled in from the developer's iPhone run: date, device and iOS version, battery and charging state, the tool's output, and notes.*
