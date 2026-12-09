# Dosage research for the v1 exercises

20 Nov 2026 · research for D21 / D22 · input to the `dosage` and `timing` fields in `assets/programme/exercise_catalogue.json` (`programme_rules.json` before D47)

This document collects published dosage guidance (sets, reps, hold time, rest, weekly frequency, progression) for the four v1 exercises in D22, so the developer can choose the final values. It recommends values; it does not change any asset. No physiotherapist has reviewed it (D21).

The wording is non-diagnostic throughout. The sources below were written for training or rehabilitation settings. The app only borrows their dosage numbers. It does not borrow any claim about causes, conditions or outcomes.

## 1. Method

- **Question.** What starting dose, short-session minimum dose, progression, rest and weekly frequency do published sources give for (a) bodyweight resistance exercise and static stretching in untrained adults, and (b) the four v1 exercises or close variants?
- **Population assumed.** Adults 18+, sedentary or self-trained, minor self-noticed concern, no red flags, bodyweight only, home use, sessions of about 10 to 30 minutes (spec sections 1 to 3).
- **Search.** Web search (20 Nov 2026), preferring position stands, systematic reviews, randomised trials and trial registrations, then clinical handouts from public health services. Commercial fitness sites were found but are not cited.
- **Reading.** Where a full text was available, the dosage was read from the methods section. Section 7 notes where only an abstract, registry record or secondary summary was read.
- **Rules.** Every number in the recommendation tables cites a source. Where no source gives a value, the value is marked **developer estimate** and is not presented as evidence. Where sources disagree, the disagreement is noted and the recommendation says which source it follows.

## 2. General guidance this research relies on

| Topic | Guidance | Source |
| --- | --- | --- |
| Resistance frequency | 2–3 days per week for novices training the whole body | ACSM 2009 [1] |
| Sets for novices | 1–3 sets per exercise at first; single-set training is enough for novices | ACSM 2009 [1]; Garber et al. 2011 [2] |
| Reps for novices | 8–12 repetitions for most adults. For local muscular endurance with light loads, 10–15 repetitions for novices | ACSM 2009 [1]; Garber et al. 2011 [2] |
| Rest between sets | 1–2 min in novice programmes generally, and under 1 min for moderate sets of 10–15 repetitions aimed at muscular endurance. Garber's table gives 2–3 min for multiple-set strength training | ACSM 2009 [1]; Garber et al. 2011 [2] |
| Repetition tempo | Slow to moderate velocity for untrained people. "Moderate" is 1–2 s concentric and 1–2 s eccentric | ACSM 2009 [1] |
| Progression | Increase load by 2–10% when the person can do 1–2 reps more than the target ("2-for-2"). Bodyweight has no load to add, so reps, sets or slower tempo are the levers | ACSM 2009 [1] |
| Newer overview | The 2026 ACSM update (an overview of reviews) keeps "train each major muscle group at least twice a week" as the main message. It states that bodyweight and home routines give marked benefit and that training to failure is not needed | ACSM 2026 [3] (press summary only, see section 7) |
| Static stretch hold | 10–30 s for most adults (30–60 s for older adults); 2–4 repetitions; total 60 s per stretch; at least 2–3 days per week, more gain if daily; intensity "to the point of tightness or slight discomfort" | Garber et al. 2011 [2] |
| Stretch duration | 30 s held once a day, 5 days a week, increased range as much as 60 s or 3 × 30 s | Bandy & Irion 1994 [4]; Bandy, Irion & Briggler 1997 [5] |
| Weekly stretch volume | Gains depend on weekly stretch time (≥ 5 min per week) more than time per session | Thomas et al. 2018 [6] |
| Upper limit for stretching | No added benefit beyond about 4 min per session or 10 min per week | Ingram et al. 2025 [7] |

**Where the general sources disagree.**
- *Rest.* Garber [2] gives 2–3 min between multiple sets. ACSM 2009 [1] gives 1–2 min for novices and under 1 min for 10–15-rep endurance sets. Garber's figure is aimed at strength gains with external loads. Bodyweight sets of 10–15 reps fit ACSM's endurance category, so this document follows ACSM 2009 for rest (section 5).
- *Sets.* Lynch et al. [8] and the trial registrations [9, 10] use 3 sets from the start. The position stands [1, 2] allow 1–3 sets for novices. The recommendations below start at 2 and progress to 3, which keeps sessions short and stays inside both.

## 3. Per-exercise recommendations

### 3.1 Wall slide (shoulders, Must)

| Item | Recommendation | Source |
| --- | --- | --- |
| Starting dose | **2 × 10 reps**, both arms together | Reps: ACSM novice 8–12 / endurance 10–15 [1]. Sets: novices 1–3 [1, 2] |
| Rest | **30 s** between sets (under 1 min) | ACSM 2009, endurance sets of 10–15 [1] |
| Sessions per week | **2–3** | ACSM 2009 [1]; registered trials use 3 per week [9, 10] |
| Progression | First add reps up to 15 (2 × 15), then add a third set (3 × 12–15) | 3 × 12–15 is the registered dose for wall-slide elevation [9]. Rep-then-set order follows the ACSM progression principles [1] |
| Minimum dose (`minSets`) | **1 set** | Single-set training is enough for novices [1, 2] |
| Per side | **No** (bilateral) | Exercise set-up; the sources prescribe it as one bilateral movement [9, 10] |

**Disagreement and gaps.** No full-text randomised trial gives a wall-slide-only dose. The doses that exist come from trial registrations (protocols, not results). NCT07841652 uses 3 × 12–15 [9]. NCT06534736 gives "3 sets of 5–10 repetitions" with a 10 s hold and 20 s rest, across a whole group of scapular exercises [10]. A home circuit trial in another population (Cavaggioni et al. 2021) used wall slides as timed 30 s work periods, 3 rounds, 3 per week [11], so it is time-based, not rep-based. The recommendation uses rep counts because the app counts reps. The spec lists the wall slide as "strengthening / mobility" and the rule table at the time of this research put it in `mobility`. The sources above use it as a scapular *strengthening/stabilisation* exercise. This mattered for D17 trimming (mobility is trimmed before strengthening); it is open question Q2, resolved in the content release (rule table 0.4.0, `strengthening`).

### 3.2 Split squat (hips, Must)

| Item | Recommendation | Source |
| --- | --- | --- |
| Starting dose | **2 × 10 reps per leg** | KMPT NHS physiotherapy guide: split-stance lunge "two sets of 8 to 12 reps on each leg" [12]; ACSM novice 8–12 reps, 1–3 sets [1] |
| Rest | **30 s** between sets (under 1 min) | ACSM 2009, endurance sets of 10–15 [1] |
| Sessions per week | **2–3** | ACSM 2009 [1]; Garber et al. 2011 (with 48 h between sessions for the same muscle group) [2] |
| Progression | Add reps up to 12 per leg (2 × 12), then a third set (3 × 12). After that, a slower lowering phase rather than more reps | Rep range [1, 12]; ACSM recommends intentionally slow velocity with 10–15 reps for endurance [1]. Loading with weights is out of scope (no equipment) |
| Minimum dose (`minSets`) | **1 set per leg** | Single-set training for novices [1, 2] |
| Per side | **Yes**: both legs, same reps each | KMPT [12] ("on each leg"); ACSM recommends including unilateral exercises [1] |

**Disagreement and gaps.** No randomised trial was found that prescribes a bodyweight split squat on its own with a per-leg dose. The per-leg figure comes from a public NHS trust handout [12], dated April 2020 (marked for review April 2021). The handout calls the exercise a "lunge" but describes a stationary split stance, which is the split squat movement. Treat it as clinical-handout evidence, not trial evidence. The 8–12 range agrees with ACSM [1].

**Per-side and the open v1 decision.** Every source that gives a split-stance dose gives it per leg. v1 coaching only supports the left leg leading (D15 near side), so the app has two options:
- **Option A (recommended for honesty).** Keep `perSide: true`. Coach the left leg, then ask the user to repeat on the right without coaching ("not coached on this side"). The dose stays as published, and the session-time estimate stays correct.
- **Option B.** Add right-side setup data (near side = right, right foot forward) so both sides are coached. This needs new fixtures and a plausibility check on the right side, and costs recording and tuning time.

Prescribing the left leg only (with `perSide: false`) would not match any published dose and would train one side only. It is not recommended. This is open question Q1.

### 3.3 Half-kneeling hip flexor stretch (hips, Should)

| Item | Recommendation | Source |
| --- | --- | --- |
| Starting dose | **2 × 30 s holds per side** | González-de-la-Flor et al. 2024: half-kneeling stretch "two sets of 30 seconds", both legs [13]; Garber: 10–30 s holds, 2–4 reps, 60 s total per stretch [2]; Bandy: 30 s as effective as 60 s [4, 5] |
| Rest | **30 s** between holds | González-de-la-Flor et al. 2024 [13] |
| Intensity cue | Stretch to a feeling of tightness or slight discomfort, never pain; adjust depth to comfort | Garber [2]; González-de-la-Flor [13] (participants stopped on sharp pain) |
| Sessions per week | **At least 2–3; daily gives more** | Garber [2]. Bandy's studies stretched 5 days per week [4, 5] |
| Progression | Raise frequency first (toward 5 days per week). Then 3 × 30 s per side if wanted. Do not go past about 4 min per session in total | 2 × 30 s on 5 days = 5 min per side per week, the threshold in Thomas et al. [6]; ceiling from Ingram et al. [7]; Garber allows 2–4 reps [2] |
| Minimum dose (`minSets`) | **1 hold of 30 s per side** | Bandy et al. 1997: one 30 s stretch a day was as effective as three [5] |
| Per side | **Yes** | González-de-la-Flor [13] stretched each hip; the stretch is one-sided by position |

**Disagreement and gaps.** González-de-la-Flor et al. [13] measured an acute (same-day) effect on reactive hip flexor force in healthy active adults; it did not measure hip extension range or long-term change. Its dose is used because it is the only published dose found for this exact position. Bandy [4, 5] studied the hamstrings, not the hip flexors, so their duration finding is borrowed across muscles. The tilted-pelvis version performed better in [13]. The spec already names the "pelvic tuck" variant (7.1), so the instruction text should keep it, although pelvic tilt is not measurable from landmarks.

**Weekly volume tension.** At 2–3 sessions per week, 2 × 30 s per side is 2–3 min per side per week. That meets Garber's 60 s per session [2] but not the ≥ 5 min per week in Thomas et al. [6]. Reaching 5 min needs about 5 sessions per week or longer holds. The app does not model weekly frequency (Q4). Garber [2] is the conservative floor, and the progression above moves toward Thomas.

### 3.4 Standing scapular retraction / W-pull (shoulders, Should)

| Item | Recommendation | Source |
| --- | --- | --- |
| Starting dose | **2 × 10 reps**, with a short pause (about 2 s) in the squeezed position | Lynch et al. 2010: "three sets of 10 repetitions" of Y-to-W and related scapular exercises, 3 per week for 8 weeks [8]; NCT07841652: prone Y/T/W 3 × 10–12 with a 2 s pause [9]; novices 1–3 sets [1, 2] |
| Rest | **30 s** between sets | ACSM 2009 [1] |
| Sessions per week | **2–3** | ACSM 2009 [1]; Lynch 3 per week [8]; NCT07841652 3 per week [9] |
| Progression | Add a third set (3 × 10, Lynch's dose), then reps up to 12 | Lynch [8]; NCT07841652 [9] |
| Minimum dose (`minSets`) | **1 set** | ACSM 2009 [1]; Garber et al. 2011 [2] |
| Per side | **No** (both arms together) | Lynch [8] and [9] describe it bilaterally |

**Disagreement and gaps.** The published W exercises are done **prone** (lying face down) or supported, not standing. Lynch's Y-to-W is done on an exercise ball [8], and NCT07841652 uses prone Y/T/W raises [9]. A standing W-pull without a band has much less resistance, so these doses are an extrapolation, not a direct source. No dose for the standing, bodyweight version was found. Lynch's population was competitive swimmers aged about 19, not sedentary adults.

### 3.5 Squat (hips and legs, sprint module E1, 8 Dec 2026)

| Item | Recommendation | Source |
| --- | --- | --- |
| Default dose (catalogue) | **1 × 10 reps** (developer's choice, 8 Dec 2026) | ACSM novice 8–12 reps, a single set enough to start [1, 2]; same default as the wall slide and split squat |
| Rest | Global catalogue value (30 s) | ACSM 2009, under 1 min for endurance sets [1] |
| Per side | **No**: both legs work together | |
| Lower body preset (R4 draft: 2 × 10 · 45 s) | **2 × 10, 45 s rest** | 1–3 sets of 8–12 for novices and rest under 1 min for endurance sets [1]; KMPT's "two sets" [12]. The 45 s is the R4 draft's figure, within ACSM's under-1-minute range; no source gives 45 s itself |

**Disagreement.** The KMPT handout [12] gives "two sets of 15 to 24 repetitions" for squats (page read 8 Dec 2026, now at kentmedwaymentalhealth.nhs.uk, dated April 2020 with a range to April 2021). That is more than the default; the user can set up to 5 sets and 30 reps (D52). Trials of bodyweight squats use very different doses: in 13 sedentary young women, 6 did 6 weeks of progressive bodyweight lower-limb movements (from two-legged to one-legged) twice a week, and both they and a barbell squat group gained knee strength and muscle thickness [14], while 100 bodyweight squats a day for 4 months did not raise strength in 25 older adults [15]. Neither gives a per-session dose the app could copy, so the default rests on [1, 2].

## 4. Summary table (same shape as `dosage` in `exercise_catalogue.json`, without the set count since D47)

Recommended starting values, for the developer to copy after choosing. The `holdSeconds` exercise uses `sets` as the number of holds.

```json
{ "id": "wall_slide",          "dosage": { "sets": 2, "minSets": 1, "reps": 10 } }
{ "id": "split_squat",         "dosage": { "sets": 2, "minSets": 1, "reps": 10, "perSide": true } }
{ "id": "hip_flexor_stretch",  "dosage": { "sets": 2, "minSets": 1, "holdSeconds": 30, "perSide": true } }
{ "id": "scapular_retraction", "dosage": { "sets": 2, "minSets": 1, "reps": 10 } }
```

| Exercise | sets | minSets | reps | holdSeconds | perSide | Main sources | Progression (not a field today) | Sessions per week (not a field today) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| wall_slide | 2 | 1 | 10 | – | false | [1, 2, 9] | → 2 × 15 → 3 × 12–15 | 2–3 |
| split_squat | 2 | 1 | 10 | – | true | [1, 2, 12] | → 2 × 12 → 3 × 12 per leg | 2–3 |
| hip_flexor_stretch | 2 | 1 | – | 30 | true | [2, 4, 5, 13] | → 5 days/week → 3 × 30 s | ≥ 2–3, daily better |
| scapular_retraction | 2 | 1 | 10 | – | false | [1, 2, 8, 9] | → 3 × 10 → 3 × 12 | 2–3 |
| squat (E1, 8 Dec) | 1 | – | 10 | – | false | [1, 2]; KMPT [12] gives 2 × 15–24 | – | – |

Alternatives the developer could choose instead, all inside the sources:
- 3 sets from the start for wall slide and W-pull (Lynch [8], NCT07841652 [9]). This costs about 1 extra minute per exercise.
- Split squat at 2 × 8 per leg (the bottom of KMPT's range [12]) if session time is tight.
- `minSets` cannot go below 1. A 1-set dose is supported for every exercise above [1, 2, 5].

The rule-added sets in `rules` (`addSets: 1`) take wall slide and W-pull to 3 sets, the dose Lynch [8] and NCT07841652 [9] use, so they stay inside the published range.

## 5. Timing values for the session-length estimate (RE-4)

The engine estimates one exercise as `setup + sets × (reps × secondsPerRep or holdSeconds) × (2 if perSide) + (sets − 1) × rest`.

| Field | Suggested value | Basis |
| --- | --- | --- |
| `secondsPerRep` | **4** | ACSM 2009: novices at slow to moderate velocity, "moderate" = 1–2 s up and 1–2 s down [1], so 2–4 s per rep. 4 s is the upper end, which also leaves room for the 2 s pause in the W-pull [9]. **Sourced range; the exact figure is the developer's choice** |
| `restSecondsBetweenSets` | **30** | ACSM 2009: under 1 min for 10–15-rep endurance sets [1]; González-de-la-Flor: 30 s between stretch holds [13]. NCT06534736 used 20 s [10]. Garber's 2–3 min [2] is for loaded strength sets, so it is not used (section 2) |
| `setupSecondsPerExercise` | **30 (developer estimate)** | No source exists for camera placement and framing time. Replace it with times measured in the developer's own sessions, as the current `source` note already says |

With these values, a programme of all four exercises at the recommended starting dose takes about 11 min: wall slide 140 s, W-pull 140 s, split squat 220 s, hip flexor stretch 180 s. That fits the 10–30 min sessions without trimming. A 10-minute limit would trigger D17 trimming.

The model has no time for switching sides on per-side exercises. For the split squat, switching means turning the other side to the camera (or, under option A, an uncoached side). The developer should measure this too (Q3).

## 6. Limitations (wording for the report)

> No physiotherapist or other clinician reviewed the exercise dosages (D21). Each value was taken from a published source: ACSM position stands on resistance training and flexibility, studies on static stretch duration, one crossover trial of the half-kneeling hip flexor stretch, one randomised trial and two trial registrations that used scapular exercises, and a public NHS physiotherapy handout. Several of these sources studied populations different from the app's users, such as competitive swimmers, healthy active students or office workers with a clinical label, or used a different version of the exercise, such as prone rather than standing W raises. Their doses are therefore extrapolated, not validated, for sedentary adults exercising at home. Stretch-duration evidence comes mainly from the hamstrings. Some sources are trial protocols or handouts rather than peer-reviewed results. The app uses these values only to set the amount of exercise. It makes no claim that any dose changes posture or treats any condition. Session-setup time is the developer's estimate, not a published value.

## 7. Source notes (what was actually read)

- [1] full text read; values quoted from the abstract and evidence statements.
- [2] the original was not read. The values come from Kravitz's table summary of Garber et al. (UNM), checked against the PubMed abstract for frequency and the 60 s total. Check Garber Table 3 before the report cites exact wording.
- [3] ACSM press summary only; the full 2026 stand was not read. It is used only for the qualitative message, not for numbers.
- [4], [5], [6], [7] abstracts and indexing records read.
- [8] full text read (methods, tables 2–3).
- [9], [10] registry records read through the ClinicalTrials.gov API. These are protocols, not results.
- [11] full text read (methods 2.3–2.4, table 1).
- [12] web page read.
- [13] full text read (methods).
- [14], [15] abstracts read in Europe PMC (8 Dec 2026). [12] squat section read 8 Dec 2026 for E1.
- Considered and not used for dosage: Winters et al. 2004, a passive vs active hip flexor stretching RCT. Its dose was not available in what was read.

## References

1. American College of Sports Medicine (Ratamess NA et al.). American College of Sports Medicine position stand. Progression models in resistance training for healthy adults. *Medicine & Science in Sports & Exercise*. 2009;41(3):687–708. doi:10.1249/MSS.0b013e3181915670. https://pubmed.ncbi.nlm.nih.gov/19204579/
2. Garber CE, Blissmer B, Deschenes MR, et al. Quantity and quality of exercise for developing and maintaining cardiorespiratory, musculoskeletal, and neuromotor fitness in apparently healthy adults: guidance for prescribing exercise. *Medicine & Science in Sports & Exercise*. 2011;43(7):1334–1359. doi:10.1249/MSS.0b013e318213fefb. https://pubmed.ncbi.nlm.nih.gov/21694556/ (tables as summarised in Kravitz L, "ACSM Guidelines", University of New Mexico: https://www.unm.edu/~lkravitz/Article%20folder/ACSMGuidelinesUNM.pdf)
3. American College of Sports Medicine. Resistance training guidelines update (press summary of "Resistance Training Prescription for Muscle Function, Hypertrophy, and Physical Performance in Healthy Adults: An Overview of Reviews", *Medicine & Science in Sports & Exercise*). ACSM; 2026. https://acsm.org/resistance-training-guidelines-update-2026/
4. Bandy WD, Irion JM. The effect of time on static stretch on the flexibility of the hamstring muscles. *Physical Therapy*. 1994;74(9):845–850. https://pubmed.ncbi.nlm.nih.gov/8066111/
5. Bandy WD, Irion JM, Briggler M. The effect of time and frequency of static stretching on flexibility of the hamstring muscles. *Physical Therapy*. 1997;77(10):1090–1096. https://pubmed.ncbi.nlm.nih.gov/9327823/
6. Thomas E, Bianco A, Paoli A, Palma A. The relation between stretching typology and stretching duration: the effects on range of motion. *International Journal of Sports Medicine*. 2018;39(4):243–254. doi:10.1055/s-0044-101146. https://pubmed.ncbi.nlm.nih.gov/29506306/
7. Ingram LA, Tomkinson GR, d'Unienville NMA, Gower B, Gleadhill S, Boyle T, Bennett H. Optimising the dose of static stretching to improve flexibility: a systematic review, meta-analysis and multivariate meta-regression. *Sports Medicine*. 2025;55(3):597–617. doi:10.1007/s40279-024-02143-9. https://pubmed.ncbi.nlm.nih.gov/39614059/
8. Lynch SS, Thigpen CA, Mihalik JP, et al. The effects of an exercise intervention on forward head and rounded shoulder postures in elite swimmers. *British Journal of Sports Medicine*. 2010;44(5):376–381. doi:10.1136/bjsm.2009.066837. https://pubmed.ncbi.nlm.nih.gov/20371564/
9. University of Lahore. Scapular stabilization exercises versus proprioceptive neuromuscular facilitation technique in scapular dyskinesis among office workers. ClinicalTrials.gov NCT07841652; first posted 2026. https://clinicaltrials.gov/study/NCT07841652
10. Foundation University Islamabad. Effects of scapular stabilization exercises combined with post facilitation stretch in patients with upper cross syndrome: a randomized control trial. ClinicalTrials.gov NCT06534736; first posted 2024. https://clinicaltrials.gov/study/NCT06534736
11. Cavaggioni L, Gilardini L, Redaelli G, Croci M, Capodaglio P, Gobbi M, Bertoli S. Effects of a randomized home-based quality of movement protocol on function, posture and strength in outpatients with obesity. *Healthcare (Basel)*. 2021;9(11):1451. doi:10.3390/healthcare9111451. https://pmc.ncbi.nlm.nih.gov/articles/PMC8618132/
12. Kent and Medway NHS and Social Care Partnership Trust (KMPT) Physiotherapists. Physiotherapy strength exercise guide: squats and lunges. KMPT; April 2020. https://kmpt.nhs.uk/pdf-documents/coronavirus-documents/coronavirus-page-documents/physiotherapy-strength-exercise-guide/introduction/squats-and-lunges
13. González-de-la-Flor Á, Cotteret C, García-Pérez-de-Sevilla G, Domínguez-Balmaseda D, del-Blanco-Muñiz JÁ. Comparison of two different stretching strategies to improve hip extension mobility in healthy and active adults: a crossover clinical trial. *BMC Musculoskeletal Disorders*. 2024;25:853. doi:10.1186/s12891-024-07988-9. https://link.springer.com/article/10.1186/s12891-024-07988-9
14. Wei W, Zhu J, Ren S, Jan YK, Zhang W, Su R, He L. Effects of progressive body-weight versus barbell back squat training on strength, hypertrophy and body fat among sedentary young women. *Scientific Reports*. 2023;13:13505. doi:10.1038/s41598-023-40319-x
15. Hirono T, Kunugi S, Yoshimura A, Ueda S, Goto R, Akatsu H, Watanabe K. Effects of home-based bodyweight squat training on neuromuscular properties in community-dwelling older adults. *Aging Clinical and Experimental Research*. 2023;35(5):1043–1053. doi:10.1007/s40520-023-02370-6

## Open questions for the developer

- **Q1. Split squat per side.** Option A (coach the left leg, then an uncoached right side, `perSide: true`) or option B (add right-side coaching data)? A left-only dose matches no source.
- **Q2. Wall slide block. Resolved in the content release (rule table 0.4.0):** the wall slide is now `strengthening`, matching the sources. The earlier `mobility` block is gone, so D17 no longer trims it as mobility.
- **Q3. Side-switch time.** The timing model has no time for switching sides. Measure it, or fold it into the setup estimate.
- **Q4. Weekly frequency and progression.** Every source gives sessions per week and a progression, but the rule table has no fields for either. Show them as instruction text ("2–3 times a week"), or leave them out of v1 and report the gap.
- **Q5. Garber 2011 wording.** Check the original Table 3 before quoting it in the report (section 7).
