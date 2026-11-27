# iPhone session plan, 27–28 Nov 2026

One sitting, about 2.5 hours, split into four parts. Part A finds bugs before UAT (week of 30 Nov). Parts B and C produce the data for the research question (D26): the recordings that set and test the first form cues (O3), and the angle accuracy check (O1). Part D is the daily posture capture (O6).

Do the parts in order. If time runs short, finish A and B today and do C tomorrow.

## Before you start

- **iPhone:** data cable plugged in, charged, Do Not Disturb on, auto-lock set to Never (Settings → Display & Brightness).
- **Space:** a clear wall for the wall slide, about 2.5 m of floor in front of it, even light from the front (no window behind you).
- **Props:** something to prop the phone upright at about chest height (shelf, books, tripod).
- **For Part C:**
  - your Android phone as a second camera;
  - 3 small round stickers (dot labels or tape) to mark your joints;
  - shorts, so the knee sticker shows.
- **Clothing:** fitted, and the same for all takes. Write it in each take's notes.
- **Paper or a notes app** for the take log below.

**Build and install** (profile build with recording mode, because debug builds can't launch on iOS 14 and later):

```bash
cd ~/Desktop/posture_coach && git pull && flutter build ios --profile --dart-define=RECORDING_MODE=true
```

```bash
xcrun devicectl device install app --device 00008140-00023DA81493001C build/ios/iphoneos/Runner.app
```

Don't delete the app to get a fresh start: that would also delete the fixtures and the posture-run captures stored on the phone. Use **Delete all my data** in the app instead (that's also check A8).

## Part A: smoke check of the merged app (about 40 min)

This covers the merged PRs #14 to #19 and #24, which have never been run on the iPhone. Record each check as ✅, ❌ or "odd" with one line on what happened. Take a screenshot of anything wrong. Don't fix anything during the session; we triage afterwards.

| # | Check | From | Expected |
| --- | --- | --- | --- |
| A1 | Open History → **Delete all my data** → confirm | #15 | The app goes back to the welcome page. Swipe the app away and reopen it: still the welcome page |
| A2 | Welcome page: tap **I'm under 18** | ON-2, #14 | Onboarding ends. Reopen the app and go on |
| A3 | Double-tap **I'm 18 or older and I accept** quickly | #14 | One page change only; nothing skipped |
| A4 | Red-flag questions: answer **Yes** to the first one | IQ-2, #18 | The "check first" advice shows, with no programme and no way round it. Go back or restart, and answer No to both |
| A5 | Intake: choose both regions and the longest session time | #19 | Programme shows **Wall slide 1 × 10** and **Split squat 1 × 10 each side**, each with a "because you said…" reason |
| A6 | First **Start**: the camera privacy note shows before the camera. Tap Start again later: the note doesn't show | ON-3, #17 | Note once only. (The iOS permission prompt won't appear, since the camera is already allowed; that part can't be checked without reinstalling) |
| A7 | Wall slide set: skeleton lines up with your body; reps are counted aloud; it stops at 10 | FC-1, FC-4, FC-6 | Count matches what you did. Note any missed or extra reps |
| A8 | Main action then reads **Next exercise: Split squat** | #17 | |
| A9 | Split squat, left leg: at 10 you hear "Switch legs… Tap Done when you finish" **in full**, and the camera turns off | D29, #17 | Speech isn't cut off |
| A10 | Tap **Skip** on the right side | #17 | The main action moves on to Finish session; the set isn't credited |
| A11 | **Finish session**: summary shows "How did that feel?" with three choices and a pain note. Tap Done without answering | D30, #19 | No 2-set offer appears |
| A12 | New session: wall slide, then split squat; this time tap **Done** on the right side. Finish, rate **About right**, Done | #19 | A "Ready for 2 sets?" card appears. Tap **Yes, 2 sets**: both exercises show **2 ×** |
| A13 | Swipe the app away and reopen | #15, #19 | Still 2 sets, no repeat offer, today's sets still shown |
| A14 | Start a split squat set. When the right-side prompt shows, swipe the app away. Reopen | #17 | History has the left side, with "right side not recorded" |
| A15 | History | HE-1 | Sessions listed with their ratings; split squat shows left tracked, right done or not recorded |
| A16 | History → **About** | #18 | Credits show the Open Government Licence statement |
| A17 | Settings → Posture Coach → turn the camera off, reopen the app, turn it back on | ON-4, #15 | The app comes back at the programme, not onboarding |
| A18 | **Delete all my data** again, then a new intake | HE-3, #19 | Back to 1 set per exercise |
| A19 | Throughout: any frozen screen, clipped text, a voice cue at the wrong moment, or a long delay before the camera picture appears | NF-1 | Note how long the delay is if it's noticeable |

## Part B: recordings for the form cues (about 75 min)

These recordings set the thresholds for the two cues chosen in D26, and then test them on recordings the thresholds never saw:

- **wall slide:** uneven elbow height (`uneven_elbow_height`);
- **split squat:** partial depth (`partial_depth`).

### The split is fixed now, before any data (D26)

- **Odd-numbered takes (1, 3, 5) are tuning takes.** They are used to choose the threshold.
- **Even-numbered takes (2, 4, 6) are held-out takes.** They are used only to report catch rate, false-cue rate and kappa (O3). Nobody looks at their numbers until the threshold is fixed.

Alternating the takes spreads fatigue and practice evenly across both sets. Write the take number into each fixture's notes as `take 3 of 6, tuning` or `take 4 of 6, held-out`.

### Wall slide: 6 takes, script `wall_slide_front_v1`

- Each take is 5 good reps, then 3 with one elbow lower, then 3 at half range (11 reps). Set auto-stop to 60 s.
- **Takes 1–4:** do the faults as the script says (obvious).
- **Take 5 (tuning) and take 6 (held-out):** do the uneven-elbow reps **noticeably, but not exaggerated**, the way a real user might. Write `mild faults` in the notes. Without these, the cue would only be tested on exaggerated faults, and the catch rate would look better than it is.
- Change which elbow is lower between takes: left in odd takes, right in even takes. Write it in the notes.
- Rest about 1 minute between takes.

### Split squat: 6 takes, script `split_squat_side_v2`

- Each take is 5 good reps, then 3 with trunk lean, then 3 at half depth (11 reps). Set auto-stop to 60 s.
- Left side to the phone and left foot forward, as the script says (D15).
- **Takes 5 and 6:** half-depth reps **noticeably, but not exaggerated**; write `mild faults` in the notes.
- Record these in the same sitting as the wall slide (D31).

### For every take

- **Subject:** `developer`.
- **Notes:** take number, tuning or held-out, mild or obvious, which elbow (wall slide), distance to the phone, clothing.
- **If a rep went wrong** (lost count, wrong fault, stumbled), write which rep and what happened in the notes, and carry on. Don't redo or delete takes; a bad rep gets labelled, not hidden.
- **No helper?** Leave the markers empty. Don't walk to the phone during a take.

### Take log

| Take | Exercise | Set | Faults | Which elbow / notes | Saved? |
| --- | --- | --- | --- | --- | --- |
| 1 | Wall slide | tuning | obvious | left | |
| 2 | Wall slide | held-out | obvious | right | |
| 3 | Wall slide | tuning | obvious | left | |
| 4 | Wall slide | held-out | obvious | right | |
| 5 | Wall slide | tuning | mild | left | |
| 6 | Wall slide | held-out | mild | right | |
| 1 | Split squat | tuning | obvious | | |
| 2 | Split squat | held-out | obvious | | |
| 3 | Split squat | tuning | obvious | | |
| 4 | Split squat | held-out | obvious | | |
| 5 | Split squat | tuning | mild | | |
| 6 | Split squat | held-out | mild | | |

This gives 66 reps per exercise, 33 of them held out: 15 good, 9 with the target fault and 9 with the other fault. That's enough for a first kappa. Report it with its confidence interval, as a single-person result.

## Part C: angle accuracy check, O1 (about 25 min)

O1 asks whether the app's angles are close enough to coach (spec section 10: mean absolute error ≤ 10°, provisional). It tests the angle the split squat cue uses: the near-side **knee angle** (hip–knee–ankle) from the side.

**Setup:**
- Put stickers on your left side: the hip (the bony point on the side of the hip), the outside of the knee, and the outside of the ankle bone.
- Put the Android phone directly **above or beside** the iPhone, as close as possible, pointing the same way, in photo mode with a 3-second timer.

**Procedure:**
- Start a split squat recording (any script). Write `O1 static holds, not scripted reps` in the notes.
- Hold **5 poses** for about 5 s each, standing still:
  1. standing tall in the split stance;
  2. a quarter of the way down;
  3. half way;
  4. three-quarters;
  5. as deep as is comfortable.
- During each hold, take one Android photo.
- Do the whole sequence **twice**: 10 holds and 10 photos.

**Afterwards:** measure each photo's knee angle by hand, from the sticker centres, in a free tool such as Kinovea or ImageJ. A later session compares each one with the app's median angle over the same hold.

**Limitation to report:** the two cameras sit a few centimetres apart, so their viewpoints differ slightly.

**Where the files go:** don't put these takes under `test/fixtures/recorded/`, because their labels don't match the script. Copy them to `evaluation/o1/` instead.

**Frame rate (O2):** read it from the timestamps of every take in Parts B and C, so you don't need to do anything extra. Cue delay can only be measured once a cue exists, so it comes after the threshold PR.

## Part D: daily posture capture (about 2 min)

Do today's 3-capture check for the multi-day run (O6, D31). Use condition B first, as the spike doc says.

## After the session

1. Copy the files off the phone, into a fresh folder:

```bash
xcrun devicectl device copy from --device 00008140-00023DA81493001C --domain-type appDataContainer --domain-identifier com.leechenwei.posturecoach --source Documents/fixtures --destination ~/Desktop/fixtures-27nov
```

2. Send me:
   - the Part A results (a list of ✅/❌ with one line each is enough);
   - the take log;
   - the 10 hand-measured knee angles from Part C.
3. **What I'll do next:**
   - triage Part A failures into fix PRs before UAT;
   - start one session that commits the fixtures, sets the wall slide threshold from the tuning takes only, and reports O3 on the held-out takes;
   - then the same for split squat depth, and a small session for O1 and O2.
