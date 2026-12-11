# Requirements Specification — Posture Exercise Coaching App

Oct 6, 2026 · @Lee · updated Dec 7, 2026

## 0. Status and pending decisions

Draft v0.5. This spec reflects the pivot agreed on 6 Oct 2026: the app coaches corrective exercises for concerns the user already notices; it does not screen or diagnose.

v0.2 (23 Oct 2026): increments reordered so the pose pipeline comes first (D8), and the plan compressed to the 8 weeks remaining (D9).

v0.3 (16 Nov 2026): re-plan after a two-week gap (D20–D23). The supervisor approved the pivot. No physiotherapist is available and the ethics approval covers surveys only, so the evaluation changes (section 10) and the plan in 11.1 is replaced.

v0.4 (3 Dec 2026): the app becomes an exercise coach the user steers (D39–D42). The posture check leaves the user app after the multi-day run failed its pre-set rule (D39); intake, the generated programme and the red-flag questions are replaced by a disclaimer and a home screen of body-part and exercise cards (D40, D41); coaching gains new features (D42); D43 settles the details (posture module removed entirely, expanding home cards, no age check, disclaimer wording, privacy mode default, chin tuck dropped).

v0.5 (7 Dec 2026): text that still described the old flow (intake, red-flag routing, the generated programme, the posture check, the age check) is removed from the body of this spec. Requirements removed by D23 and D39–D47 are listed by ID only; their wording is in the git history (and the code at tags `posture-check-final` and `programme-engine-final`). The decision log below is kept as written. Submission is 16 Dec 2026 and the final sprint ends 13 Dec (D49).

v0.5 sprint (7 Dec 2026, later): Formly becomes a coach for people who already have a plan, and everything the user runs is a routine (D50–D56, `docs/sprint-spec-v0.5.md`). Sections 1–4, HO-1, HO-2, RE-6, the new section 5.1b (RO) and objectives O1, O3 and O4 are updated to match.

| # | Decision | Status | Note |
| --- | --- | --- | --- |
| D1 | Pivot from FMS screening and root-cause diagnosis to exercise coaching | Agreed; supervisor approved (reported 16 Nov) | IR problem statement 1, section 2.2.7 and the IR's Increment 3 (old numbering) need updating |
| D2 | Two concern regions in v1: shoulders (upper back) and hips | Agreed (as body parts, D40, D43(b)) | Matches the developer's own concerns; each region adds form-rule work per exercise; v1 targets 2 exercises per region (D9) |
| D3 | Offline-first local storage, no account, no cloud sync in v1 | Agreed | Resolves the IR's Supabase vs on-device inconsistency; Supabase sync moves to future work |
| D4 | Questions tune programme emphasis; they never name a cause | Agreed | Avoids diagnostic claims |
| D5 | Exercise list and form thresholds are provisional until physiotherapist review | Agreed; superseded in part by D21 (no physiotherapist available) | Literature gives exercise choice, not thresholds |
| D6 | Exportable session report ("take it to your physio") | Cut (HE-4, D23) | Cheap bridge to professional care |
| D7 | Progress tracking snapshot (posture or reach angles) | Cut (D39, D43) | First feature cut if time runs short |
| D8 | Build the pose pipeline first (was Increment 2), then intake and rule engine | Agreed 23 Oct | Pose accuracy and frame rate are the risks that can change the exercise list; intake and rule engine are pure Dart and low risk |
| D9 | Compress to 8 remaining weeks: about 4 exercises (2 per region) in v1; HE-4 and HE-5 deferred unless time allows; evaluation is never cut | Agreed 23 Oct | ~2.5 weeks of the original 10–11 went to the pivot and setup. Exercises that fail coachability testing are dropped first; push-up plus and W-pull are the likeliest (see 7.1 known risks) |
| D10 | Normal app builds never store camera frames or landmark streams; a separate recording mode, used only for testing and evaluation, may record landmarks and video with consent (section 8.1) | Agreed 26 Oct | Fixtures (PP-3, FC-2, FC-3, FC-6) need recorded landmarks, and O3 needs video so the physiotherapist can rate reps |
| D11 | Landmark fixture format: one JSON file per recording with a header, raw frames and script-based labels (section 8.2) | Agreed 26 Oct | Tests need to know what a recording contains and the expected answers; raw frames keep real timing so smoothing can be tested |
| D12 | Rep detection and form rules: a generic data-driven engine; reps follow one driver measurement through phases with hysteresis; side views use a fixed near side plus a plausibility check (section 7.4) | Agreed 27 Oct | Real-time, deterministic and explainable; RE-3 (new exercise = new data file). Fixtures showed likelihood stays high on left/right swaps and pixel distances depend on camera distance |
| D13 | Amendments to D12: (a) `repMinimum`/`repMaximum` rules, checked once per completed rep, for depth and range; (b) the side-view plausibility check uses ML Kit z as a near/far yes-no signal only; angles and distances stay 2D | Agreed 27 Oct | Depth and range are facts about the whole rep; a left/right swap renames landmarks without moving them, so x/y alone cannot detect it. z ordering is unverified on Android (NF-12) |
| D14 | Front camera only for coaching in v1 | Agreed 27 Oct | Spike and fixtures: front camera kept the pose in every frame; rear camera lost it and swapped sides, and its split squat take counted 8 of 11 reps. Rear camera is future work |
| D15 | Split squat setup: the leading (front) leg is the side nearest the camera; PP-1 guidance states both the near side and the leading foot. Re-record split squat this way and re-derive its rep levels | Agreed 27 Oct | Depth is judged at the front knee, and the near side is the reliably visible one. The first takes had the back leg nearest the camera |
| D16 | A programme only offers exercises that have coaching data (rep definition and form rules); the final v1 exercise list is set in the re-plan | Agreed 16 Nov | The programme catalogue has 7 entries but only wall slide and split squat can be coached so far; the app must not prescribe what it cannot coach |
| D17 | Session-time trimming order (RE-4): rule-added sets first, then mobility and stretching exercises, then sets down to each exercise's minimum, then strengthening exercises; the first base exercise per region always stays | Agreed 16 Nov, provisional | Follows "strengthening is core" (section 7); to be confirmed by the physiotherapist |
| D18 | Two content versions: the form-rule table version (`assets/exercises/`) and the programme rule-table version (`assets/programme/`); a programme records the latter (RE-5) | Agreed 16 Nov | They change for different reasons |
| D19 | *(Red-flag content no longer exists, D41; the guard still applies to the content that remains.)* Placeholder guard: release builds refuse to run intake on content marked `placeholder`, and a content load failure stops the flow; there is never a default programme | Agreed 16 Nov | Placeholder red-flag and rule content must never reach a user (NF-6, NF-7); built with the intake screens |
| D20 | Re-plan to the 4 weeks and 4 days left (16 Nov to 18 Dec): plan in 11.1 (the 2 Dec feature freeze was removed on 20 Nov, D25) | Agreed 16 Nov | No work landed between 27 Oct and 16 Nov |
| D21 | Evaluation without a physiotherapist or participant recordings: thresholds from the developer's baseline and literature; red-flag questions from a published source, unconfirmed; O3 compares the app with the developer's own labels on recordings of the developer; O4 becomes UAT with 3 participants, with SUS deferred | Agreed 16 Nov | No physiotherapist available; ethics covers surveys only; the report requires 3 for UAT. All are reported as limitations |
| D22 | *(Should part superseded by D26.)* v1 exercises: wall slide and split squat (Must); half-kneeling hip flexor stretch and standing W-pull (Should, decided by 29 Nov); push-up plus and glute bridge dropped | Agreed 16 Nov | The first two are built and recorded; the stretch is the only hold exercise; the W-pull reuses wall slide's measurement types; the dropped two carry the visibility and occlusion risks in 7.1 |
| D23 | Scope cuts: HE-4, HE-5 and the evaluation export are dropped; participants are never recorded (no video, no landmarks); FC-1 is portrait-only. Cut next if time runs short: IQ-5, FC-8, PP-6 | Agreed 16 Nov | Time, and the ethics approval covers surveys only |
| D24 | Local storage: SQLite via `sqflite` for sessions, programmes and intake; settings stay in `shared_preferences`; everything behind repository interfaces, with one contract test suite run against the in-memory fake and the SQLite store | Agreed 20 Nov | Fits the relational history queries (section 8) and makes delete-all simple (HE-3); no code generation, which saves time |
| D25 | No feature freeze: features may continue until the report weeks; bug fixes and evaluation still take priority from 30 Nov | Agreed 20 Nov (developer's decision) | Replaces the 2 Dec freeze in D20. Risk: features built after UAT are not covered by the UAT evidence |
| D26 | Research question reframed (section 1): rep counting and selected visible form deviations, judged against the developer's labels. Aim for one dependable cue per exercise (split squat partial depth, wall slide uneven elbow height). Hip flexor stretch and W-pull dropped from v1; supersedes the Should part of D22. **Dependable** is defined before tuning: thresholds are tuned only on tuning recordings, and separate held-out recordings are used for evaluation; each cue reports (a) the share of labelled deviations it caught and (b) how often it fired on an ordinary rep. No pass mark is set in advance; both numbers are reported (amended 20 Nov) | Agreed 20 Nov | Without a physiotherapist (D21) the original question cannot be answered; depth and elbow asymmetry were clearly visible in the fixtures; one working cue per exercise is worth more than more exercises. Prompted by an external review of the idea and flow |
| D27 | *(Superseded by D41: no red-flag questions.)* Red-flag questions get an action level: **urgent** (seek urgent medical care now, with a local emergency step), **check first** (speak to a doctor or physiotherapist before starting) or **out of scope** (this app is not designed for your situation; follow your clinician's advice). Questions are few, tied to the scope exclusions in section 2, and keep the source's symptom context. The advice screen shows the most urgent level answered yes. An all-no intake leads to exercise guidance worded so it does not imply medical clearance. Every yes still blocks the programme (NF-7 unchanged). Amended 20 Nov: urgent questions are asked first, and any yes ends the red-flag step at once and shows its advice, so nobody with an urgent answer has to answer the rest; each question's advice keeps its source's urgency (emergency care shown directly where the source says so); an all-no intake continues with "View my programme" | Agreed 20 Nov | A single routine referral screen loses the urgency of symptoms that guidance treats as an emergency; the source questionnaires give answer-specific follow-up |
| D28 | Shorter first use: age confirmation combined with the introduction and disclaimer; the camera-privacy explanation moves to just before the camera permission request (still satisfies ON-3); the daily sitting time question and the desk-break rule are removed, and an emphasis question is kept only if its answer changes what v1 delivers (sets of wall slide or split squat) (amended 20 Nov); after the prescribed sets the main action is the next exercise, then Finish session | Agreed 20 Nov | Fewer steps before the first coached rep; questions whose answers cannot change the session are deferred; users must be able to finish a workout without help; UAT tests this with the task "complete your workout", observing whether participants recognise when they are finished |
| D29 | Split squat each side (amended 20 Nov): the left leg is coached; finishing it records the left-side result and opens a right-side step with a spoken prompt ("Switch legs. Do the same number of reps at your own pace. This side isn't tracked. Tap Done when you finish."). The right side is self-paced and user-confirmed: **Done** completes the bilateral set, **Skip** keeps the left-side work without crediting the right. History marks the right side as self-reported, not measured | Agreed 20 Nov; timer replaced after review | Published dosage is per side, but right-side coaching would need new recordings and thresholds; elapsed time cannot show the reps were done; history must stay accurate about what the camera measured |
| D30 | Start at one set, then offer two: every exercise starts at 1 set. After the last set the app asks "How did that feel?" (Too easy, About right, Too hard). Too easy or About right offers 2 sets next session, which the user accepts or declines; Too hard stays at 1 set. A note says to stop and see a professional if an exercise caused pain (no diagnosis). v1 stops at 2 sets; further progression is future work. The rule is deterministic (no ML) | Agreed 26 Nov | ACSM: a single set is enough for novices; a short first session suits sedentary users and UAT; the user's own rating sets the next step, which keeps progression rule-based (RE-6) |
| D31 | *(Posture check part superseded by D39: O6 failed, so it leaves the user app.)* Direction: a **posture check** (side view, phone on a shelf, a 3-second still capture) that measures and tracks the user's own posture over time, plus upper-body coaching (wall slide; chin tuck if it proves coachable). The check describes what it measured and never says the user "has" a condition or why; it compares the user with their own earlier checks, so it needs no population cutoff. Order (amended 26 Nov): shoulders first (posture check and the wall slide cue); split squat stays as built (rep counting, D29) and gets its depth cue only after the shoulders work, from split squat takes recorded in the same session as the wall slide takes; if time runs out it ships counting reps without a form cue. A knee coach for adults 45+ is recorded as future work. **Gated on a repeatability spike**: measure the developer about 10 times per condition (phone left in place; phone re-placed each time). Decision rule, fixed 26 Nov before any data: **pass** if the weekly check's MDC95 is at most 3.38 degrees, the pooled craniovertebral-angle gain from exercise versus control (Xing et al., 2026, J Pain Res, 8 RCTs, 420 adults with neck pain, certainty low to moderate); **partial** (awareness snapshot only, no trend claim) if it is at most 5.9 degrees, the worst MDC of hand-marked photos (Gallego-Izquierdo et al., 2020); otherwise **fail**: v1 ships coaching only and the spike is reported as a finding. Details in `docs/spikes/posture-repeatability.md` | Proposed 26 Nov (developer's choice). Spike run 26 Nov: a single capture is partial (pooled MDC95 5.5 degrees); 3 captures averaged pass narrowly (3.2 degrees). Goes ahead as a 3-capture check, subject to a multi-day confirmation run; tell the supervisor | Closer to the proposal's "check, then coach" loop and its survey than coaching alone, without FMS or diagnosis; ML Kit has ears, shoulders and hips but no spine points, so only head and shoulder position are measurable, not upper-back curve |
| D32 | Keep the wall slide and split squat for v1; no swap or addition. The split squat is described as general hip and leg strengthening, never as a pelvic-tilt exercise; region labels stay "Shoulders and upper back" and "Hips". The copy guard is extended to block posture-improvement claims ("improve your posture", "better posture" and similar) while allowing neutral wording such as "posture check" and "head angle" | Agreed 27 Nov | Evidence review `docs/content/exercise-evidence.md` (PR #20): no single exercise has been shown to change posture; no alternative has better evidence for pelvic tilt; a swap would need new recordings and thresholds and would not improve the evidence |
| D33 | How a form-cue threshold is chosen from the tuning takes (D26): every rep without the cue's target fault counts as negative, including reps with a different deliberate fault; the threshold with the highest Youden's J (catch rate minus share of negative reps flagged) is chosen, ties going to fewer flagged negatives. Held-out figures still report ordinary reps (D26 b) and other-fault reps separately | Agreed 27 Nov (developer's choice: the stricter option) | Fewer needless cues; a cue that fires on another fault is still a cue the user did not need. Fixed before any tuning take is analysed. Tool: `docs/evaluation/analysis-tool.md` |
| D34 | Per-rep spoken feedback for rep exercises: form cues are decided once per rep, when it completes, never mid-rep. A faulty rep gets a full correction straight away (attention word "Wait", the problem, the fix); the same fault on the next rep gets a shorter repeat form; after 3 corrections of one fault in a row it stays quiet for the rest of the set (flags still recorded) *(repeat limit replaced by D38)*; the rep after a correction gets "That's it." once if the fault is gone, only if the rule could measure that rep and no fault at all was flagged on it. Faults that alternate (A, B, A, B) get a full correction each rep and never go quiet. Only the highest-priority fault is spoken. A cue replaces the rep count on that rep, rep counts never cut off a cue, and a cue on the last rep is spoken with "N. Done." and without "Wait", since there is no next rep to pause for (developer's choice, 28 Nov). Timed cool-downs (FC-5) now apply to hold exercises only. Wording from `docs/content/cue-wording-research.md` | Agreed 27 Nov (developer's design; repeat limit of 3 from the research, a design choice to check in UAT) | The user hears every correction before the next rep and learns whether the fix worked; feedback after good attempts supports learning (Chiviacowsky and Wulf, 2007). Not checked on the iPhone yet: whether users pause at "Wait" and whether speech fits between reps |
| D35 | No dated plan: the remaining work is an ordered list of stages (11.1), not weekly deadlines. UAT (O4) runs last, once the product is finished, so participants test the finished app. The only fixed date is the university's submission deadline (about 18 Dec 2026) | Agreed 28 Nov (developer's decision) | Dated weekly targets kept slipping and forced UAT onto an unfinished app; replaces the week table of D20 and the 30 Nov priority in D25 |
| D36 | iOS first: build and check on the iPhone only for now; Android work (NF-12) is deferred, not dropped. The codebase stays single Flutter with no iOS-only APIs in shared code, so Android can be picked up later. If Android is not checked before submission, NF-12 is reported as not verified | Agreed 28 Nov (developer's decision) | Focus the remaining time on one device; Android has never been built, so its effort is unknown |
| D37 | *(Superseded by D38.)* Amends D34: when a fault has gone quiet after 3 corrections in a row and is still being flagged, the last rep's speech adds one neutral reminder naming it (for example "10. Done. Several reps were shallow."), so silence is not taken as "fixed". Wording from the cue text data and the copy guard; no diagnosis | Agreed 29 Nov (developer's decision) | Found on the iPhone: after the 3rd correction the developer heard rep counts only and assumed the half reps had been accepted |
| D38 | Replaces D37 and the repeat limit in D34: every faulty rep is corrected. The first correction of a fault uses the full form ("Wait", the problem, the fix); further reps with the same fault use the short repeat form; the app never goes quiet on a fault that is still happening. The rest of D34 stands (decided at rep end, highest-priority fault only, "That's it." after a fixed rep, last-rep wording) | Agreed 29 Nov (developer's decision) | On the iPhone, silence after 3 corrections was read as "fixed". Sets are short (1–2 sets of 10), so the extra speech is small. Trade-off for the report: feedback on every attempt may build reliance on it (guidance hypothesis); accepted for a short-session prototype |
| D39 | *(Amended by D43.)* The posture check leaves the user app. The multi-day run (O6, 28 Nov to 2 Dec) gave MDC95 6.4° for the 3-capture check, above both the pass mark (3.38°) and the partial mark (5.9°) fixed on 26 Nov, so by D31's own rule v1 ships coaching only and the spike is reported as a finding. Within a day the check was steady (SD 0.4–0.9° on days 2 and 3); the noise is between days. The developer spike screen stays in developer tools for the report. HE-5 is cut again; the Gemini-reviewed "Posture Alignment Card" plan (front and side capture, Balanced/Mild/Notable bands, shoulder and hip levelness, posture-driven programme changes) is not adopted | Agreed 3 Dec (developer's decision) | Follows the decision rule fixed before data (`docs/spikes/posture-repeatability.md`). The bands in that plan had no source (CLAUDE.md: no invented thresholds) and would have made camera results a decision input (section 2, out of scope). Literature found 3 Dec for the report: no study validates BlazePose for a static craniovertebral angle; published CVA cut-offs range 44–53°; hand-marked photo methods have an MDC of 4.5–5.9° (Gallego-Izquierdo et al., 2020); PostureScreen Mobile showed poor test-retest agreement against 3D motion capture. Tell the supervisor |
| D40 | *(Amended by D43 and D47.)* New flow: disclaimer → home screen of body-part cards with "Not sure where to start?" → a body part's exercise cards (only exercises that can be done in front of the phone and are coached) → exercise (instructions, demonstration) → live coaching → set summary → history. The user picks the exercise; there is no generated programme. "Not sure where to start?" is one optional question (which area bothers you most) that points to that body part with a one-line reason. Replaces the intake questionnaire (IQ), the generated programme (RE-1, RE-2, RE-4, RE-5) and the programme screen. The 1-set start and 2-set offer (D30, RE-6) stay, per exercise. With about one exercise per body part, a single home page with a section per body part is the fallback if the extra tap feels empty on the iPhone | Agreed 3 Dec (developer's decision) | The intake had become 2 regions, 2 red-flag questions and a session-time question, and with 2 exercises the programme was shoulders → wall slide, hips → split squat. Survey: real-time form correction ranked most valuable, camera screening least (IR Q31–Q32); personalised recommendation ranked second, kept in small form by "Not sure where to start?". Trade-off for the report: the IR's gap argument (joining "what to do" with "am I doing it right") rests on that one question; IR objective 2 is restated |
| D41 | *(Amended by D43.)* No red-flag questions. The two sourced questions (C3 `rf_told_to_limit`, C4 `rf_injury_or_operation`) and the professional-advice routing are removed; their content moves into the disclaimer as plain advice (check with a professional first if a doctor has told you to limit exercise, or if the problem started after a fall, accident, injury or operation), and each exercise keeps its stop-and-see-a-professional note if it causes pain (D30). Supersedes D27, IQ-2 and NF-7, and the red-flag part of D19 and O5 | Agreed 3 Dec (developer's decision, against the recommendation to keep the two questions as tick boxes on the disclaimer screen) | Shortest first use. Trade-off for the report: nothing stops a user with a red flag from starting an exercise; the safeguard is advice, not a gate. Stated as a limitation. CLAUDE.md's hard rule is changed to match |
| D42 | *(Amended by D43 and D44.)* Coaching features for stage 3, in order: skeleton-only privacy mode (dark cover over the camera preview, skeleton still drawn; IR Q37); target-zone overlay from each exercise's rep levels; rep-by-rep chart in the set summary (values only); stick-figure demonstrations played from the developer's own recorded fixtures; form progress in history (clean reps per set over sessions); short "learn" notes per exercise (HE-2). A chin tuck hold, driven by the side-view head angle and judged against the user's own start position within the set, is added only if a half-day coachability test separates tucked from relaxed clearly; otherwise it is dropped and reported. Nothing new stores frames or landmark streams (NF-4) | Agreed in principle 3 Dec (developer); each item is confirmed before it is built | Depth over breadth (D26): few exercises, each coached fully. Within a set the head angle is steady (D39), so a chin tuck judged against the user's own start avoids the between-day noise. Demonstrations reuse the developer's own landmarks, so no participant data is involved |
| D43 | Amends D39–D42 after the developer's answers (3 Dec, later). (a) **Posture module removed entirely**, the developer spike screen included (amends D39): `coach_core/lib/posture/`, the user posture check, the spike screen, saved posture checks and their storage, `posture_check.json` and their tests. The commit before removal is tagged `posture-check-final` so the report can cite the code behind O6; `docs/spikes/posture-repeatability.md` stays. One rule is kept and moved into coaching: the head-below-hips check (`headBelowHips`; `OrientationTally` was never used by the app and is removed, D47), so coaching also refuses an upside-down phone (known issue of 28 Nov: 18 and 25 counted reps of 11). (b) **Home** (amends D40): one page, one card per body part ("Shoulders and upper back", "Hips and legs"); tapping a card expands a list of that body part's exercise cards beneath it. No separate body-part screen. (c) *(Superseded by D47: "Not sure where to start?" is dropped and the programme rule engine is removed.)* **"Not sure where to start?" is on hold**; the programme rule engine stays in `coach_core` until it is decided. (d) **No age confirmation** (ON-2 removed). (e) **History**: each exercise done is its own entry; no multi-exercise session. (f) **Start fresh**: no migration of existing stored data; the schema may be reset. (g) **Disclaimer wording** (amends D41): general advice, without the two specific situations: the app does not diagnose or treat any condition and does not replace a health professional; check with a doctor or physiotherapist before starting any new exercise programme; stop if an exercise causes pain, dizziness or feels wrong, and speak to a health professional; go at your own pace. Pattern taken from published fitness-app disclaimers (iFIT, Aaptiv, ALIVE) and ACSM's stop-if-it-hurts advice; final text checked against the copy guard. (h) **Privacy mode** (D42): off by default, choice remembered between sessions; it hides the camera image and shows only the skeleton, and is described as a display choice, not extra data protection (data handling is the same either way, NF-4). (i) **Demonstrations** (D42): taken from the developer's cleanest rep labelled normal and passing the app's rules, shown as a "demonstration", never as perfect or clinically verified form. (j) **Chin tuck dropped** from D42. (k) **Right leg of the split squat**: a coachability test first (right side nearest the camera, existing rep levels and depth cue run on new takes); coached only if counts and cues hold, otherwise D29's self-reported right side stays | Agreed 3 Dec (developer's decisions) | (a) nothing in the D40 flow uses head angle; the upside-down rule fixes a live coaching bug. (d) trade-off for the report: the app no longer checks the user is an adult. (g) the developer chose general advice over naming situations; together with D41 this is the app's only safety measure |
| D44 | Amends D42's "rep-by-rep chart in the set summary (values only)". **No per-rep depth or reach value** (implementation-spec module M2 dropped). The set summary instead shows a **rep row**: one marker per rep, in order, showing whether that rep had a form cue; then a total line such as "8 of 10 reps without a form cue" and the cued reps with their short History labels (e.g. "6, 7: Elbows uneven"). Wording is "without a form cue", never good or bad (NF-6, no grading). It uses the rep count and each rep's flagged rules, which are already recorded. The good-rep target (M4) is used by the live overlay (M11) only. **Limitation:** the wall slide cannot detect half reps (`partial_range` stays disabled), so a half rep shows as having no form cue | Agreed 4 Dec (developer's decision) | On the 28 Nov wall slide takes the rep's peak reach could not tell half-range reps (1.61 to 1.82 shoulder widths) from good reps (1.52 to 1.86), as O3 found; the developer also judged a height chart not useful to users. The split squat's lowest knee angle did separate them (partial depth 110.9 to 124.3 degrees, good 75.0 to 92.2, takes 1 to 5) |
| D45 | **Visual design: direction B3 "Day Session, cleaner"** (`docs/visual-design-spec.md`). Light mode: white cards with 1 px outlines on a soft grey ground, near-black text, pill-shaped buttons and chips, Inter text with Space Grotesk for big numbers, ring gauges for the rep count and the set summary. Teal-blue is the action and chart colour; amber marks reps with a form cue; no red or green for the user's form (NF-6), and cued reps differ by shape as well as colour (NF-8). The live coaching screen stays dark (camera and privacy cover). Dark mode (B2) is not built for now. Built as module V1 (theme and shared widgets) before M8 | Agreed 4 Dec (developer's decision, from directions A, B, C, B2 and B3 drafted on the design canvas) | Without one shared theme, M8 to M12 built by separate sessions would drift apart. The developer preferred B's look made cleaner, in light mode, with the accents swapped. Style references: two Dribbble shots the developer chose ("Nutrition App UI – DailyMe", "Doctor Appointment Mobile App Design – DocSpot"); style only, no layouts or assets copied |
| D46 | The visual design gets its own requirement, **NF-14** (developer's decision, 5 Dec): one consistent, accessible theme, no grading colours, contrast at least 4.5:1. Its checks are the V1 contrast test and colour-literal guard plus a look and font check on the iPhone. Closes the "requirement ID" open point in `docs/visual-design-spec.md` section 7. |
| D47 | **"Not sure where to start?" is dropped; the programme rule engine, intake parsing and red-flag content are removed** (developer's decision, 7 Dec). Removed from `coach_core/lib/rules/`: the rule engine, rule table, base programmes and emphasis rules, the intake questionnaire and response types, the red-flag gate and the generated programme; also `OrientationTally`, the stored-programme and session types in `history_records.dart`, the session-keyed set progression, `assets/programme/intake_questions.json` (the last shipped red-flag questions) and their tests, including the property tests of PR #12. What stays: per-exercise set progression (D30), `ContentStatus`, and the exercise catalogue, now `ExerciseCatalogue` read from `assets/programme/exercise_catalogue.json` (name, dosage and rest only). The code before removal is tagged `programme-engine-final` so the report can cite the evidence behind O5 and NF-7 (PRs #6, #12). Supersedes D43(c); amends D40 | Agreed 7 Dec (developer's decision) | The shipped codebase holds only what the app uses, so a reader does not find a feature that is not there, and no shipped asset carries red-flag questions that D41 removed. Trade-off for the report: **the IR's personalised-recommendation objective is no longer met in any form**; D40 had kept it in small form through "Not sure where to start?", and the app now offers no recommendation of what to do. Stated as a limitation, with IR objective 2 restated again |
| D48 | **The app is named Formly** (developer's decision, 7 Dec). Display name only: the home app bar, the app title, the iOS display name, the Android label, the developer tools title and the camera-permission help text. Code identifiers stay: the Dart package `posture_coach`, the iOS bundle id and `CFBundleName`, the Android `applicationId`, the repository and the database file `posture_coach.db` (changing them breaks signing or loses stored data). Historical mentions of "Posture Coach" (decision log, design canvas name, spikes) stay as written | Agreed 7 Dec (developer's decision) | Since the posture check was removed (D39, D43) the app never measures posture, and the copy guard blocks posture-improvement claims (D32), so a name promising posture coaching came close to that claim. "Formly" names what the app does: exercise form coaching |
| D49 | **Dates for the end of the project** (developer's decision, 7 Dec): submission is **16 Dec 2026** (was about 18 Dec), and a **final sprint**, a refactor of the UI and of selected core logic agreed with the developer item by item, ends on **13 Dec 2026**. Amends D35: these are the only two fixed dates; the stages in 11.1 keep their order, and UAT (O4) still runs last, on the app as it stands after the sprint | Agreed 7 Dec (developer's decision) | The submission date changed. Trade-off: 3 days remain after the sprint for device checks (stage 4), UAT (stage 5) and the report (stage 6), unless those run alongside the sprint |
| D50 | **REHAB24-6 and the developer's takes as data for new exercises.** (a) Held-out test data for the existing cues and rep levels: all 10 subjects are held out, since those cues were tuned on the developer. (b) Tuning and held-out data for new exercises, split by subject as the pre-registration says (`docs/evaluation/rehab24-6-plan.md`), together with the developer's own iPhone takes recorded in recording mode (D10). (c) Landmarks come from MediaPipe Pose run offline on the dataset videos. Mocap joints are used only as the O1 reference. (d) Labels are correct or incorrect per rep, so a cue's "positive" reps are the incorrect ones. Its catch rate is a lower bound, because some incorrect reps have a different mistake. Its false-cue rate on correct reps is reported as it is. (e) The developer spot-checks about 10 flagged reps per exercise against the video. (f) Dataset files and derived landmark streams never enter the repository. Amends D21 and D26 (thresholds from the developer only) and D43(i) (demonstrations from the developer's own rep) for the new exercises | Agreed 7 Dec (developer's decision); the supervisor approved using REHAB24-6 (developer, 7 Dec) | Ten subjects with per-rep labels and motion capture give new exercises more than one body to tune on, and give O1 a stronger reference than a goniometer. Dataset: Černek, Sedmidubský, Budíková, *REHAB24-6: Physical Therapy Dataset for Analyzing Pose Estimation Methods*, SISAP 2024 (doi 10.1007/978-3-031-75823-2_2; data doi 10.5281/zenodo.13305826), CC BY-NC 4.0. Limitations for the report: MediaPipe is not ML Kit, and the dataset's cameras, distance and mocap suits differ from the app's setting (measured by the D6 gate) |
| D51 | **Formly is for people with a plan; everything is a routine.** **Target user:** an adult who already knows which exercises to do, from a physiotherapist, a coach or their own plan, and wants the app to coach their form. The app does not choose exercises for anyone. **Library:** coached exercises only, filterable by body part. There are no uncoached or self-paced items, apart from the split squat's right leg (D29, D53). **Three ways to use it:** a single exercise, a custom routine (built from library exercises, each with its own dose), or a preset routine (2–3, drafted by Claude and approved by the developer). **One runner:** a single exercise is run as a one-step routine. **During a run** the user can skip an exercise, end the routine early, and pause (a pause button, or leaving the app). Closing the app ends the run as unfinished. The order can be changed before starting. **Change-over:** a screen between exercises shows what is next, the rest countdown and, when the camera view changes, how to turn. **History** has two views with a toggle: routine runs, and exercises. **Navigation:** a bottom tab bar (Home, Exercises, History). Supersedes D40 and D43(b) (home by body part, the user picks one exercise at a time) and the target user in section 3 | Agreed 7 Dec (developer's decision). **The supervisor is told about the change of target user** | Trade-off for the report: the app now serves people who already have a plan, not people looking for what to do; this follows D47 (no recommendation). Routines let a user run the plan they were given in one go instead of one exercise at a time |
| D52 | **The user sets the dose; levels and the set offer are dropped.** **Dose:** each exercise in a routine has a dose set by the user: sets; reps per set, or hold time for a hold; and rest between sets. Defaults come from the catalogue. **Limits:** sets 1–5, reps 1–30, hold 5–60 s, rest 0–180 s in 15 s steps. These are input limits to stop mistakes, not clinical advice. They contain the ranges in `docs/content/dosage-research.md` (ACSM 2009: 8–15 reps and 1–3 sets for novices, rest under 1 min for endurance sets; Garber et al. 2011: 10–30 s holds, 30–60 s for older adults, 2–3 min rest for loaded strength sets), so any dose from those sources can be entered; the catalogue defaults stay inside them. **Rest between exercises** in a routine is the next exercise's rest time. **Dropped:** D30's 1-set start and 2-set offer, RE-6, and the dropped spec's levels (the earlier v0.5 spec's D51, never added to this log). The "How did that feel?" question is removed from the set summary, since nothing uses it any more; ratings already stored stay readable. **Kept:** the per-exercise stop note (D30) | Agreed 7 Dec (developer's decision; limits approved by the developer, 7 Dec) | A user with a plan already has a dose; the app's job is to coach it, not to set it. Form cues, clean reps and camera results never change a dose (NF-6). Trade-off: the limits are wider than the published novice ranges, so a user can enter a dose outside them; the stop note and disclaimer still apply |
| D53 | **Exercise scope.** New exercises are added if they can be coached from one camera view at 2–2.5 m with ML Kit landmarks, including floor exercises (for example a push-up from the front, using shoulder drop as the rep driver and a left–right shoulder-height difference for leaning). Equipment-based exercises stay out of scope. **Order:** squat first, then exercises from REHAB24-6 and other common coachable exercises as time allows (arm raise from a W to a V, push-up, standing hip abduction). Each new exercise is tuned and held-out tested (D50) before it ships. **Per-side exercises** are coached on camera on both sides, except the split squat's right leg, which stays self-paced (D29) until its coachability test passes (D43(k), M13). Amends D26 (two exercises only) and the out-of-scope line on floor exercises | Agreed 7 Dec (developer's decision) | A library of two exercises cannot hold a plan. The rule is "coachable from one view", not "standing", so a push-up from the front qualifies and an occluded side-on floor exercise does not |
| D54 | **Visual design v2** (replaces D45's B3). **Palette:** monochrome (white pages, soft grey rows, near-black ink), with one blue accent (#2B59D6) for progress, selection and today, and a pale blue tint (#EAF0FD) behind the main figure and the Home routine card. Main buttons are black. **Type:** Inter for the interface; Newsreader (OFL) for exercise and routine names, notes and the safety text. Space Grotesk is dropped. **Layout:** a floating black tab bar; borderless grey rounded rows; stick figures drawn from the demonstration clips; phone-size screens where only lists scroll. **Kept from before:** amber still marks a rep with a form cue, by shape as well as colour; there is no red or green for form (NF-6, NF-8); the live coaching screen stays dark. NF-14 still applies (contrast at least 4.5:1, one theme) | Agreed 7 Dec (developer's decision; mockups approved in `docs/design/v0.5-mockups/`) | The routine flow needs new screens (tab bar, builder, change-over, routine summary), so the theme is redone once for all of them. Style reference: the Dribbble shot "Nutrition App UI – DailyMe", style only; no layouts or assets copied |
| D55 | **Tab bar colour** (amends D54's "floating black tab bar"). The floating tab bar is **white** (`#FFFFFF`) with a 1 px light grey edge (`#E3E5E8`); unselected icons and labels are ink (`#0C0D10`, weight 400); the selected tab stays a blue pill (`#2B59D6`) with a white 600-weight label, so selection is shown by shape and weight as well as colour. Everything else in D54 stands. Built in sprint module U2 | Agreed 8 Dec (developer's decision, option B of four drawn: black, white with a hairline, white with a darker edge, grey) | A lighter bar suits D54's white pages and grey rows. Contrast: ink on white about 19:1, white on the accent about 6:1 (NF-14). Watch on the iPhone: a white bar on a white page relies on its hairline, so a soft shadow may be added at U2's device check if the bar does not stand apart from content scrolling under it |
| D56 | **One font: Manrope** (amends D54's type line). Manrope (OFL, Google Fonts' variable font) for all text: headings, exercise and routine names, notes, the safety text and the live numbers. Inter and Newsreader are removed with their licences. Names use weight 600 with tight letter spacing; notes and body text 400. Built in sprint module U2 | Agreed 8 Dec (developer's decision, from six options drawn on the same sample screen: Inter with Newsreader, Inter only, Manrope, Plus Jakarta Sans, DM Sans, Figtree) | One font is simpler to read mid-workout and to keep consistent; Manrope's rounded, sporty letters suit a coaching app and its numbers read strongly from 2 m. Trade-offs: the serif's calmer note voice is lost (the safety advice wording and its visibility are unchanged); Manrope is wider than Inter, so long names wrap sooner and the large-text layouts must be re-checked. Before it ships, U2 confirms Manrope has tabular figures for the rep count and countdowns |
| D57 | **History: single exercises in the Exercises view only** (amends RO-6's acceptance and D51's "each run as a routine" for History). A single exercise started on its own (RO-1) is still run and stored as a one-step run (D51), and a stored run now says so (`single`, schema 12). History's Routines view lists only routine and preset runs, and only those with at least one saved set (developer's decision of 9 Dec, PR #83: hidden, not deleted). Every exercise done, alone or in a routine, is in the Exercises view (HE-1). Home's week strip and session count still count single exercises (R4), since D59 only once they have a saved set. Runs stored before schema 12 are taken as single if they have one step, no routine (or a deleted one) and no preset, and are named after that step's exercise; a deleted one-step routine so named is the one false match, and only leaves the Routines view | Agreed 9 Dec (developer's decision, after the trade-offs: a stored run type over a name-based guess, which would hide a one-step routine named after its exercise) | A run started from the Exercises page is an exercise to the user, not a routine; listing it among routines read oddly, and the Exercises view already holds its sets |
| D58 | **Hands-free voice commands** (amends the "pose estimation is the only ML component" rule in `CLAUDE.md`; the rest between sets of M9 and R3; RO-4's change-over countdown and the rest ring of mockup `ChangeOver.html`, which now frames the figure only; and the sprint rule "no new package dependency in the app", for `speech_to_text` only). (a) **Input only:** the phone's own speech recognizer (iOS `SFSpeechRecognizer` through `speech_to_text`, with on-device recognition required) turns what the user says during a run into words; a fixed phrase table in `coach_core` (`matchVoiceCommand`, rule-based) turns the words into a command. Speech never judges form, never changes a dose (D52) and never recommends anything (D47). Nothing heard is stored or sent (NF-4); the NF-4 guard allows `speech_to_text` only in the listener, and only with `onDevice: true`. A phone that cannot recognise on the device gets no voice commands. (b) **Commands:** "I'm ready" (and "let's go", "continue", "carry on", "start"): starts what the screen is waiting for (the change-over starts coaching with no setup step, since the phone is propped; the setup step; the second side; the rest on a summary) and resumes a paused run, carrying on counting if the pause sent the set back to setup; "pause" (and "take a break", "hold on"): pauses the run (R3); "add 30 seconds" (any number of seconds or minutes, "another minute", "more rest"): lengthens the rest showing, up to 180 s left. A negation just before ("not ready", "don't pause") cancels the word. Skip and end stay buttons in v1; there is no spoken "it hurts" (the stop note stays on the exercise screen, the last set summary and the routine summary). (c) **Rest on the summary:** the rest between sets runs on the set summary as soon as it shows, and the next set starts when it ends (no "Rest before set N" tap, no rest screen); the last set summary of a routine step counts down the next step's rest the same way, then the change-over shows without a countdown. So that summary, with its stop note, moves on by itself when the rest ends (the stop note is still on the routine summary and the exercise screen; accepted by the developer, 10 Dec, after review). Start now and "I'm ready" end a rest early. Routines and single exercises alike. (d) **Asked once:** the first run asks "Use voice commands?"; yes asks iOS for the microphone and speech recognition; the answer is kept and changed with a switch on the pause sheet. It listens only while a run shows and the app is in front, and ignores what it hears while the app itself speaks. Spoken confirmations ("Paused.", "Rest extended by 30 seconds.") use no command words. Three coaching lines hold command words ("Start", "Carry on", "I will start when I can see you"); all are said only on the live step, where "I'm ready" has nothing to start (noted 11 Dec). Voice does not act behind a dialog except to pause. The app keeps one text-to-speech engine for coaching and replies. (e) iOS only for now (D36); Android gets no listener. | Agreed 10 Dec (developer's decision: voice control approved, D58 and the guard change approved, ask once, summary with the rest running, the three commands) | The app is used with the phone propped 2 m away; every tap between sets meant walking to the phone. Voice makes a routine run hands-free without adding any ML that judges the user |
| D59 | **Polish pass before the freeze** (amends HE-1 and D57's Home note; decided one by one with the developer, 10 Dec, PRs #85, #86, #88, #89). (a) **A set stopped before anything was done is not saved** for an exercise without sides: no rep and no hold time (`ExerciseSummary.nothingDone`, `CompletedSet.isEmpty` in coach_core). Its summary says "Stopped before the first rep" (or "the hold") and "Nothing was counted, so this set is not saved"; the stop note stays (D30). The entry starts with the first set that has something done. **Per-side sets (split squat) are stored as before** (D29, M10), so a left side with no reps is still saved. (b) In a routine, a step with nothing stored ends as **"Skipped"**, as when every save fails; no new run outcome. (c) **Home counts a run** (week strip, session count, the card's "Last done") **only once it has a saved set**, the same rule as History's Routines view (`shownInHistory`, #83); before this Home counted every finished run. (d) Home's card reads "Last done today" for a run on the clock's day. (e) **About** shows the version, rows that open "Safety advice" (the disclaimer's text word for word, D43) and "Privacy" (camera frames never stored or sent, NF-4; records stored on the phone and never sent), and credits: Manrope, Google ML Kit, and Flutter's open-source licences page. It still fits one 390 × 844 screen (U3), so its pages are separate. (f) **App icon and launch image**: an ink stick figure in a wall-slide pose on white, chosen by the developer from drawn options. The D44 wording "N of M reps without a form cue" is kept | Agreed 10 Dec (developer's decisions, each asked: "don't save it", "wall slide-style only", "keep Skipped", "count only saved runs", "rows open sub-pages", the icon) | From an iPhone walk-through of the app (10 Dec): History and the Exercises tab were full of "0 reps" and "no reps counted" from sets stopped at once; About held one credit; the icon was Flutter's. Per-side sets were left alone because their storage tests (D29, M10) use empty sets and rewriting them was not worth the risk three days before the freeze |

## 1. Introduction

Formly (D48) coaches the form of people who already know which exercises they need to do, from a physiotherapist, a coach or their own plan (D51). The user runs a single exercise, a routine they built, or a preset routine, each at a dose they set (D52); the app coaches it live on the phone with a skeleton overlay, voice cues and rep counting, and saves each run to an on-device history. It never chooses exercises or doses for the user.

**Positioning.** The app is a preventative self-management tool. It does not diagnose, treat or replace a health professional, and it never grades the user's posture or body. It does not screen users: the disclaimer advises checking with a doctor or physiotherapist before starting any new exercise programme and stopping if an exercise causes pain, dizziness or feels wrong (D41, D43(g)), and every exercise repeats the stop note (D30).

**Core contribution.** Transparent, rule-based, on-device exercise coaching on a standard smartphone, evaluated against recorded, labelled reps. Research question (reframed 20 Nov, D26): *how accurately can a single phone camera count reps and detect selected, visible form deviations during wall slides and split squats?*

### Definitions

| Term | Meaning |
| --- | --- |
| Body part | A group of exercises, used as a filter on the Exercises tab: "Shoulders and upper back" or "Hips and legs" (D43(b), D51) |
| Exercise entry | One run of one exercise (its sets, reps, form cues, any self-reported side, and a feel rating on entries stored before D52), saved as its own History entry (D43(e)) |
| Routine | An ordered list of library exercises, each with a dose; a single exercise is run as a one-step routine (D51) |
| Dose | Sets; reps per set, or hold time for a hold; and rest between sets, set by the user within the D52 limits |
| Routine run | One run of a routine, with each exercise marked done, partly done or skipped (RO-4) |
| Form rule | A deterministic condition on joint angles or landmark positions that flags a form error |
| Cue | The visual highlight and spoken message triggered by a form rule |
| Landmark | One of the 33 body points returned by the pose model |
| Rep | One completed movement cycle, detected from angle thresholds |

## 2. Scope

Version 1 covers a library of coached exercises grouped by body part: the wall slide and split squat (D26), plus new exercises that pass their held-out test (D50, D53). The user chooses the exercises and their doses (D51, D52).

**In scope**

- Disclaimer with safety advice (ON-1) and a camera-privacy note before the first camera use (ON-3)
- A bottom tab bar (Home, Exercises, History); the Exercises tab lists the library, filterable by body part (HO-1); an exercise screen with setup steps, a learn note, a demonstration, its dose and Start (HO-2)
- Custom routines, 2–3 preset routines, a routine runner with change-over, skip, end early and pause, and a routine summary (RO)
- Camera setup guidance and framing checks before and during each set (PP)
- Live pose-based form coaching: skeleton overlay with an optional skeleton-only privacy mode, target guide, joint highlight, spoken cues and rep counting (FC)
- Sets with a rest between them and a set summary, at the dose the user sets (D52)
- History stored on the device, with routine runs and exercises as two views, and "Delete all my data" (HE-1, HE-3, RO-6)

**Out of scope**

- Diagnosis, root-cause identification, or claims of treating pain
- Measuring or grading the user's posture (D39)
- Intake questionnaires, red-flag screening, generated programmes and recommending what to do (D40, D41, D47)
- Camera-based screening (FMS or similar) as a decision input
- Users with red flags, acute injury or post-surgical rehabilitation (the disclaimer advises them to see a professional; the app does not screen, D41)
- Exercises needing equipment (bands, weights, benches), and any exercise that cannot be coached from one camera view at 2–2.5 m (D53)
- Machine-learning recommendation or adaptation
- Accounts, cloud sync, clinician dashboard, multi-language, wearables

**Future work**

- Physiotherapist dashboard that assigns programmes and reviews sessions
- Optional cloud sync (Supabase)
- More exercises beyond the sprint's; two-way voice interaction
- Coaching the split squat's right leg (on hold, D43(k)); the rear camera (D14)
- Adaptive progression from exercise history

## 3. Users and operating environment

The primary user is an adult who already knows which exercises to do, from a physiotherapist, a coach or their own plan, and wants the app to coach their form (D51). The app does not choose exercises for anyone. This replaces the earlier target user, a sedentary adult with a self-noticed postural concern looking for what to do (D40).

| User | Description | Served in v1? |
| --- | --- | --- |
| Adult with a plan | 18+, has a list of exercises and doses from a physiotherapist or coach, or their own plan; can do basic bodyweight movements | Yes, primary |
| Self-trained gym-goer | Trains without a coach and has their own routine; wants correct form | Yes, secondary |
| Adult looking for what to do | Has no plan and wants the app to choose exercises | No: the app does not recommend (D47, D51) |
| Person with pain red flags, acute injury or post-surgery | Needs professional assessment | No: the disclaimer advises seeing a professional first; the app does not screen (D41) |
| Under 18 | Outside the ethics-approved population | Not targeted; there is no age check (D43(d)) |

**Operating environment**

- iOS and Android phones from one codebase (checked on an iPhone; Android deferred, D36); reference floor of a 720p, 30 fps camera and about 4 GB RAM
- Indoors, phone propped upright about 2 to 2.5 metres away, front camera only (D14); each exercise's setup steps say what must be in the picture
- Camera view per exercise, shown before starting (for example front for the wall slide, side for the split squat with the leading foot nearest the camera, D15); in a routine, the change-over says how to turn when the view changes (D51)
- Works fully offline after installation

## 4. User flow

```mermaid
flowchart TD
    A[Disclaimer with safety advice, first use only] --> T[Tab bar: Home, Exercises, History]
    T --> X[Exercises tab: library by body part]
    X --> E1[Exercise screen: setup steps, learn note, demonstration, dose, Start]
    E1 -- single exercise, a one-step routine --> O
    T --> HM[Home: my routines and presets]
    HM --> B[Routine builder: add exercises, set doses, order]
    B --> HM
    HM --> O[Routine run starts; order can be changed first]
    O --> S[Camera-privacy note on the first Start, then camera setup guidance]
    S --> F{Required landmarks in frame?}
    F -- No --> S
    F -- Yes --> G[Live coaching: skeleton, target guide, cues, reps; pause, skip, end]
    G --> H[Set summary: rep row and cued reps, stop note]
    H --> J{More sets?}
    J -- Yes, rest runs on the summary, camera off --> F
    J -- No --> K{More exercises?}
    K -- Yes, next rest runs on the summary --> C[Change-over: what is next, how to turn] --> S
    K -- No, single exercise --> Z[Run ends on the set summary]
    K -- No, routine --> M[Routine summary: exercises done, sets, reps, reps without a form cue, stop note]
    M --> HI[History: routine runs and exercises]
    T --> HI
```

The user picks every exercise and dose (D51, D52); a single exercise runs as a one-step routine with no change-over, and its run ends on the final set summary, with no routine summary (RO-1). During a run the user can pause (a button, or leaving the app), skip an exercise or end the routine early; closing the app ends the run as unfinished (RO-4). For the split squat, the coached left side is followed by a self-paced right side the user confirms with Done or Skip (D29); other per-side exercises are coached on both sides (D53, R6 in the sprint spec). The run is saved to History as it goes (HE-1, RO-4).

## 5. Functional requirements

Priorities use MoSCoW: M = Must, S = Should, C = Could. Every Must has a testable acceptance criterion.

### 5.1 Onboarding and safety (ON)

| ID | Requirement | Pri | Acceptance criterion |
| --- | --- | --- | --- |
| ON-1 | *(Amended by D43(g), M8.)* Show a disclaimer before first use: the app does not diagnose or treat any condition and does not replace a health professional; check with a doctor or physiotherapist before starting any new exercise programme; stop if an exercise causes pain, dizziness or feels wrong; go at your own pace. The user must accept ("I understand") before continuing | M | No screen past the disclaimer is reachable without acceptance; the acceptance is stored and survives a restart |
| ON-3 | Explain that camera frames are processed on the device and never stored or sent (true for every normal build; evaluation participants get a separate consent form, see 8.1) | M | Explanation shown before the camera permission request |
| ON-4 | Request camera permission only when first needed; handle denial gracefully | M | Denial shows how to enable it; app does not crash |

ON-2 (age check) was removed by D43(d).

### 5.1a Home and exercise screen (HO)

Added with M8 (D40, D43(b), D42; IDs agreed with the developer, 5 Dec); rewritten for the tab bar and doses (D51, D52).

| ID | Requirement | Pri | Acceptance criterion |
| --- | --- | --- | --- |
| HO-1 | *(Rewritten for D51.)* A bottom tab bar (Home, Exercises, History) is on every screen outside a run; each tab keeps its own stack. Home shows the user's routines and the presets (RO-2, RO-3) and opens About. The Exercises tab lists every library exercise, with filter chips for All and each body part from the home catalogue, in its order. Each row shows the name, default dose, camera view, a figure and a "Last time" line. The "Last time" line reads the exercise's latest stored entry, finished or not: the date it started and its coached reps with no form cue out of all coached reps, for example "Last time: 6 Dec · 9 of 10 reps without a form cue" ("no reps counted" if it had none; the self-reported side of a per-side exercise has no reps and is not counted, D29); "Not done yet" if the exercise has no entry. Counts only, never a grade (NF-6, D44) | M | Every exercise in the home catalogue is reachable from the Exercises tab, under All and under its body part; an exercise not in the catalogue, or without coaching data (D16), cannot be opened. Switching tabs keeps each tab's stack. The "Last time" line follows the latest entry, updates after a run is saved, reads "Not done yet" after "Delete all my data", and is part of the row's screen-reader label |
| HO-2 | *(Rewritten for D51, D52.)* The exercise screen shows the exercise's name, camera view and body part, its demonstration, its setup steps and learn note (what it works, what the cues watch for), the stop note (D30), its dose with Change (a dose sheet within the D52 limits, with Reset to the catalogue default), Add to routine, and Start, which runs that exercise at the dose shown (RO-1) | M | Start reaches coaching for that exercise at the dose shown; the dose sheet cannot go outside the D52 limits; the stop note is visible without any tap; Add to routine adds the exercise with that dose to a chosen or new routine |

### 5.1b Routines (RO)

Added for the final sprint (D51, D52; `docs/sprint-spec-v0.5.md`).

| ID | Requirement | Pri | Acceptance criterion |
| --- | --- | --- | --- |
| RO-1 | Any library exercise can be started on its own with a dose the user sets (D51, D52) | M | Start on the exercise screen coaches that exercise at the dose shown; the dose stays within the D52 limits |
| RO-2 | The user can create, rename, edit and delete routines: add library exercises, set each one's dose, remove them and change their order | M | A saved routine reopens with the same exercises, order and doses; deleting it removes it and keeps its past runs in History |
| RO-3 | 2–3 preset routines ship with the app as data (RE-3) and can be started like a custom routine | M | Each preset lists only exercises that ship; one with a missing exercise is not shown |
| RO-4 | *(Amended by D58: the rest counts down on the set summary, not the change-over.)* A routine run coaches each exercise in order at its dose, with a change-over screen between exercises (what is next, rest countdown, how to turn when the camera view changes); the user can skip an exercise, end the run early and pause; leaving the app pauses; closing the app ends the run as unfinished | M | Each case is reached in a widget test and on the iPhone; the run is stored with each exercise marked done, partly done or skipped |
| RO-5 | A routine summary shows exercises done out of the total, sets and reps, the reps without a form cue per exercise, and the stop note | M | Counts match the stored run; no grade or score (NF-6) |
| RO-6 | History shows routine runs and exercises, with a toggle between the two views | S | *(Amended by D57.)* The Routines view lists routine and preset runs with at least one saved set; the Exercises view lists every exercise done, alone or in a routine; "Delete all my data" empties both |
| RO-7 | The order of a routine can be changed just before it starts | S | A changed order is used for that run and can be saved to the routine |

### 5.2 Intake questionnaire (IQ): removed

IQ-1 to IQ-5 (concern regions, red-flag questions, session time, emphasis questions, retaking intake) were removed by D40, D41 and D47: the user picks exercises, and the safety advice is in the disclaimer. The code is at tag `programme-engine-final`.

### 5.3 Content and dose (RE)

RE-1, RE-2, RE-4 and RE-5 (generated programme, reasons, session-time trimming, rule-table version) were removed with the generated programme (D40, D47; code at tag `programme-engine-final`).

| ID | Requirement | Pri | Acceptance criterion |
| --- | --- | --- | --- |
| RE-3 | Store rules and exercise content as data, separate from code | M | Adding an exercise needs no change to engine code |
| RE-6 | *(Replaced by D52: the user sets the dose; the 1-set start, the 2-set offer and the "How did that feel?" question are removed. Was: start every exercise at 1 set and offer 2 sets after a run rated Too easy or About right, D30.)* | – | Lapsed |

### 5.4 Camera setup and pose pipeline (PP)

| ID | Requirement | Pri | Acceptance criterion |
| --- | --- | --- | --- |
| PP-1 | Before each exercise, show the required camera view (side or front) and placement guidance | M | Guidance screen appears for every exercise |
| PP-2 | Start coaching only when all landmarks the exercise needs are visible with sufficient confidence | M | Coaching does not start while a required landmark is below the confidence threshold |
| PP-3 | Smooth landmarks over time (EMA) before computing angles | M | Unit tests show reduced frame-to-frame angle variance on recorded fixtures |
| PP-4 | Compute joint angles from landmark triples | M | Angle function matches hand-calculated values on test vectors |
| PP-5 | Pause coaching and prompt the user when they leave the frame | M | Leaving the frame for longer than a set time pauses rep counting and cues |
| PP-6 | Warn when conditions are poor (low light, low average confidence) | S | Warning shown when average confidence stays low for a set period |

### 5.5 Live form coaching (FC)

| ID | Requirement | Pri | Acceptance criterion |
| --- | --- | --- | --- |
| FC-1 | Draw a skeleton overlay on the live camera view | M | Overlay aligned with the body in portrait (D23) |
| FC-2 | Evaluate each exercise's form rules every frame | M | Rules fire on recorded fixtures that contain the target error |
| FC-3 | Require a rule to hold for a minimum duration before cueing, to avoid flicker | M | No cue fires from a single-frame spike in fixtures |
| FC-4 | On a form error, highlight the offending joint and speak a short corrective cue | M | Visual and audio cue both triggered for each fired rule |
| FC-5 | Limit cue repetition and speak only the highest-priority cue at a time: per rep for rep exercises (D34), by a cool-down per rule for holds | M | No more than one cue spoken at once; a rep exercise speaks at most one cue per rep and corrects every faulty rep, in the shorter form after the first in a row (D38); a hold cue is not repeated within its cool-down |
| FC-6 | Count reps for dynamic exercises and time holds for static ones | M | Rep count matches manual count on fixtures |
| FC-7 | Record per-rep whether any form rule fired | M | Session record holds rep-level correctness |
| FC-8 | Allow audio cues to be muted | S | Toggle persists across sessions |

### 5.6 History, education and extras (HE)

| ID | Requirement | Pri | Acceptance criterion |
| --- | --- | --- | --- |
| HE-1 | *(Amended by D43(e), M8, D59.)* Save each exercise done as its own entry: exercise, date, sets, reps, holds, form errors, the self-reported other side (D29) and, for entries stored before D52, the feel rating. A set of an exercise without sides stopped before its first rep or hold is not saved (D59) | M | A finished exercise entry appears in history after app restart |
| HE-2 | Show instructions and a "why this exercise" note for every exercise | M | Each exercise in content has both fields filled |
| HE-3 | Let the user delete all their data | M | *(Amended by D40, M8.)* After deletion, history, set levels (until R2 removes them, D52) and settings are empty, and the disclaimer shows again. Since the sprint, routines and routine runs are cleared too (sprint spec R2) |

HE-4 (export) was cut by D23 and HE-5 (posture check) by D39 and D43.

## 6. Non-functional requirements

Numeric targets marked *provisional* are engineering targets, set before measurement; they are revised after measurement, not treated as clinical thresholds.

| ID | Category | Requirement | Target / check |
| --- | --- | --- | --- |
| NF-1 | Performance | Pose processing rate on the reference device during coaching | ≥ 20 fps sustained (*provisional*) |
| NF-2 | Performance | Delay from a form error held for its minimum duration to the cue starting | ≤ 500 ms (*provisional*) |
| NF-3 | Accuracy | In-plane joint angle error against a reference (goniometer or annotated video) | Mean absolute error reported per joint; ≤ 10° (*provisional*) |
| NF-4 | Privacy | No camera frames or microphone audio stored or transmitted; all pose processing and voice-command recognition on device (D58). Only the recording mode in 8.1 may store data, and it is absent from normal builds | Verified by code review, no network permission use during coaching, and a check that a normal build contains no recording code path. Automated: architecture guard tests (`test/architecture/`) run in CI and the pre-commit hook |
| NF-5 | Privacy | All user data stored locally and deletable by the user | HE-3 passes |
| NF-6 | Safety | No screen, cue or report claims a diagnosis, cause or cure | Copy review before each release, backed by an automated copy guard over the content assets and app strings |
| NF-8 | Usability | Usable by a first-time user without help | UAT task completion with 3 participants (D21); System Usability Scale deferred |
| NF-9 | Usability | Coaching usable without looking at the screen | Every cue has an audio form |
| NF-10 | Maintainability | Pure Dart logic (angles, smoothing, rules, rep detection) is unit tested | Tests run in CI on every push and in the pre-commit hook |
| NF-11 | Maintainability | Rules and content editable without code changes | RE-3 passes |
| NF-12 | Portability | Runs on Android and iOS from one Flutter codebase | Smoke test on one device per platform |
| NF-13 | Reliability | App recovers from camera interruption (call, backgrounding) without losing the run in progress | Manual test |
| NF-14 | Usability | Consistent, accessible visual design (D46): one theme for every screen, from the tokens in `docs/visual-design-spec.md`; no red or green for the user's form; text contrast at least 4.5:1 (3:1 for meaningful lines and shapes) | Automated: token contrast test and no-colour-literals guard (`test/app/theme/contrast_test.dart`, `test/architecture/colour_literal_guard_test.dart`); fonts and look checked on the iPhone |

NF-7 (red-flag routing cannot be bypassed) was superseded by D41; its evidence (PRs #6, #12) stays at tag `programme-engine-final`.

## 7. Exercise and form-rule content

Exercises, form rules, cue text, learn notes, the home catalogue and the exercise catalogue are versioned JSON assets (RE-3). Each exercise file holds the setup steps, the rep or hold definition, the form rules, the cue text, the History labels and the learn note; the exercise catalogue holds name, dosage and rest.

### 7.1 v1 exercises (D26; no physiotherapist review, D21)

Chosen because they train muscle groups used in published exercise programmes for the two body parts and can be coached by camera: standing, bodyweight, with visible joint angles. No single exercise here has been shown to change posture on its own; see `docs/content/exercise-evidence.md` (D32).

| Exercise | Body part | Camera view | Rep driver | Form cue | Not coached |
| --- | --- | --- | --- | --- | --- |
| Wall slide | Shoulders and upper back | Front | Wrist height above the shoulders, in shoulder widths | Uneven elbow height (`uneven_elbow_height`) | Short range: no measurement separates half reps (`partial_range` disabled, D44); wall contact is not visible |
| Split squat | Hips and legs (general hip and leg strengthening, D32) | Side, leading foot nearest the camera (D15) | Near-side knee angle | Partial depth (`partial_depth`) | Trunk lean (`trunk_lean` disabled: not measurable from the side, D26); the right leg is self-reported (D29) |

Dropped candidates: push-up plus and glute bridge (D22), standing W-pull and half-kneeling hip flexor stretch (D26), chin tuck (D43(j)).

### 7.3 Form rule schema

Each form rule is one data record: exercise id, movement phase, measurement (angle or landmark relation), comparator, threshold, minimum duration, cue text, priority, and source (the developer's baseline or a cited reference, D21). A threshold stays empty until it is set from the developer's tuning takes (D26, D33) or literature; a rule without one is disabled, never given a guessed value.

### 7.4 Rep detection and rule engine (D12)

- **Driver measurement and phases.** Each exercise names one driver measurement (e.g. the near-side knee angle for split squat). A rep is one pass through the phases top → descending → bottom → ascending → top. Hold exercises instead run a timer while an "in position" condition holds.
- **Hysteresis.** Separate top and bottom levels with a gap, applied to EMA-smoothed values, so jitter cannot double-count a rep.
- **Minimum excursion (optional, `minExcursion`).** A rep also has to move at least this far each way, in driver units: down from the top-phase peak before it to its deepest value, and back up from there before leaving the top again. It stops jitter that crosses both levels, or a lowering into a held position, from counting when the levels must sit close together (split squat, 29 Nov 2026). Like the levels, a provisional rep-detection setting with a source.
- **Rep thresholds** only decide when a rep happened, not whether it was correct. They are engineering settings taken from the developer's baseline fixtures, marked provisional, with a source field.
- **Measurement types in code, combinations in data.** Code provides a fixed set: joint angle, segment tilt from vertical, vertical offset between two joints, and left–right difference. Exercise files combine them; only a new kind of measurement needs code.
- **Scale-free distances.** Distances are divided by a body-size reference (shoulder width in front view, torso length in side view), never used as raw pixels.
- **Side views.** The near side is fixed at setup (PP-1 tells the user which side faces the camera, and for split stances which foot leads), and rules refer to the near side. A plausibility check marks implausible frames as not measurable, because likelihood does not catch left/right swaps. A swap only renames landmarks, so the check uses ML Kit's relative depth: the near shoulder and hip must be closer than the far ones. z is used only for this check; angles and distances stay 2D. (A facing-direction check was tried first; it cannot see swaps and rejected many good frames.)
- **Form rule record** (extends 7.3): id, exercise, evaluation, active phases, measurement, comparator, threshold, minimum duration (FC-3), cool-down (FC-5), priority, cue id, joints to highlight (FC-4), status (`provisional`, `reviewed` or `not_measurable_in_view`) and source. A rule with no threshold is disabled; it is never given a guessed value.
- **Evaluation.** `frame` rules are checked every frame in their active phases and fire after the minimum duration. `repMinimum` and `repMaximum` rules check the lowest or highest value over a rep's active frames once, when the rep completes; this is for depth and range, which are facts about the whole rep.
- **Per-rep correctness (FC-7).** A rep is flagged if any rule fired during it, recording which rules.
- **Files.** One JSON file per exercise (rep definition and rules), all under one form-rule table version. The exercise catalogue has its own version (`catalogueVersion`).

## 8. Data requirements and storage

All data lives on the device (D3, agreed). In normal builds no camera frames or landmark streams are persisted; only exercise entries (counts and the rule ids that fired per rep) and settings are kept (recording for testing and evaluation: 8.1).

| Entity | Key fields | Notes |
| --- | --- | --- |
| ExerciseEntry | id, exercise id and name, started, finished (empty while the run is open), feel rating (no longer asked after D52; older ratings stay readable) | One per exercise run (HE-1, D43(e)) |
| Set | entry, position (1 or 2), started, finished, hold time, coached side | Stored when the set ends |
| Rep | set, number, completed time | Per-rep correctness (FC-7) |
| FormEvent | set, rep number, rule id, in rule order | Which rules fired on a rep |
| OtherSide | set, side, done | Self-reported side of a per-side exercise (D29); Skip is stored as not done |
| SetLevel | exercise id, sets (1 or 2), the entry the offer was answered after | D30, RE-6; no row means 1 set. Dropped by D52; stays until the sprint's R2 and R3 remove it |
| Settings | disclaimer accepted, camera-privacy note seen, privacy mode | `shared_preferences` (D24) |

### 8.1 Recording for testing and evaluation (D10)

The rules above apply to every normal build. A separate recording mode exists only for development and evaluation:

- **Off in normal builds.** Enabled only by a build-time flag; a normal build has no way to turn it on. A visible indicator shows whenever recording is active.
- **Landmark fixtures.** Landmark streams (no images) recorded from the developer only (participants are never recorded, D23), as JSON lists of `PoseFrame` for automated tests.
- **No video.** Recording mode writes landmarks only; no video is recorded (D21, D23).
- **No network.** The app never uploads recordings. Files are moved off the device manually by the developer.
- **Separate from user data.** Recordings are not exercise history, and HE-3 (delete all data) and the normal privacy statement (ON-3) do not cover them.

### 8.2 Landmark fixture format (D11)

- **One JSON file per recording**: a header, the frames, and labels.
- **Header**: format version, exercise, camera view, front or rear camera, device and OS, recording date, subject (`developer` or an anonymous participant code), image size, notes.
- **Frames**: raw landmarks before smoothing, in the existing `PoseFrame` JSON form, with real capture timestamps.
- **Labels**: the script followed while recording (e.g. 5 good reps, then 3 with trunk lean), giving the expected rep count and which reps contain which error, plus marker timestamps the recorder tapped at each rep.
- **Encoding**: readable JSON; compress only if files become large.
- **Location**: the developer's own recordings are committed under `packages/coach_core/test/fixtures/` for tests and CI.
- **Transfer**: saved to the app's folder in the Files app and copied off manually; the app never sends them.

**Static content** (home catalogue, exercise catalogue, exercises with their rules, cue text and learn notes, demonstration clips) ships as versioned JSON assets.

**Storage (D24):** SQLite via `sqflite` for the exercise history and set levels (set levels until removed, D52); `shared_preferences` for settings.

**Designed for later sync.** Storage sits behind repository interfaces (`ExerciseHistoryRepository`, `SettingsRepository`) with local implementations. Providers depend on the interfaces only, so optional cloud sync could be added later as a new implementation, and the coaching path reaches storage only through them (NF-4 guard).

## 9. Constraints, assumptions and dependencies

**Constraints**

- Solo developer, no funding; submission 16 Dec 2026, with the final sprint ending 13 Dec (D49)
- Single monocular phone camera; depth is estimated, so out-of-plane angles are less reliable
- Pose landmarks give no spine, scapula or pelvis-orientation points
- Must stay within the ethics approval: adult university students, convenience sample, surveys only (no recording of participants)

**Assumptions**

- Users have minor, self-manageable concerns and follow the disclaimer's advice (D41)
- Users can set up a phone so their whole body is in frame
- No physiotherapist reviews the content or rates recorded reps (D21): rules rest on published literature and the developer's baseline, and the limitation is stated

**Dependencies**

- Flutter and Dart; Riverpod for state
- `google_mlkit_pose_detection` (on-device pose model, 33 landmarks)
- `camera` for the live feed; `flutter_tts` for spoken cues
- `sqflite` and `shared_preferences` for local storage (D24)

## 10. Evaluation and measurable objectives

These objectives replace the IR's non-measurable ones. Each maps to requirements above.

| Obj | Objective | Method | Measure and target |
| --- | --- | --- | --- |
| O1 | Joint angles are accurate enough to coach | *(Method changed for the sprint, D50.)* Compare 2D angles from MediaPipe landmarks with motion-capture joints on REHAB24-6, projected into the same camera, and with 3D mocap angles (sprint module D8). Limitations: MediaPipe, not ML Kit; mocap joint centres sit inside the body; the dataset's camera distance differs from a phone's | Mean absolute error per joint; ≤ 10° in-plane (*provisional*) (NF-3) |
| O2 | Coaching runs in real time on a mid-range phone | Log frame rate and cue latency during sessions | ≥ 20 fps; cue latency ≤ 500 ms (*provisional*) (NF-1, NF-2) |
| O3 | The app judges rep form consistently with a human rater | The developer performs scripted good and faulty reps; the app and the developer's labels are compared per rep. If possible a second person labels video of the developer independently | Per cue: share of labelled deviations caught and rate of cues on ordinary reps, on held-out recordings (D26); for new exercises, on held-out dataset subjects and held-out takes (D50, criteria in `docs/evaluation/rehab24-6-plan.md`); Cohen's kappa per exercise; moderate agreement or better (κ ≥ 0.41). Limitation: no physiotherapist (D21) |
| O4 | Users can complete the app's main tasks | UAT after the 13 Dec freeze (stage 5): 3 participants follow a task list (read the disclaimer, start a single exercise, build a routine and run it, run a preset, find the run in History; D51); each task is recorded as completed or not | Task completion per scenario (NF-8). SUS deferred (D21) |
| O6 | The posture check is repeatable enough to track change (D31, HE-5). **Result 2 Dec: fail (MDC95 6.4°); reported as a finding, D39** | Developer only: repeated captures in one session (phone left in place, phone re-placed), then one 3-capture check a day on at least 3 days | MDC95 of the averaged check ≤ 3.38° passes (trend shown); ≤ 5.9° is partial (snapshot only); above fails. Fixed before data; `docs/spikes/posture-repeatability.md` |

O3 follows the design of a published validation of a commercial motion coach, where physiotherapists and the system rated the same exercises. No physiotherapist is available (D21), so O3 measures agreement with the developer's own labels, reported as a limitation.

O5 (rule engine correct and safe) lapsed with D47; its result (PRs #6, #12) stays at tag `programme-engine-final`.

## 11. Plan, risks and open items

### 11.1 Remaining work, in order (D35)

Current status per stage and per requirement: [`progress.md`](progress.md). What landed when is in the progress log. Each stage starts when the one before it meets its exit criterion, except where noted. Two fixed dates (D49): the final sprint ends 13 Dec 2026, and submission is 16 Dec 2026.

| Stage | Work | Exit criterion |
| --- | --- | --- |
| 1. Core app and flow | Pose pipeline, rule engine, onboarding, intake with red flags, programme, live coaching, history and delete-data, D27–D30 flow changes, sourced content (PRs #1–#25) | Done: full flow runs on the iPhone |
| 2. Cues and measurement | One dependable cue per exercise (D26): wall slide uneven elbows, split squat partial depth, each tuned and held-out tested (O3, D33); O1 knee-angle check; O2 frame rate and cue latency; O6 multi-day posture run (done 2 Dec: fail, D39) | Both cues merged with held-out results; O1, O2 and O6 measured |
| 3. Remaining features | Done: the v0.4 flow (D40–D48): disclaimer, home, exercise screen, coaching run with sets and rest, set summary, History by exercise; privacy mode, target overlay, demonstrations, learn notes, the upside-down check and the leg-swap repair (modules M1–M14 except M13; see progress.md) | Feature list agreed by the developer is merged and checked on the iPhone |
| 3a. Final sprint (D49) | Routines (D51, D52), the REHAB24-6 evaluation and O1 (D50), new exercises tuned and held-out tested on the developer's takes and, if the module D6 gate passes, REHAB24-6 (D53), and visual design v2 (D54), in the modules and cut order of `docs/sprint-spec-v0.5.md` | Merged and checked on the iPhone by 13 Dec |
| 4. Device checks | Written smoke checklist on the iPhone (NF-1, NF-9, NF-13, NF-14 fonts and look); the Android phone only if picked up again (NF-12, deferred by D36) | Both phones pass, or failures are fixed or recorded |
| 5. UAT (O4), last | After the 13 Dec freeze: 3 participants on the finished app, following the O4 task list (disclaimer, single exercise, build and run a routine, run a preset, History; D51) | Task completion recorded per participant |
| 6. Analysis and report | Analyse O1–O6; write and submit the report; presentation | Submitted |

### 11.2 Key risks

| Risk | Effect | Mitigation |
| --- | --- | --- |
| Some form faults cannot be detected by camera | Fewer cues | Happened: wall slide half reps (D44) and split squat trunk lean (D26) are not cued; stated as limitations |
| No physiotherapist available | Weaker validity claim | Happened (16 Nov): fall back to literature and the developer's baseline, and state the limitation (D21) |
| Pelvic tilt and scapular motion not visible | Some cues unavailable | Cue only what landmarks support; give those cues as instructions instead |
| Timeline slips | Sprint work unfinished, or too little time for UAT and the report | Sprint cut-off 13 Dec (D49); cut Could-haves first; never cut evaluation |

### 11.3 Open items

- [ ] Update IR problem statements and objectives to match this spec. D39 removes the posture check, so IR objective 1 (movement screening) is replaced, not stood in for; D47 removes the last of objective 2 (personalised recommendation); real-time form coaching becomes an objective. A "Changes since the proposal" section explains each change with its evidence
- [ ] Tell the supervisor about D31, the O6 result and D39–D54, in particular D39 (posture check out), D41 (no red-flag questions), D47 (no recommendation) and D51 (the change of target user to people who already have a plan)
- [ ] Recruit 3 UAT participants for stage 5 (D35); check with the supervisor whether a second rater labelling video of the developer (O3) needs any approval
- [ ] Requirement IDs for the D42 coaching features (privacy mode, target overlay, demonstrations, rep row); built, and tracked for now in the notes of FC-7, HO-2 and NF-8 in progress.md
- [ ] *(On hold, developer's decision 7 Dec: the right side stays self-reported, D29.)* Right-leg split squat coachability test (about 30 minutes on the iPhone, D43): a few takes with the right side nearest the camera, run through the existing rep levels and depth cue; coach the right leg only if counts and cues hold
