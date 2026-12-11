# Squat content draft (sprint module E1, 8 Dec 2026)

Text for `assets/exercises/squat.json`, its catalogue entry and its Home place, written before any squat data was measured. It is not loaded by the app. **Cut, 11 Dec 2026 (D60):** the squat was not shipped; `squat.json` is kept at tag `e1-squat-final`. **9 Dec 2026 (E1 steps 3 and 4):** the setup, rules, cues, History labels and learn note below are now in `squat.json`, with rep levels and thresholds from tuning; that file is the one to edit. The catalogue entry and the Home place are still to be added (E1 step 7), after the held-out run; that step deletes this file. Sources: [`exercise-evidence.md`](exercise-evidence.md) section 10, [`dosage-research.md`](dosage-research.md) section 3.5, [`cue-wording-research.md`](cue-wording-research.md) section 4.4.

## Setup (near side left, as in `squat_side_v1`)

```json
"setup": {
  "nearSide": "left",
  "steps": [
    "Prop the phone upright, about 2.5 metres away, so your whole body and both feet are in the picture.",
    "Stand side-on, with your {near} side facing the phone, feet about shoulder width apart.",
    "Hold both arms straight out in front of you at shoulder height."
  ]
}
```

The setup is the same as the recording script's, so the takes match what the user is asked to do. No `leadingFoot`: both feet are level, so the leg-swap repair (M14) does not apply.

## Rules (fixed before tuning; thresholds come from E1 step 4)

| Rule | Evaluation | Measurement | Comparison | Active phases | Min duration | Cool-down | Priority |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `partial_depth` | `repMinimum` | near-side hip–knee–ankle angle | `greaterThan` | descending, bottom, ascending | none (rep rule) | 4000 ms | 1 |
| `trunk_lean` | `repMaximum` (developer's choice, 8 Dec) | near-side hip→shoulder tilt from vertical (`segmentTilt`) | `greaterThan` | descending, bottom, ascending | none (rep rule) | 4000 ms | 2 |

- Both are rep rules, so no minimum duration applies. The 4000 ms cool-down is set as for the split squat: an enabled rule needs one, and since D34 a rep exercise is cued once per rep, so it changes no figure.
- Cue keys: `partial_depth` uses `cue` `lower_further`, `repeatCue` `lower_further_again`, `confirmCue` `thats_it`; `trunk_lean` uses `cue` `chest_up`, `repeatCue` `chest_up_again`, `confirmCue` `thats_it`.
- Highlights: `partial_depth` the near knee; `trunk_lean` the near shoulder and hip.
- The `trunk_lean` evaluation is recorded as a pre-registration amendment (`rehab24-6-plan.md` section 8, 8 Dec).
- Driver (from the sprint spec): near-side knee angle, direction decreasing; levels and `minExcursion` from tuning, from takes that start upright (D6 note 5).

## Cues and History labels

```json
"historyLabels": {
  "partial_depth": "Shallow rep",
  "trunk_lean": "Chest tipped forward"
},
"cues": {
  "lower_further": "Wait, that one was shallow. Sit a little lower, if it's comfortable.",
  "lower_further_again": "Wait. Sit lower, if it's comfortable.",
  "chest_up": "Wait, your chest tipped forward. Keep your chest up.",
  "chest_up_again": "Wait. Keep your chest up.",
  "thats_it": "That's it."
}
```

## Learn note

```json
"learn": {
  "works": [
    "Front of your thighs (quadriceps)",
    "Buttocks (glutes)"
  ],
  "mistakes": [
    { "rule": "partial_depth", "text": "Shallow reps" },
    { "rule": "trunk_lean", "text": "Chest tipping forward" }
  ],
  "stop": "If it causes pain, stop and speak to a health professional.",
  "status": "provisional",
  "source": "Works: Slater and Hart 2017 (doi:10.1519/JSC.0000000000001323), Caterisano et al. 2002 (doi:10.1519/1533-4287(2002)016<0428:TEOBSD>2.0.CO;2) and O'Neill and Psycharakis 2024 (doi:10.1080/14763141.2021.1875034), exercise-evidence section 10 [34]-[36]: quadriceps active through bilateral squats; gluteus maximus activity rose with depth in loaded squats. The gluteal evidence comes from loaded squats; no unloaded squat study reporting it was found. Hamstrings left out: the cited abstracts make no hamstring claim for a correctly done squat. Mistakes: the enabled form rules only, labelled as in the History labels and cues. Stop advice as D30. No posture or treatment claim (NF-6, D32). No physiotherapist review (D21)."
}
```

A mistake is listed only if its rule ships; a rule left at `threshold: null` drops its line, and the `source` sentence on mistakes is updated to match.

## Catalogue and Home

```json
{
  "id": "squat",
  "name": "Squat",
  "dosage": { "reps": 10 },
  "status": "provisional",
  "source": "Dosage: 1 set of 10 reps, 30 s rest (developer's choice, 8 Dec 2026). ACSM 2009 and Garber et al. 2011 (dosage-research refs 1, 2): 8 to 12 reps for novices, a single set enough to start. The KMPT handout (ref 12) gives 2 sets of 15 to 24; the user can raise the dose within the D52 limits. No trial gives a bodyweight squat dose the app could copy (dosage-research section 3.5). No physiotherapist review (D21)."
}
```

Home: `hips_legs`, after `split_squat`, status `provisional`. Preset slot: where R4 marks it in `assets/routines/` (R4 not merged yet).
