# Do wall slides and split squats improve posture? Evidence review

26 Nov 2026 · research for D21, D22, D26 · input to a possible change to the v1 exercise list (spec 7.1)

The developer asked: *do wall slides and split squats actually improve someone's posture?* The two target concerns are **rounded shoulders** (shoulders and upper back) and **pelvic tilt** (hips). This document collects the evidence, scores alternatives against the app's camera limits, and recommends what v1 should do. It changes no asset or code. No physiotherapist has reviewed it (D21).

## Summary

- **Exercise changes measured posture angles in the upper body, but the evidence is weak and the benefit is uncertain.** Meta-analyses of multi-exercise programmes report large pooled changes in forward shoulder, forward head and kyphosis angles. The studies are small, very heterogeneous and short, and pain and function did not clearly improve [1, 2]. Reviews find little or no link between these postures and shoulder or back pain [10, 11, 13]; forward head posture has a cross-sectional association with neck pain in adults, not adolescents [12].
- **Exercise has not been shown to change standing pelvic tilt.** Stretching had no pooled effect on posture. Strengthening showed no effect in the lumbopelvic region (2 studies) [14]. A review of treatments for excessive anterior tilt rated the evidence very low [15]. Most pain-free adults stand with some anterior tilt [17].
- **Wall slide:** it works the serratus anterior, one of the scapular muscles in the rounded-shoulder programmes [20, 21]. No trial has tested it alone against forward shoulder posture. **Keep it.**
- **Split squat:** a general lower-limb and gluteal strengthening exercise. No study has measured pelvic tilt after split squat or lunge training. **Keep it, but the report and any future "why this exercise" note should not describe it as a pelvic-tilt exercise** (the app does not today). No alternative has better evidence for tilt, and none can be coached in time.
- **Recommendation for v1: no swap and no addition.** A swap was not feasible when this was written (26 Nov), because device testing was blocked. It would also not buy better evidence. The honest change is in wording: the report and the app should say what the exercises train, not that they change posture.

## 1. Method

- **Question.** (a) Does exercise change static forward/rounded shoulder posture, thoracic kyphosis or pelvic tilt? (b) How strongly do these postures relate to pain or function? (c) What is the evidence for the wall slide and split squat in particular? (d) Which alternatives fit the app's limits?
- **Search.** Web search and the Europe PMC and NCBI APIs, 26 Nov 2026. Systematic reviews and meta-analyses first, then RCTs, then EMG studies. Two literature-search subagents read sources for sections 3 and 4. Every figure below is quoted from what was read. Figures that appeared only in search-engine summaries are not used.
- **Reading level.** Section 9 lists, for each source, whether the full text or only the abstract was read. Several key papers were read as abstracts only. Their numbers should be checked against the full text before the report quotes them.
- **Rules.** The CLAUDE.md hard rules apply. This document reports what studies measured and does not suggest the app can name or change any condition. Study populations often had a clinical label such as "upper crossed syndrome". Those labels describe the study samples, not the app's users, and must not appear in app copy (NF-6).

## 2. The base question: does exercise change static posture, and does posture matter?

### 2.1 Upper body: forward shoulder, forward head, thoracic kyphosis

| Source | Design and population | Result | Caveats |
| --- | --- | --- | --- |
| Khorramroo et al. 2026 [1] | SR and meta-analysis, 28 RCTs, n = 901, people labelled with upper crossed syndrome. RoB 2 and GRADE | Forward shoulder angle SMD −1.53 (95% CI −1.96 to −1.09), I² = 78%. Forward head SMD −1.49 (−1.91 to −1.06), I² = 79%. Kyphosis SMD −1.70 (−2.27 to −1.12), I² = 88%. Effects on muscle activation, function, balance and pain "inconclusive" | Abstract only. The authors call for long-term follow-up and validated clinical outcomes, and say the step from posture change to symptom relief is "uncertain" |
| Sepehri et al. 2024 [2] | SR and meta-analysis, 22 studies (15 quasi-experimental, 7 RCTs), n = 903. Students, school children, adolescent and collegiate athletes, office workers, teachers, nurses, beauticians; ages about 11 to 38. Programmes 4 to 32 weeks, mostly 3 days a week | Reports that exercise improved forward head, rounded shoulder and kyphosis angles (all P = 0.001). I² 75 to 80%; Egger's test P = 0.001 for each outcome (publication bias suspected) | The printed confidence intervals cross zero, which contradicts the P values, and no pooled point estimate is printed. Treat as supportive, not as a number to quote. No pooled pain or function. Authors: long-term effects unclear |
| Seidi et al. 2020 [3] | RCT, 24 men aged 18 to 28 with forward head, rounded shoulder or kyphosis above set thresholds. 8 weeks, 3 × 1 h a week, supervised, with equipment (foam roller, bands, dumbbells, Swiss ball); 4-week detraining follow-up | Forward shoulder angle 54.4° → 45.5° after training, 46.5° after detraining; controls 53.8° → 52.8° → 53.1°. Similar changes in forward head (46.7° → 39.5°) and kyphosis (47.9° → 36.3°). Between-group p ≤ 0.007 | Small, men only, supervised and equipment-based. No wall slides |
| Yaghoubitajani et al. 2022 [4] | RCT, 36 office workers (mean age about 38) with neck-shoulder pain and the same postural label. Online-supervised vs workplace exercise vs control, 8 weeks, 3 a week | Online group: round shoulder −6.4° (p = 0.001), forward head −5.6°, round back −1.9° | Partly read; exercise list not extracted. No follow-up after 8 weeks |
| Lynch et al. 2010 [5] | RCT, 28 NCAA Division I swimmers, 8 weeks | Group × time interactions (p < 0.05) for forward head angle and forward shoulder translation, both decreasing; strength rose | Abstract only. Elite athletes, not sedentary adults |
| Ruivo et al. 2017 [6] | RCT, 130 adolescents aged 15 to 17 with forward head and protracted shoulders; resistance and stretching added to PE classes for 16 weeks | Cervical and shoulder angles increased (improved) in the exercise group (p < 0.05). Shoulder pain scores did not change in either group | Abstract only. Adolescents |
| Sheikhhoseini et al. 2018 [7] | SR and meta-analysis, 7 RCTs, n = 627, forward head posture | Craniovertebral angle improved (pooled OR 6.7, 95% CI 2.53 to 17.9); cranial angle did not (OR 0.7, 0.43 to 1.2). Pain improved moderately | Abstract only. Head posture, not shoulder. Authors: the link between this posture and pain "remains to be established" |
| González-Gálvez et al. 2019 [8] | SR and meta-analysis of 10 RCTs. Kyphosis: 7 studies, mostly women with hyperkyphosis, ages 15 to over 65; programmes mean 12.5 weeks | Kyphosis SMD −1.40 (95% CI −2.15 to −0.66). Without one outlying study, −0.49 (−0.79 to −0.19). Without low-quality studies, −0.49 (−1.18 to 0.20), not significant | Effect shrinks sharply in sensitivity analyses |
| Ponzano et al. 2021 [9] | SR and meta-analysis with GRADE, 24 studies, adults aged 45 or over with kyphosis ≥ 40° | Kyphosis SMD −0.31 (95% CI −0.46 to −0.16), **moderate certainty**. Pain MD −0.26 (low certainty) | Abstract only. Older adults. The most careful review here, and it gives a small effect |

**Reading.** Three points stand out.

- Every trial that changed shoulder posture used a **multi-exercise programme**: strengthening plus stretching, usually supervised, often with equipment, 4 to 32 weeks (most 8 to 12). None tested a single exercise.
- The large pooled effects (SMD about −1.5) come from small, heterogeneous studies with suspected publication bias [1, 2]. The best-graded review [9], in a different population, gives a small effect (SMD −0.31).
- Follow-up is rare. Seidi [3] is the only trial here with a detraining period (4 weeks), and most of the change held over it.

### 2.2 Does upper-body posture relate to pain?

- **Thoracic kyphosis and shoulder pain.** Barrett et al. 2016 [10], 10 studies: moderate evidence of **no** difference in kyphosis between people with and without shoulder pain. Strong evidence that shoulder range of motion is greater in an erect posture, but only from single-session studies.
- **Scapular posture and shoulder pain.** Ratcliffe et al. 2014 [11], 10 studies: scapular orientation in people with shoulder pain was inconsistent. The authors found no support for rehabilitating the scapula "to an idealised normal posture".
- **Forward head and neck pain.** Mahmoud et al. 2019 [12], 15 cross-sectional studies: adults with neck pain had more forward head posture than adults without (MD 4.84°, 95% CI 0.14 to 9.54). No difference in adolescents (MD −1.05°, −4.23 to 2.12). Correlations with pain intensity (r = −0.55) were found in adults and older adults. The data are cross-sectional, so they cannot show cause.
- **Exercise trials.** In Ruivo [6], shoulder pain did not change although posture did. In Khorramroo [1], pain and function effects were inconclusive.

### 2.3 Hips: pelvic tilt

| Source | Design and population | Result | Caveats |
| --- | --- | --- | --- |
| Warneke et al. 2024 [14] | SR and meta-analysis, 23 controlled trials, n = 969, mostly healthy adults; chronic interventions mostly 4 to 12 weeks. GRADE moderate | Stretching: no effect on posture (chronic ES −0.19, 95% CI −0.47 to 0.10; pelvis/lumbar subgroup −0.04, −0.17 to 0.09). Strengthening helped overall, but only in the thoracic and cervical region (ES −1.04, p = 0.005). Pelvis/lumbar strengthening ES −0.23 (−1.45 to 0.98), p = 0.25, from 2 studies | The abstract and Table 3 give slightly different overall strengthening effects (d −0.83 vs −0.87) |
| Falk Brekke et al. 2020 [15] | SR of non-surgical treatment for excessive anterior pelvic tilt: 4 studies, n = 95. Quality very low | The only exercise RCT (Levine 1997, n = 40 healthy adults, 8 weeks of abdominal strengthening plus hip and lumbar stretching): abdominal strength rose, but tilt fell only 0.5° (8.7° → 8.2°, p = 0.17). Conclusion: no evidence overall for non-surgical treatment of excessive anterior tilt | |
| Shamsi et al. 2020 [16] | RCT, 45 people with low back pain and tight hamstrings: hamstring stretching vs strengthening vs usual physiotherapy, 4 weeks | No between-group difference in pelvic tilt; the authors conclude the programmes "did not change pelvic tilt angle" | Abstract only |
| Preece et al. 2021 [18] | 23 healthy men, one session of passive hip flexor stretching | Passive hip extension +2.6°; anterior tilt in relaxed standing −1.2° (both p < 0.001). No change in lordosis; the gain in hip extension did not correlate with the change in tilt | Abstract only. Immediate effect, single session |
| Mettler et al. 2019 [19] | 20 people with limited hip extension, 3-week home hip flexor stretching programme | Passive hip extension increased (p < 0.001); anterior pelvic tilt while running did not change | Abstract only |
| Leong et al. 2024 [24] | 19 healthy adults, 8 weeks of posterior-chain and core training, no control group | Anterior tilt "significantly improved" (p < 0.05); size not in the abstract | Abstract only, uncontrolled |

**Does pelvic tilt relate to pain?**

- Laird et al. 2014 [13], 43 studies: lordosis did not differ between people with and without low back pain (SMD 0.01, 95% CI −0.09 to 0.11). Standing pelvic tilt did not differ significantly (SMD 0.24, −0.03 to 0.50, p = 0.08, 3 studies). What did differ was movement: less range, slower movement, worse repositioning.
- Swain et al. 2020 [25], an umbrella review of 41 reviews: "no consensus regarding causality" between spinal posture or physical exposure and low back pain.
- Herrington 2011 [17]: 85% of men and 75% of women in a pain-free sample of 120 young adults stood with an anterior pelvic tilt. Some anterior tilt is the usual finding, not an outlier.
- Suits 2021 [26], a narrative review of clinical pelvic tilt measures, concludes it is "not established" that pelvic tilt can be changed by rehabilitation.

### 2.4 Answer to the base question

- **Shoulders and upper back.** Multi-exercise programmes, mostly of 8 to 12 weeks, probably change measured shoulder, head and thoracic angles in study samples selected for those postures. The size of the change is uncertain (large in low-quality pooled data, small in the best-graded review). Whether it lasts, and whether it matters for pain or function, is not shown.
- **Pelvic tilt.** There is no good evidence that exercise changes standing pelvic tilt, and little that standing tilt relates to back pain.
- **So the app cannot claim** that its exercises improve posture. The evidence is a weak programme-level signal for the upper body and absent for the pelvis. The app also does not deliver a full programme (two exercises, 1 to 2 sets, D30).

## 3. Wall slide

**What it trains.**

- Hardwick et al. 2006 [20]: 20 healthy adults. Serratus anterior activity rose with arm elevation (P = 0.001) and matched scapular-plane elevation. The authors call the wall slide "an effective exercise to activate the SA muscle at and above 90° of shoulder elevation". (Abstract only; per-angle values not read.)
- Uysal et al. 2022 [21], plain wall slide, ascending phase, % of maximal voluntary isometric contraction (MVIC): serratus anterior 32 ± 21, lower trapezius 11 ± 8, upper trapezius 12 ± 5. The paper reports an upper-to-lower trapezius ratio of 2.9 for this phase. That does not follow from the two group means (12 vs 11), so it is probably a mean of individual ratios; check the paper before quoting it. Either way, the lower trapezius is only lightly loaded (about 11% MVIC). A band at the wrists raised lower trapezius activity and lowered the ratio, but bands are out of scope.
- Garcia et al. 2023 [22], 32 healthy adults: the wall slide gave one of the highest lower trapezius peaks among exercises below 90°, but still about 29 to 33% lower than a prone Y raise. (Abstract only.)
- Cobanoglu et al. 2025 [23], 19 healthy adults: all parts of the trapezius stayed below 20% MVIC during the wall slide. (Abstract only.)

**Does it change shoulder posture?**

- No trial has tested the wall slide alone against forward shoulder posture or kyphosis.
- Cavaggioni et al. 2021 (dosage-research [11]) randomised outpatients with obesity to a home circuit that included timed wall slides among other exercises and reported posture outcomes. It was not re-read for this review; it is a multi-exercise programme in a different population, so it cannot isolate the wall slide.
- The only randomised trial found that compares the wall slide with another exercise is Kim & Lim 2016 [27]: 22 male students, wall slide vs sling slide, 4 weeks. Both groups also stretched. Scapular downward rotation improved (−3.3° → −1.5°) and pain scores fell. This is scapular rotation, not rounded shoulders, and the study is very small.
- None of the posture trials in section 2.1 that were read in detail (Seidi [3], Yaghoubitajani [4]) included wall slides. The trial registrations in the dosage research use wall slides inside scapular-stabilisation programmes, but they have no results yet (dosage-research [9], [10]).

**Verdict.** The wall slide is a reasonable, low-intensity serratus anterior exercise. It belongs to the muscle groups that the rounded-shoulder programmes train. It is weak for the lower trapezius. There is no direct evidence that it changes posture on its own. That is also true of every single exercise in section 4, so the wall slide is not behind the alternatives.

## 4. Split squat

**What it trains.**

- Neto et al. 2020 [28], a systematic review of 16 studies: split squat, in-line lunge and traditional lunge are all in the "very high" band for gluteus maximus (above 60% MVIC); step-ups ranked highest. (Abstract only. The per-exercise figures were not verified, so only the band is quoted.)
- Distefano et al. 2009 [29], 21 active adults, bodyweight exercises: lunge gluteus medius 48 ± 21% MVIC. (Abstract only.)

**Does it change pelvic tilt?** No study was found that trained the split squat or lunge and measured pelvic tilt. The closest is Leong 2024 [24], a mixed posterior-chain programme with no control group. Warneke's pooled lumbopelvic strengthening result was null [14].

**Verdict, stated plainly.** The split squat is a general lower-limb and hip strengthening exercise. It is not a pelvic-tilt exercise, and the report should not call it one. This is less of a problem than it sounds, because no exercise has good evidence for changing pelvic tilt (section 2.3).

## 5. Alternatives judged against the app's limits

The app's limits are: standing or kneeling, bodyweight, no equipment, front-facing phone at about 2 m, joints mostly visible to ML Kit (no heavily occluded floor work), and ideally rep-based so the rep engine (spec 7.4) can count it.

Scores: **(a) evidence for the concern**: none / very low / low / moderate. **(b) coachability**: low / medium / high, judged from the spec's measurement types and the fixture findings so far, not from new recordings.

### 5.1 Shoulders and upper back

| Candidate | (a) Evidence for rounded shoulders | (b) Coachability with one phone camera | Notes |
| --- | --- | --- | --- |
| **Wall slide (current)** | **Low.** Serratus anterior activation [20, 21]; no posture trial alone; one small scapular-rotation trial [27] | **High.** Built, recorded, rep definition in place; uneven elbow height visible in front view (D26) | Keep |
| Wall angel (back to the wall) | **Very low.** No EMG study found; one uncontrolled 2-week pre-post study with a proprietary slider device improved scapular range, with no posture outcome (Murofushi 2026, abstract only) [30] | **High.** Same front-view measurements as the wall slide (wrist height, elbow symmetry) | Could later be a variant of the same data file. No evidence advantage over the wall slide |
| Standing W/Y raise or scapular retraction, no band | **Very low.** The studied versions are prone, side-lying or loaded [31]; no EMG of the standing bodyweight version was found | **Medium.** Arm positions and shrug visible from the front; retraction itself is not visible (spec 7.1). W-pull already dropped (D26) | No resistance without a band, so its training effect is doubtful |
| Chin tuck | **Moderate for forward head** [7], but that is head posture, not shoulders. No chin-tuck-only RCT with numbers was read | **Low.** A few centimetres of horizontal head movement, almost invisible to a front camera; a side view would rely on ear and nose landmarks | Out of the shoulder region's target; poor rep signal |
| Doorway pec stretch | **Low.** Largest acute pectoralis minor lengthening of three stretches in one session (Borstad 2006) [32]; but 6 weeks of daily stretching did not lengthen the muscle or improve scapular movement (Rosa 2017) [33] | **Low.** Needs a doorway, is a hold not reps, and the door frame and trunk hide one arm | Not recommended |

### 5.2 Hips

| Candidate | (a) Evidence for pelvic tilt | (b) Coachability with one phone camera | Notes |
| --- | --- | --- | --- |
| **Split squat (current)** | **None for tilt.** Strong gluteal loading [28] | **High.** Built, recorded, rep definition in place; partial depth visible in side view (D26) | Keep, as a strengthening exercise |
| Standing or half-kneeling hip flexor stretch | **Very low.** One session: −1.2° tilt [18]. Three weeks: no change in running tilt [19]. Stretching overall: no pooled effect on posture [14] | **Medium.** Hold timer (spec 7.4) instead of reps; side view; knee and trunk visible; pelvic tilt itself not measurable from landmarks (spec 7.1) | The closest to a pelvic-tilt rationale, but the multi-week evidence is null. Dropped in D26 |
| Standing posterior pelvic tilt | **None found.** No trial with a tilt or EMG outcome | **Low.** The movement is pelvic tilt, which landmarks cannot measure (ML Kit gives a hip joint centre, not bony pelvic points) | Not coachable |
| Glute bridge | **None for tilt.** Single-session EMG only; no multi-week tilt trial found | **Out of scope.** Floor exercise; dropped for occlusion (D22) | |
| Step-up | **None for tilt.** Highest gluteus maximus band in Neto [28] | **Medium.** Side-view knee and hip angles work; needs a step (a stair counts, but it is equipment in practice) and a new setup | No evidence gain over the split squat |
| Single-leg RDL or hip hinge | **None for tilt.** Single-limb deadlift gluteus maximus 59 ± 28% MVIC (Distefano 2009) [29] | **Medium.** Side view; trunk tilt and hip angle measurable (the segment-tilt measurement type exists); balance and stance foot add setup | Plausible future exercise. The fixtures showed trunk lean was hard to judge in 2D (split_squat.json), so form cues are uncertain |

## 6. Recommendation for v1

| Region | Decision | Why |
| --- | --- | --- |
| Shoulders and upper back | **Keep the wall slide. No swap, no addition** | It trains a muscle used in the programmes that changed shoulder angles. No candidate has better direct evidence. The one with a slightly better rationale (a band-resisted variant) needs equipment |
| Hips | **Keep the split squat. No swap, no addition.** Reword its purpose as general hip and leg strengthening | No exercise has shown a change in standing pelvic tilt, so a swap would not buy evidence. Some anterior tilt is normal [17] and its link to pain is weak [13] |

**Cost of a swap today.** Today is 26 Nov. UAT with 3 participants was then planned for the week of 30 Nov (since 28 Nov it runs last, D35), and submission is 18 Dec. Thresholds and the O1 baseline are not measured yet, and device testing is blocked until the developer has a data cable. A new exercise needs, at minimum:

- recording scripts and new fixtures on the device;
- a rep definition with hysteresis levels from those fixtures;
- one form-rule threshold, using separate tuning and held-out recordings (D26);
- dosage research, setup guidance (PP-1) and instruction text;
- programme rules and catalogue entries, and re-running the guard tests.

None of the fixture work can start without the cable, and the existing two exercises still need their O1 baseline and thresholds. A swap would put the evaluation, which is never cut (D9), at risk, O3 in particular,, and the evidence would not improve.

**Future work (state in the report).** A hold-based hip flexor stretch and a band-resisted scapular exercise are the most defensible additions. Neither has evidence that it changes posture on its own.

## 7. What the app and report may claim

### 7.1 Research question

The D26 question is already the right one and needs no change: *how accurately can a single phone camera count reps and detect selected, visible form deviations during wall slides and split squats?* It is about measurement, not about posture outcomes.

Suggested wording for the background or motivation section:

> The two exercises were chosen because they train muscle groups that appear in published exercise programmes for people concerned about rounded shoulders or hip posture, and because they can be filmed with one phone camera. Meta-analyses report that multi-exercise programmes, mostly of eight to twelve weeks, change measured shoulder and upper-back angles in selected samples, but the studies are small and heterogeneous, follow-up is short, and improvements in pain or function were not consistent. There is no good evidence that exercise changes standing pelvic tilt, and little evidence that these postures relate to pain. The app therefore does not claim to change posture. It aims to help people perform two common exercises with good form, which is what this project evaluates.

### 7.2 Limitations (wording for the report)

> No study has tested whether the wall slide or the split squat on its own changes posture. The wall slide's link to shoulder posture rests on muscle-activation studies in healthy adults and on multi-exercise trials that did not include it. The split squat is a general lower-limb strengthening exercise, and no study has measured its effect on pelvic tilt. The trials that changed shoulder posture used supervised programmes of 4 to 32 weeks, often with equipment, in adolescents, athletes or office workers selected for their posture. The app delivers two exercises at one or two sets, so no change in posture is expected or claimed. The project did not measure posture, pain or function, and no physiotherapist reviewed the exercise choice (D21).

### 7.3 In-app copy check (NF-6)

Checked on 26 Nov in `assets/` and `lib/`:

- Onboarding: "It does not diagnose, treat or assess any condition" (`lib/features/onboarding/onboarding_screens.dart`).
- Programme screen: "This is general exercise guidance based on your answers, not medical advice. It is not a diagnosis or treatment." (`lib/features/programme/programme_screen.dart`).
- Programme reasons: "Because you said your shoulders and upper back are a concern." and "Because you said your hips are a concern." (`assets/programme/programme_rules.json`; removed with the programme rule engine, D47, still at tag `programme-engine-final`).
- No string claims the exercises improve, correct or fix posture. **The current copy makes no improvement or cure claim.**

Two suggestions, neither made here:

1. **Guard gap.** `test/architecture/copy_guard_test.dart` blocks "fix/correct/reverse your posture" but not "improve your posture", "better posture" or "posture correction". A future "why this exercise" note (spec 2 scope) could slip one in. Adding those patterns needs the developer's agreement (CLAUDE.md).
2. **Wording for any "why this exercise" note.** Describe what the exercise trains, not an outcome. For example: "Works the muscles that move your shoulder blades as you raise your arms" and "Strengthens the muscles around your hips and legs". Avoid "for rounded shoulders" or "for pelvic tilt" as a purpose.

## 8. Open questions for the developer

- **Q1.** Accept "no swap" for v1, and the reworded purpose for the split squat?
- **Q2.** Should the region labels stay "Shoulders and upper back" and "Hips"? They name a body area, not a posture, which fits this evidence.
- **Q3.** Extend the copy guard with "improve(s) your posture" and similar patterns?
- **Q4.** Before the report quotes them, check every number taken from an abstract-only source against its full text: [1], [5], [6], [7], [9], [16], [17], [18], [19], [22], [23], [24], [29]; and the Uysal ratio [21] (section 3).
- **Q5.** Spec 7.1 says the exercises were "Chosen for evidence and for camera coachability". Given sections 3 and 4, reword it to say they were chosen because they train relevant muscle groups and can be coached by camera, and reference this document.

## 9. Source notes (what was actually read)

- Full text: [2] (the page; forest plots not readable), [3], [8] (abstract, methods and thoracic results; the rest via a summary), [12] (abstract and results up to the CVA analysis), [13], [14], [15], [21] (tables), [26], [27].
- Partly read: [4].
- Abstract only: [1], [5], [6], [7], [9], [10], [11], [16], [17], [18], [19], [20], [22], [23], [24], [25], [28], [29], [30], [31], [32], [33].
- Searched for and not found: a trial of the wall slide alone on shoulder posture; a trial measuring pelvic tilt after split squat or lunge training; a multi-week half-kneeling hip flexor stretch trial on standing tilt; a standing posterior pelvic tilt exercise trial; EMG of a standing bodyweight W or Y raise; EMG of a wall angel.
- Bibliographic details were checked against Crossref or Europe PMC records on 26 Nov.
- Not used: figures seen only in search-engine summaries (for example per-exercise %MVIC values attributed to Neto 2020 and Ekstrom 2007), and an unverified Iranian lower-crossed-syndrome study.

## 10. Squat (sprint module E1, 8 Dec 2026)

Added for the squat (`squat`, D53), a bodyweight squat on two legs coached from the side. Searched in Europe PMC on 8 Dec 2026 for EMG studies of bilateral squats, unloaded where possible. Abstracts only; no full text was read.

**What it trains.**

- Slater and Hart 2017 [34]: 28 healthy adults, bilateral squats with surface EMG normalised to MVIC on vastus lateralis, vastus medialis, rectus femoris, biceps femoris and gastrocnemius. The quadriceps were active through the squat cycle and their activity changed when the knee was deliberately pushed out of line. The abstract does not state a load. Gluteal muscles were not measured.
- Caterisano et al. 2002 [35]: 10 experienced lifters, barbell squats at 100–125% of body weight. The gluteus maximus share of activity in the rising phase grew with depth: 16.9% (partial), 28.0% (parallel), 35.4% (full). The vasti's share did not change with depth.
- O'Neill and Psycharakis 2024 [36]: 10 women, light squats (23% and 38% of body weight) to 90° and 125° knee angles. Depth had a significant effect on vastus lateralis and gluteus maximus activity.
- Searched for and not found: an EMG study of an unloaded bilateral squat that reports gluteus maximus as %MVIC. The gluteal evidence above comes from loaded squats; that is a limitation.

**Learn note "works".** Front of the thighs (quadriceps) [34, 35, 36] and buttocks (glutes) [35, 36], worded as in the split squat note. Hamstrings left out: the cited abstracts make no hamstring claim for a correctly done squat.

**The mistakes the candidate cues watch for** (pre-registration section 6; whether each cue ships is decided by the data).

- **Partial depth.** In loaded squats, shallower reps showed less gluteus maximus activity [35, 36] and, in [36], less vastus lateralis activity. These studies measured muscle activity, not training effect. This is a statement about the rep, not about the person.
- **Trunk lean at the bottom.** Trunk angle shifts the work between the hip and knee extensors (100 adults, motion capture and force plates, Graber et al. 2023 [37]). Some forward lean is part of a normal squat, so only lean beyond the tuned threshold would be cued. D26 found trunk lean not measurable in the split squat; for the squat the data decides (E1).

**Posture claims.** None. Like the split squat (section 4), the squat is a general lower-limb strengthening exercise; no posture, pelvic tilt or pain claim is made (NF-6, D32).

**Source notes.** Abstracts read in Europe PMC on 8 Dec 2026: [34], [35], [36], [37]. Considered and not used: Neto et al. 2020 [28] (it covers loaded exercises only; its very high band names the belt squat and a modified single-leg squat, not a bilateral bodyweight squat); Macadam and Feser 2019 (bodyweight hip-extension review, full text not available through Europe PMC, so no squat figure could be checked).

## References

1. Khorramroo F, Rostami M, Bafrouei MJ. Corrective exercises strongly improve posture but fail to produce consistent clinical or functional benefits in patients with upper crossed syndrome: a systematic review and meta-analysis of randomized controlled trials. *BMC Sports Science, Medicine and Rehabilitation*. 2026. doi:10.1186/s13102-026-01707-8 (PMID 42210327).
2. Sepehri S, Sheikhhoseini R, Piri H, Sayyadi P. The effect of various therapeutic exercises on forward head posture, rounded shoulder, and hyperkyphosis among people with upper crossed syndrome: a systematic review and meta-analysis. *BMC Musculoskeletal Disorders*. 2024;25:105. doi:10.1186/s12891-024-07224-4. https://pmc.ncbi.nlm.nih.gov/articles/PMC10832142/
3. Seidi F, Bayattork M, Minoonejad H, Andersen LL, Page P. Comprehensive corrective exercise program improves alignment, muscle activation and movement pattern of men with upper crossed syndrome: randomized controlled trial. *Scientific Reports*. 2020;10(1):20688. doi:10.1038/s41598-020-77571-4. https://pmc.ncbi.nlm.nih.gov/articles/PMC7692548/
4. Yaghoubitajani Z, Gheitasi M, Bayattork M, Andersen LL. Corrective exercises administered online vs at the workplace for pain and function in the office workers with upper crossed syndrome: randomized controlled trial. *International Archives of Occupational and Environmental Health*. 2022;95(8):1703–1718. doi:10.1007/s00420-022-01859-3. https://pmc.ncbi.nlm.nih.gov/articles/PMC8989105/
5. Lynch SS, Thigpen CA, Mihalik JP, Prentice WE, Padua D. The effects of an exercise intervention on forward head and rounded shoulder postures in elite swimmers. *British Journal of Sports Medicine*. 2010;44(5):376–381. doi:10.1136/bjsm.2009.066837
6. Ruivo RM, Pezarat-Correia P, Carita AI. Effects of a resistance and stretching training program on forward head and protracted shoulder posture in adolescents. *Journal of Manipulative and Physiological Therapeutics*. 2017;40(1):1–10. doi:10.1016/j.jmpt.2016.10.005
7. Sheikhhoseini R, Shahrbanian S, Sayyadi P, O'Sullivan K. Effectiveness of therapeutic exercise on forward head posture: a systematic review and meta-analysis. *Journal of Manipulative and Physiological Therapeutics*. 2018;41(6):530–539. doi:10.1016/j.jmpt.2018.02.002
8. González-Gálvez N, Gea-García GM, Marcos-Pardo PJ. Effects of exercise programs on kyphosis and lordosis angle: a systematic review and meta-analysis. *PLoS One*. 2019;14(4):e0216180. doi:10.1371/journal.pone.0216180. https://pmc.ncbi.nlm.nih.gov/articles/PMC6488071/
9. Ponzano M, Tibert N, Bansal S, Katzman W, Giangregorio L. Exercise for improving age-related hyperkyphosis: a systematic review and meta-analysis with GRADE assessment. *Archives of Osteoporosis*. 2021;16. doi:10.1007/s11657-021-00998-3
10. Barrett E, O'Keeffe M, O'Sullivan K, Lewis J, McCreesh K. Is thoracic spine posture associated with shoulder pain, range of motion and function? A systematic review. *Manual Therapy*. 2016;26:38–46. doi:10.1016/j.math.2016.07.008
11. Ratcliffe E, Pickering S, McLean S, Lewis J. Is there a relationship between subacromial impingement syndrome and scapular orientation? A systematic review. *British Journal of Sports Medicine*. 2014;48(16):1251–1256. doi:10.1136/bjsports-2013-092389
12. Mahmoud NF, Hassan KA, Abdelmajeed SF, Moustafa IM, Silva AG. The relationship between forward head posture and neck pain: a systematic review and meta-analysis. *Current Reviews in Musculoskeletal Medicine*. 2019;12(4):562–577. doi:10.1007/s12178-019-09594-y. https://pmc.ncbi.nlm.nih.gov/articles/PMC6942109/
13. Laird RA, Gilbert J, Kent P, Keating JL. Comparing lumbo-pelvic kinematics in people with and without back pain: a systematic review and meta-analysis. *BMC Musculoskeletal Disorders*. 2014;15:229. doi:10.1186/1471-2474-15-229. https://pmc.ncbi.nlm.nih.gov/articles/PMC4096432/
14. Warneke K, Lohmann LH, Wilke J. Effects of stretching or strengthening exercise on spinal and lumbopelvic posture: a systematic review with meta-analysis. *Sports Medicine – Open*. 2024;10:65. doi:10.1186/s40798-024-00733-5. https://pmc.ncbi.nlm.nih.gov/articles/PMC11150224/
15. Falk Brekke A, Overgaard S, Hróbjartsson A, Holsgaard-Larsen A. Non-surgical interventions for excessive anterior pelvic tilt in symptomatic and non-symptomatic adults: a systematic review. *EFORT Open Reviews*. 2020;5(1):37–45. doi:10.1302/2058-5241.5.190017. https://pmc.ncbi.nlm.nih.gov/articles/PMC7017593/
16. Shamsi M, Shahsavari S, Safari A, Mirzaei M. A randomized clinical trial for the effect of static stretching and strengthening exercise on pelvic tilt angle in LBP patients. *Journal of Bodywork and Movement Therapies*. 2020;24(3):15–20. doi:10.1016/j.jbmt.2020.02.001
17. Herrington L. Assessment of the degree of pelvic tilt within a normal asymptomatic population. *Manual Therapy*. 2011;16(6):646–648. doi:10.1016/j.math.2011.04.006
18. Preece SJ, Tan YF, Alghamdi TDA, Arnall FA. Comparison of pelvic tilt before and after hip flexor stretching in healthy adults. *Journal of Manipulative and Physiological Therapeutics*. 2021;44(4):289–294. doi:10.1016/j.jmpt.2020.09.006
19. Mettler JH, Shapiro R, Pohl MB. Effects of a hip flexor stretching program on running kinematics in individuals with limited passive hip extension. *Journal of Strength and Conditioning Research*. 2019;33(12):3338–3344. doi:10.1519/JSC.0000000000002586
20. Hardwick DH, Beebe JA, McDonnell MK, Lang CE. A comparison of serratus anterior muscle activation during a wall slide exercise and other traditional exercises. *Journal of Orthopaedic & Sports Physical Therapy*. 2006;36(12):903–910. doi:10.2519/jospt.2006.2306
21. Uysal Ö, Akoğlu AS, Kara D, Sezik AÇ, Çalık M, Düzgün İ. Theraband applications for improved upper extremity wall-slide exercises. *Journal of Athletic Training*. 2022;57(8):795–803. doi:10.4085/1062-6050-0305.21. https://pmc.ncbi.nlm.nih.gov/articles/PMC9661929/
22. Garcia JF, Herrera C, Maciukiewicz JM, Anderson RE, Ribeiro DC, Dickerson CR. Variation of muscle recruitment during exercises performed below horizontal arm elevation that target the lower trapezius: a repeated measures cross-sectional study on asymptomatic individuals. *Journal of Electromyography and Kinesiology*. 2023;70:102777. doi:10.1016/j.jelekin.2023.102777
23. Cobanoglu G, Ecemis ZB, Kaya B, Oksuz BS, Guzel NA, Karatas N. Trapezius muscle activity during wall slide exercise: natural vs corrected head posture. *Journal of Bodywork and Movement Therapies*. 2025;44:393–399. doi:10.1016/j.jbmt.2025.05.058
24. Leong CH, Forsythe C, Bohling Z. Posterior chain and core training improves pelvic posture, hamstrings-to-quadriceps ratio, and vertical jump performance. *Journal of Sports Medicine and Physical Fitness*. 2024;64(1):7–15. doi:10.23736/S0022-4707.23.15171-1
25. Swain CTV, Pan F, Owen PJ, Schmidt H, Belavy DL. No consensus on causality of spine postures or physical exposure and low back pain: a systematic review of systematic reviews. *Journal of Biomechanics*. 2020;102:109312. doi:10.1016/j.jbiomech.2019.08.006
26. Suits WH. Clinical measures of pelvic tilt in physical therapy. *International Journal of Sports Physical Therapy*. 2021;16(5):1366–1375. doi:10.26603/001c.27978
27. Kim TH, Lim JY. The effects of wall slide and sling slide exercises on scapular alignment and pain in subjects with scapular downward rotation. *Journal of Physical Therapy Science*. 2016;28(9):2666–2669. doi:10.1589/jpts.28.2666. https://pmc.ncbi.nlm.nih.gov/articles/PMC5080198/
28. Neto WK, Soares EG, Vieira TL, Aguiar R, Chola TA, Sampaio VL, Gama EF. Gluteus maximus activation during common strength and hypertrophy exercises: a systematic review. *Journal of Sports Science and Medicine*. 2020;19(1):195–203. https://pmc.ncbi.nlm.nih.gov/articles/PMC7039033/
29. Distefano LJ, Blackburn JT, Marshall SW, Padua DA. Gluteal muscle activation during common therapeutic exercises. *Journal of Orthopaedic & Sports Physical Therapy*. 2009;39(7):532–540. doi:10.2519/jospt.2009.2796
30. Murofushi K, Mitomo S, Hirohata K, Furuya H, Akuzawa H, Katagiri H. Sequential changes in scapular range of motion after an intervention using the KOJI AWARENESS original "Wall Angel Slider" exercise. *Journal of Sport Rehabilitation*. 2026;35(1):1–7. doi:10.1123/jsr.2024-0426
31. Cools AM, Dewitte V, Lanszweert F, et al. Rehabilitation of scapular muscle balance: which exercises to prescribe? *American Journal of Sports Medicine*. 2007;35(10):1744–1751. doi:10.1177/0363546507303560
32. Borstad JD, Ludewig PM. Comparison of three stretches for the pectoralis minor muscle. *Journal of Shoulder and Elbow Surgery*. 2006;15(3):324–330. doi:10.1016/j.jse.2005.08.011
33. Rosa DP, Borstad JD, Pogetti LS, Camargo PR. Effects of a stretching protocol for the pectoralis minor on muscle length, function, and scapular kinematics in individuals with and without shoulder pain. *Journal of Hand Therapy*. 2017;30(1):20–29. doi:10.1016/j.jht.2016.06.006
34. Slater LV, Hart JM. Muscle activation patterns during different squat techniques. *Journal of Strength and Conditioning Research*. 2017;31(3):667–676. doi:10.1519/JSC.0000000000001323
35. Caterisano A, Moss RF, Pellinger TK, Woodruff K, Lewis VC, Booth W, Khadra T. The effect of back squat depth on the EMG activity of 4 superficial hip and thigh muscles. *Journal of Strength and Conditioning Research*. 2002;16(3):428–432. doi:10.1519/1533-4287(2002)016<0428:TEOBSD>2.0.CO;2
36. O'Neill KE, Psycharakis SG. The effect of back squat depth and load on lower body muscle activity in group exercise participants. *Sports Biomechanics*. 2024;23(5):555–566. doi:10.1080/14763141.2021.1875034
37. Graber KA, Halverstadt AL, Gill SV, Kulkarni VS, Lewis CL. The effect of trunk and shank position on the hip-to-knee moment ratio in a bilateral squat. *Physical Therapy in Sport*. 2023;61:102–107. doi:10.1016/j.ptsp.2023.03.005
