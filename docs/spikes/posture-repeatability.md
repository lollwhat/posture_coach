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

The check goes ahead (D31) only if MDC95 for the head angle, in condition B, is smaller than the change a published posture-exercise study reports for its exercise group. That reference value is not chosen yet: `TODO(threshold): source needed`. Pick it before reading these results, so the result cannot steer the choice.

If it fails: v1 ships coaching only, and this spike is reported as a finding. Condition A against B shows whether the phone's tilt is the main cause, which a level check from the phone's motion sensor could remove. That would need a new dependency, so a change to the NF-4 allow-list.

## Known limitations

- One person, one session: it measures this person's repeatability, not anyone else's.
- The value is a proxy and is not compared with a hand-measured photo angle here. That agreement check (a sticker on C7, the angle marked by hand on the same photos) is a separate step if the check goes ahead.
- Standing "naturally" when you know you are being measured is itself a source of variation; the protocol cannot remove it.

## Results

Not run yet.
