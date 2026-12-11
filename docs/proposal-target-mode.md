# Proposal: target mode ("hit the target, the rep counts")

Written 11 Dec 2026 from a discussion between the developer and Claude, after E1–E4 were cut (D60). **Status: agreed (D61, 11 Dec): replace the current look everywhere, visual burst only (option A).** Built as sprint module T1. The decision itself is D61 in `requirements.md` section 0; where this note and D61 differ, D61 holds. Companion notes `proposal-set-replay.md` (the other candidate feature) and `proposal-personal-target.md` (the developer's Taiko idea, of which this is the first step) are working notes outside the repository; the personal target's feasibility check is in [`evaluation/personal-target-feasibility.md`](evaluation/personal-target-feasibility.md).

## 1. The idea

The live screen's good-rep target (M4: a line for the wall slide, an arc at the knee for the split squat, with a tick when reached) becomes a **game target**: a glowing marker on the camera view that the user moves to meet. When a rep reaches it, the target **bursts** (a short flash and ring) and the rep goes on to count as it does today. It is the developer's Taiko idea (`proposal-personal-target.md`, parts 2 and 4, not in the repository) in the form that needs no new threshold.

```
Wall slide (front view)                 Split squat (side view)
┌──────────────────────────────┐        ┌──────────────────────────────┐
│   ◯ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ◯    │ ← target│              o               │
│          \   o   /           │  line   │             /|               │
│           \ /|\ /            │        │            / |    ✦          │
│              |               │        │           /  ◜‾‾◝ ← target   │
│             / \              │        │          /    arc  at knee    │
│                 Rep 6 of 10  │        │                 Rep 4 of 10   │
└──────────────────────────────┘        └──────────────────────────────┘

Hit:  ◯ ─ ─ ─ ─ ─ ◯   →   ✦ ◎ ✦  (burst, once per rep)   →  "6." spoken on the way back, as now
```

## 2. Why

- **Visible to anyone.** Camera games that use the body as the controller (Active Arcade on the iPhone, Nex Playground, Supernatural's targets in VR, Fitness Boxing) are what draws people; "move to meet the target" needs no explanation.
- **Answers those games' common complaint.** Reviews of camera games criticise tracking that feels random. Formly's targets are values already tuned and held-out tested (wall slide counting 33/33 held-out reps; split squat depth 6/6 caught, 0/16 false cues on the developer's held-out takes), which is also a report point.
- **First build step of the personal target.** Once its feasibility check passes, the same target moves to the user's own first rep (`proposal-personal-target.md`), with no new drawing work. The check on tuning data (`evaluation/personal-target-feasibility.md`, #92) was exploratory with an unclear verdict, so the personal target is not built before the freeze.

## 3. How it behaves

The target is `goodRepTarget` (`coach_core/lib/coaching/target_guide.dart`): the rep-counting level, tightened by any enabled depth rule. Nothing about counting or cues changes.

| Exercise | Target | What the user sees |
| --- | --- | --- |
| Wall slide | The counting level (wrists 1.35 shoulder widths above the shoulders); `partial_range` is disabled, so no rule tightens it | Every counted rep is a hit: reach the line, it bursts, the count follows on the way back. Plays most like Taiko |
| Split squat (left leg, on camera) | The `partial_depth` threshold (110°), deeper than the counting level (125°) | A rep that reaches 110° bursts. A rep that reaches 125° but not 110° still counts, with no burst and the "go lower" cue it already gets: every rep counts; shallow reps get no burst (the personal-target proposal's recommended option) |
| Split squat right leg (self-reported, D29) and holds | None | Unchanged |

- **One burst per rep:** the first frame of a rep where the guide is `reached`; reset when the next rep starts. Today `reached` is per frame, so a small per-rep "hit" event is added in `coach_core` with unit tests.
- **Not colour alone** (visual design decision, 5 Dec): the burst changes shape and size as well as colour.
- **Reduce Motion** (M12): no animated burst; the target fills and shows the tick.
- **Privacy mode** (M11, skeleton only): works the same.
- **No score, combo or "Great/Miss"** (NF-6, sprint rule "no XP, badges, streaks or scores"); the rep row and History are unchanged.

## 4. Sound

| Option | Package | Risk | Recommendation |
| --- | --- | --- | --- |
| A. Burst on screen only; the spoken count ("6.") stays the sound | None | None | **v1** |
| B. A short chime on a hit (`audioplayers` or `just_audio`) | New dependency: an exception to the sprint rule, as D58 made for `speech_to_text` | iOS audio session: H1 found spoken counts cut off when the session was switched while the recognizer ran; a chime must be checked with voice commands on and off, with music | Only after A is checked on the iPhone |
| C. `SystemSound.click` | None | Quiet and not dependable on iOS; inaudible at 2 m | No |

## 5. Rules and conflicts

| Part | Rule | Notes |
| --- | --- | --- |
| Target values | Hard rule "no invented clinical thresholds" | None added: the targets are existing, tested values |
| Counting | D52 | Unchanged; a hit never changes counting or a dose |
| Burst, no score | NF-6 | The burst marks reaching a target the app already draws; nothing is graded or stored |
| Overlay look | Visual design (D54, decision of 5 Dec: thicker stroke and tick) | Needs a new D-entry (amending M4/M11's overlay look) |
| Frame rate | NF-1, O2 (24–25 fps from fixtures) | The burst is drawn on the live screen: check on the iPhone that the frame rate holds |
| Chime (option B only) | Sprint rule "no new package dependency" | Needs its own exception |

## 6. Decisions (D61, 11 Dec)

1. **Replace** the current line/arc look everywhere; no "Target mode" switch.
2. **Sound: A only** (visual burst; the spoken count stays the sound). B waits until A is checked on the iPhone, and would need its own package exception.
3. Built before the freeze, as sprint module T1.
4. The replay (`proposal-set-replay.md`) is not part of T1.

As built: the burst is 450 ms (`Motion.targetBurst`); a hit is armed again whenever the rep counter is at the top or waiting, so a pause also re-arms it; on the split squat the burst marks the 110° threshold, which flagged 8/35 correct REHAB24-6 lunges (`evaluation/o3-rehab24-6.md`), so a missing burst is less dependable for other people than on the wall slide (D61(e)).

## 7. Effort and checks

About 1 day: the per-rep hit event in `coach_core` with tests (about 2 h); the target and burst in `target_guide_painter.dart`, with Reduce Motion (about 4 h); widget tests (about 2 h); then the developer's iPhone check (`flutter run --release`): one burst per hit on both exercises; no burst on a split squat rep short of 110° that still counts; the spoken count and cues unchanged, with voice commands on; frame rate unchanged; Reduce Motion and privacy mode.

Coordination: the voice-commands follow-up (H1, open) edits the run screens; target mode touches `target_guide_painter.dart`, `coaching_screen.dart` and `coach_core/lib/coaching/`, so check for overlap before starting.
