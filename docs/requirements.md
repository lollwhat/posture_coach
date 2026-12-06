# Requirements Specification — Posture Exercise Coaching App

Oct 6, 2026 · @Lee · updated Dec 3, 2026

## 0. Status and pending decisions

Draft v0.3. This spec reflects the pivot agreed on 6 Oct 2026: the app coaches corrective exercises for concerns the user already notices; it no longer screens or diagnoses. Items marked **Proposed** need confirmation before they are built on.

v0.2 (23 Oct 2026): increments reordered so the pose pipeline comes first (D8), and the plan compressed to the 8 weeks remaining (D9). Increment numbers throughout this document follow the new order.

v0.3 (16 Nov 2026): re-plan after a two-week gap (D20–D23). The supervisor approved the pivot. No physiotherapist is available and the ethics approval covers surveys only, so the evaluation changes (section 10) and the plan in 11.1 is replaced.

v0.4 (3 Dec 2026): the app becomes an exercise coach the user steers (D39–D42). The posture check leaves the user app after the multi-day run failed its pre-set rule (D39); intake, the generated programme and the red-flag questions are replaced by a disclaimer and a home screen of body-part and exercise cards (D40, D41); coaching gains new features (D42); D43 settles the details (posture module removed entirely, expanding home cards, no age check, disclaimer wording, privacy mode default, chin tuck dropped). Sections 2, 4, 5.2, 5.3, HE-5, NF-7, O5, O6 and 11.1 are marked where these decisions change them; the detailed requirements for the new screens are written with stage 3.

| # | Decision | Status | Note |
| --- | --- | --- | --- |
| D1 | Pivot from FMS screening and root-cause diagnosis to exercise coaching | Agreed; supervisor approved (reported 16 Nov) | IR problem statement 1, section 2.2.7 and the IR's Increment 3 (old numbering) need updating |
| D2 | Two concern regions in v1: shoulders (upper back) and hips | Proposed | Matches the developer's own concerns; each region adds form-rule work per exercise; v1 targets 2 exercises per region (D9) |
| D3 | Offline-first local storage, no account, no cloud sync in v1 | Agreed | Resolves the IR's Supabase vs on-device inconsistency; Supabase sync moves to future work |
| D4 | Questions tune programme emphasis; they never name a cause | Agreed | Avoids diagnostic claims |
| D5 | Exercise list and form thresholds are provisional until physiotherapist review | Agreed; superseded in part by D21 (no physiotherapist available) | Literature gives exercise choice, not thresholds |
| D6 | Exportable session report ("take it to your physio") | Proposed, Could-have | Cheap bridge to professional care |
| D7 | Progress tracking snapshot (posture or reach angles) | Proposed, Could-have | First feature cut if time runs short |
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

## 1. Introduction

The app helps sedentary people who already notice a postural concern do the right corrective exercises, correctly, at home. It asks a few questions, builds a short programme from a rule table to be reviewed by a physiotherapist, and coaches each exercise live with a skeleton overlay and voice cues.

**Positioning.** The app is a preventative self-management tool. It does not diagnose, treat, or replace a physiotherapist. Anyone reporting pain red flags is advised to see a professional and is not given a programme.

**Core contribution.** Transparent, rule-based, on-device exercise coaching on a standard smartphone, evaluated against recorded, labelled reps. Research question (reframed 20 Nov, D26): *how accurately can a single phone camera count reps and detect selected, visible form deviations during wall slides and split squats?* (The earlier question, whether the app judges form as reliably as a physiotherapist, cannot be answered without a physiotherapist, D21.)

### Definitions

| Term | Meaning |
| --- | --- |
| Concern region | A body area the user selects, e.g. shoulders or hips |
| Building block | A category of exercise within a region: mobility, strengthening, or stretching |
| Programme | The ordered list of exercises, sets, reps and holds generated for a user |
| Form rule | A deterministic condition on joint angles or landmark positions that flags a form error |
| Cue | The visual highlight and spoken message triggered by a form rule |
| Red flag | An intake answer that stops programme generation and advises professional help |
| Landmark | One of the 33 body points returned by the pose model |
| Rep | One completed movement cycle, detected from angle thresholds |

## 2. Scope

Version 1 covers two concern regions, intake with red-flag routing, a rule-based programme, and live coaching for a small exercise set.

**In scope** *(v0.4: intake, red-flag questions and the generated programme are replaced by user-chosen exercises, D40, D41; the posture check is out, D39)*

- Onboarding with disclaimer, consent and camera-privacy explanation
- ~~Intake questionnaire: concern selection, context, emphasis questions, red-flag questions~~ (removed, D40, D41, D47)
- ~~Deterministic rule engine that builds a programme and explains each choice~~ (removed, D40, D47)
- Live pose-based form coaching: skeleton overlay, joint highlight, text-to-speech cues, rep counting, hold timers
- Camera setup guidance and framing checks before each exercise
- Session history stored on the device
- Exercise instructions and a short "why this exercise" note
- Could-have: exportable session report; periodic tracking snapshot

**Out of scope**

- Diagnosis, root-cause identification, or claims of treating pain
- Camera-based screening (FMS or similar) as a decision input
- Users reporting red flags, acute injury, or post-surgical rehabilitation
- Exercises needing equipment (bands, weights, benches); floor exercises with heavy self-occlusion
- Machine-learning recommendation or adaptation
- Accounts, cloud sync, clinician dashboard, multi-language, wearables

**Future work**

- Physiotherapist dashboard that assigns programmes and reviews sessions
- Optional cloud sync (Supabase)
- More regions and exercises; two-way voice interaction
- Adaptive progression from session history

## 3. Users and operating environment

The primary user is a sedentary adult with a minor, self-noticed postural concern and no current pain red flags.

| User | Description | Served in v1? |
| --- | --- | --- |
| Desk-bound adult | 18+, sits for long periods, notices rounded shoulders or stiff hips; can do basic bodyweight movements | Yes, primary |
| Self-trained gym-goer | Trains without a coach, wants correct form on corrective work | Yes, secondary |
| Person with pain red flags, acute injury or post-surgery | Needs professional assessment | No: routed to a professional |
| Under 18 | Outside the ethics-approved population | No: blocked at onboarding |

**Operating environment**

- Android and iOS phones; reference floor of a 720p, 30 fps camera and about 4 GB RAM
- Indoors, phone propped at a stable height, user in frame from head to feet; exact distance and height set during Increment 1 testing
- Camera view (side or front) chosen per exercise and shown to the user before starting
- Works fully offline after installation

## 4. User flow

From v0.4 (D40, D41, D43):

```mermaid
flowchart TD
    A[Onboarding: disclaimer with safety advice] --> B[Home: one card per body part]
    B --> C[Card expands: that body part's exercise cards]
    C --> D[Exercise: instructions, demonstration]
    D --> E[Camera view and placement guidance]
    E --> F{Required landmarks in frame?}
    F -- No --> E
    F -- Yes --> G[Live coaching: overlay, cues, reps or hold]
    G --> H[Set summary: reps, chart, how did that feel?]
    H --> I[Saved to history as its own entry]
    I --> B
```

The user picks each exercise; there is no generated programme, no red-flag routing and no age check. "Not sure where to start?" was dropped (D47). Each exercise loops on camera setup until the body is fully in frame.

Until v0.4 (kept for the report):

```mermaid
flowchart TD
    A[Onboarding: disclaimer, age, camera privacy] --> B[Intake: concern regions, context, emphasis]
    B --> C{Any red-flag answer?}
    C -- Yes --> X[See a professional: no programme]
    C -- No --> D[Programme with reasons]
    D --> E[Next exercise: camera view and placement guidance]
    E --> F{Required landmarks in frame?}
    F -- No --> E
    F -- Yes --> G[Live coaching: overlay, cues, reps or hold]
    G --> H{More exercises?}
    H -- Yes --> E
    H -- No --> I[Session saved to history]
```

A red-flag answer exits to professional advice with no programme; otherwise each exercise loops on camera setup until the body is fully in frame.

## 5. Functional requirements

Priorities use MoSCoW: M = Must, S = Should, C = Could. Every Must has a testable acceptance criterion.

### 5.1 Onboarding and safety (ON)

| ID | Requirement | Pri | Acceptance criterion |
| --- | --- | --- | --- |
| ON-1 | *(Amended by D43(g), M8.)* Show a disclaimer before first use: the app does not diagnose or treat any condition and does not replace a health professional; check with a doctor or physiotherapist before starting any new exercise programme; stop if an exercise causes pain, dizziness or feels wrong; go at your own pace. The user must accept ("I understand") before continuing | M | No screen past the disclaimer is reachable without acceptance; the acceptance is stored and survives a restart |
| ON-2 | *(Removed by D43.)* Confirm the user is 18 or older | M | Selecting under 18 ends onboarding with an explanation |
| ON-3 | Explain that camera frames are processed on the device and never stored or sent (true for every normal build; evaluation participants get a separate consent form, see 8.1) | M | Explanation shown before the camera permission request |
| ON-4 | Request camera permission only when first needed; handle denial gracefully | M | Denial shows how to enable it; app does not crash |

### 5.1a Home and exercise screen (HO)

Added with M8 (D40, D43(b), D42; IDs agreed with the developer, 5 Dec).

| ID | Requirement | Pri | Acceptance criterion |
| --- | --- | --- | --- |
| HO-1 | Home shows one card per body part from the home catalogue, in its order; tapping a card expands it to that body part's exercise cards (name, dosage at the exercise's current set level, camera view, and a "Last time" line), and tapping it again collapses it. The "Last time" line reads the exercise's latest stored entry, finished or not: the date it started and its coached reps with no form cue out of all coached reps, for example "Last time: 6 Dec · 9 of 10 reps without a form cue" ("no reps counted" if it had none; the self-reported side of a per-side exercise has no reps and is not counted, D29); "Not done yet" if the exercise has no entry. Counts only, never a grade (NF-6, D44). App bar opens History and About | M | Every exercise in the home catalogue is reachable from home; an exercise not on a card, or without coaching data (D16), cannot be opened. The "Last time" line follows the latest entry, updates after a run is saved, reads "Not done yet" after "Delete all my data", and is part of the card's screen-reader label |
| HO-2 | The exercise screen shows the exercise's setup steps, its learn note (what it works, what the cues watch for, the stop note, D30), the set offer when there is one (D30), and Start, which opens coaching for that exercise | M | Start reaches coaching for that exercise; the stop note is visible without any tap; an offer answered here is stored per exercise |

### 5.2 Intake questionnaire (IQ)

*Superseded by D40 and D41 (3 Dec): there is no intake questionnaire. The new home screen, body-part cards and the optional "Not sure where to start?" question (dropped, D47) get their requirements with stage 3. The intake code, its red-flag content and their tests are removed (D47); they stay at tag `programme-engine-final`.*

| ID | Requirement | Pri | Acceptance criterion |
| --- | --- | --- | --- |
| IQ-1 | User selects one or two concern regions (shoulders, hips) | M | Selection of 0 or 3+ regions is prevented |
| IQ-2 | Ask red-flag questions before any programme is shown | M | Any red-flag answer generates no programme and shows advice matching the most urgent level answered yes (D27) |
| IQ-3 | Ask context questions: time available per session (daily sitting time removed, D28) | M | Answers stored and used by the rule engine |
| IQ-4 | Ask per-region emphasis questions (e.g. overhead reach feels stiff; upper back tires by day's end) | M | Each answer maps to at least one rule in the rule table |
| IQ-5 | Allow the user to retake intake | S | Retaking replaces the active programme; history is kept |

Red-flag questions and their wording are drafted by the developer from published guidance, each with a cited source and an action level (D27). There is no clinical review (D21); this is reported as a limitation.

### 5.3 Rule engine and programme (RE)

*Changed by D40 (3 Dec): no generated programme, so RE-1, RE-2, RE-4 and RE-5 lapse; RE-3 (content as data) and RE-6 (1 set, then an offer of 2, per exercise) stay. The programme rule engine is removed (D47); it stays at tag `programme-engine-final`.*

| ID | Requirement | Pri | Acceptance criterion |
| --- | --- | --- | --- |
| RE-1 | Generate a programme deterministically from intake answers and the rule table | M | Identical answers always yield an identical programme (unit tested) |
| RE-2 | Show the reason for each exercise in plain words ("because you said…") | M | Every exercise in a generated programme has a non-empty reason |
| RE-3 | Store rules and exercise content as data, separate from code | M | Adding an exercise needs no change to engine code |
| RE-4 | Respect session time available | S | Programme duration does not exceed the user's stated time |
| RE-5 | Version the rule table and record the version used for each programme | S | Programme record holds a rule-table version |
| RE-6 | *(Amended by D40, D43(e).)* Start every exercise at 1 set and offer 2 sets after a run of that exercise rated Too easy or About right (D30) | S | Every exercise starts at 1 set; after such a rating the next run of that exercise offers 2 sets, and after Too hard it stays at 1 (unit tested) |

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
| HE-1 | *(Amended by D43(e), M8.)* Save each exercise done as its own entry: exercise, date, sets, reps, holds, form errors, the self-reported other side (D29) and the feel rating | M | A finished exercise entry appears in history after app restart |
| HE-2 | Show instructions and a "why this exercise" note for every exercise | M | Each exercise in content has both fields filled |
| HE-3 | Let the user delete all their data | M | *(Amended by D40, M8.)* After deletion, history, set levels and settings are empty, and the disclaimer shows again |
| HE-4 | Export a session or weekly summary as a shareable file | C | File opens on another device and lists sessions and flagged errors |
| HE-5 | *(Cut again by D39, 3 Dec: O6 failed.)* Posture check (D31, reinstated; was cut by D23): a side-view check of head and shoulder position, averaged over 3 captures, compared only with the user's own earlier checks; a trend view only if the multi-day repeatability run passes, otherwise a snapshot | C | Two checks show a trend line (or, if the run fails, the latest snapshot); wording makes no diagnostic claim and names no cause |

## 6. Non-functional requirements

Numeric targets marked *provisional* are engineering targets, set before measurement; they are revised after the Increment 1 baseline, not treated as clinical thresholds.

| ID | Category | Requirement | Target / check |
| --- | --- | --- | --- |
| NF-1 | Performance | Pose processing rate on the reference device during coaching | ≥ 20 fps sustained (*provisional*) |
| NF-2 | Performance | Delay from a form error held for its minimum duration to the cue starting | ≤ 500 ms (*provisional*) |
| NF-3 | Accuracy | In-plane joint angle error against a reference (goniometer or annotated video) | Mean absolute error reported per joint; ≤ 10° (*provisional*) |
| NF-4 | Privacy | No camera frames stored or transmitted; all pose processing on device. Only the recording mode in 8.1 may store data, and it is absent from normal builds | Verified by code review, no network permission use during coaching, and a check that a normal build contains no recording code path. Automated: architecture guard tests (`test/architecture/`) run in CI and the pre-commit hook |
| NF-5 | Privacy | All user data stored locally and deletable by the user | HE-3 passes |
| NF-6 | Safety | No screen, cue or report claims a diagnosis, cause or cure | Copy review before each release, backed by an automated copy guard over the content assets and app strings |
| NF-7 | Safety | *(Superseded by D41: no red-flag routing; safety advice is in the disclaimer and the per-exercise pain note. The red-flag gate and its property tests are removed, D47; the evidence, PRs #6 and #12, stays at tag `programme-engine-final`.)* Red-flag routing cannot be bypassed | No path from a red-flag answer to a programme (test) |
| NF-8 | Usability | Usable by a first-time user without help | UAT task completion with 3 participants (D21); System Usability Scale deferred |
| NF-9 | Usability | Coaching usable without looking at the screen | Every cue has an audio form |
| NF-10 | Maintainability | Pure Dart logic (angles, smoothing, rules, rep detection) is unit tested | Tests run in CI on every push and in the pre-commit hook |
| NF-11 | Maintainability | Rules and content editable without code changes | RE-3 passes |
| NF-12 | Portability | Runs on Android and iOS from one Flutter codebase | Smoke test on one device per platform |
| NF-13 | Reliability | App recovers from camera interruption (call, backgrounding) without losing the session in progress | Manual test |
| NF-14 | Usability | Consistent, accessible visual design (D46): one theme for every screen, from the tokens in `docs/visual-design-spec.md`; no red or green for the user's form; text contrast at least 4.5:1 (3:1 for meaningful lines and shapes) | Automated: token contrast test and no-colour-literals guard (`test/app/theme/contrast_test.dart`, `test/architecture/colour_literal_guard_test.dart`); fonts and look checked on the iPhone |

## 7. Rule and content model

*(The base programmes and emphasis rules described in this paragraph, 7.1's block column and 7.2 belong to the programme rule engine, removed by D47; kept for the report, code at tag `programme-engine-final`.)* Each region has a base programme built from building blocks; intake answers shift the emphasis between blocks and pick exercises within them. Strengthening is the core block and mobility or stretching supplements it, following the literature review.

### 7.1 Provisional exercise list (no physiotherapist review, D21; v1 list in D22)

Chosen because they train muscle groups used in published exercise programmes for the two regions and can be coached by camera: standing or side-on, bodyweight, with visible joint angles. No single exercise here has been shown to change posture on its own; see `docs/content/exercise-evidence.md` (D32).

| Exercise | Region | Block | Camera view | Main things tracked | Known risk |
| --- | --- | --- | --- | --- | --- |
| Incline or wall push-up plus | Shoulders | Strengthening | Side | Elbow angle, shoulder–hip–ankle line, extra protraction at top | Dropped from v1 (D22). Protraction is subtle from landmarks |
| Wall slide | Shoulders | Strengthening / mobility | Front or side (TBD) | Arm elevation angle, elbow height symmetry | Wall contact not visible |
| Standing scapular retraction (W-pull) | Shoulders (dropped from v1, D26) | Strengthening | Front | Elbow height and symmetry, shoulder shrug (ear–shoulder distance) | Retraction itself not directly visible |
| Half-kneeling hip flexor stretch with pelvic tuck | Hips (dropped from v1, D26) | Stretching | Side | Knee angles, trunk upright, hip extension | Pelvic tilt not measurable from landmarks |
| Glute bridge, progressing to single-leg | Hips | Strengthening | Side | Hip extension at top, knee angle, pelvis level (single-leg) | Dropped from v1 (D22). Floor position; check occlusion |
| Split squat | Hips | Strengthening (general hip and leg; not a pelvic-tilt exercise, D32) | Side | Front knee angle, trunk lean, depth | Low |

### 7.2 Example emphasis rules (illustrative only; removed with the rule engine, D47)

| If the user says… | Then |
| --- | --- |
| Reaching overhead feels stiff | Add a mobility exercise for the shoulders |
| Upper back tires by the end of the day | Increase strengthening volume for the shoulders |
| Sits 6+ hours a day | Add a short desk-break routine |
| Has 10 minutes or less | Use the shortest programme variant |

### 7.3 Form rule schema

Each form rule is one data record: exercise id, movement phase, measurement (angle or landmark relation), comparator, threshold, minimum duration, cue text, priority, and source (literature reference or physiotherapist review). Thresholds stay empty until set from the Increment 1 baseline and physiotherapist input; none are invented in this spec.

### 7.4 Rep detection and rule engine (D12)

- **Driver measurement and phases.** Each exercise names one driver measurement (e.g. the near-side knee angle for split squat). A rep is one pass through the phases top → descending → bottom → ascending → top. Hold exercises instead run a timer while an "in position" condition holds.
- **Hysteresis.** Separate top and bottom levels with a gap, applied to EMA-smoothed values, so jitter cannot double-count a rep.
- **Minimum excursion (optional, `minExcursion`).** A rep also has to move at least this far each way, in driver units: down from the top-phase peak before it to its deepest value, and back up from there before leaving the top again. It stops jitter that crosses both levels, or a lowering into a held position, from counting when the levels must sit close together (split squat, 29 Nov 2026). Like the levels, a provisional rep-detection setting with a source.
- **Rep thresholds** only decide when a rep happened, not whether it was correct. They are engineering settings taken from the Increment 1 baseline fixtures, marked provisional, with a source field.
- **Measurement types in code, combinations in data.** Code provides a fixed set: joint angle, segment tilt from vertical, vertical offset between two joints, and left–right difference. Exercise files combine them; only a new kind of measurement needs code.
- **Scale-free distances.** Distances are divided by a body-size reference (shoulder width in front view, torso length in side view), never used as raw pixels.
- **Side views.** The near side is fixed at setup (PP-1 tells the user which side faces the camera, and for split stances which foot leads), and rules refer to the near side. A plausibility check marks implausible frames as not measurable, because likelihood does not catch left/right swaps. A swap only renames landmarks, so the check uses ML Kit's relative depth: the near shoulder and hip must be closer than the far ones. z is used only for this check; angles and distances stay 2D. (A facing-direction check was tried first; it cannot see swaps and rejected many good frames.)
- **Form rule record** (extends 7.3): id, exercise, evaluation, active phases, measurement, comparator, threshold, minimum duration (FC-3), cool-down (FC-5), priority, cue id, joints to highlight (FC-4), status (`provisional`, `reviewed` or `not_measurable_in_view`) and source. A rule with no threshold is disabled; it is never given a guessed value.
- **Evaluation.** `frame` rules are checked every frame in their active phases and fire after the minimum duration. `repMinimum` and `repMaximum` rules check the lowest or highest value over a rep's active frames once, when the rep completes; this is for depth and range, which are facts about the whole rep.
- **Per-rep correctness (FC-7).** A rep is flagged if any rule fired during it, recording which rules.
- **Files.** One JSON file per exercise (rep definition and rules), all under one form-rule table version. The exercise catalogue has its own version (`catalogueVersion`). The programme rule table, whose version a programme recorded (RE-5, D18), is removed (D47).

## 8. Data requirements and storage

All data lives on the device (D3, agreed). In normal builds no camera frames or landmark streams are persisted; only session summaries are kept (recording for testing and evaluation: 8.1).

| Entity | Key fields | Notes |
| --- | --- | --- |
| ~~IntakeResponse~~ | date, selected regions, answers, red-flag result | Removed, D40, D47 |
| ~~Programme~~ | id, created date, rule-table version, ordered exercises with sets/reps/holds and reasons | Removed, D40, D47 |
| Session | id, date, programme id, duration, completed flag | One per workout |
| ExerciseResult | session id, exercise id, reps or hold time, reps flagged | Per exercise in a session |
| FormEvent | exercise result id, rep number, rule id, timestamp | Supports rep-level correctness and the report |
| Snapshot (Could) | date, measurement name, value | For HE-5 tracking |
| Settings | audio on/off, speech rate, disclaimer accepted | Single record |

### 8.1 Recording for testing and evaluation (D10)

The rules above apply to every normal build. A separate recording mode exists only for development and evaluation:

- **Off in normal builds.** Enabled only by a build-time flag; a normal build has no way to turn it on. A visible indicator shows whenever recording is active.
- **Landmark fixtures.** Landmark streams (no images) recorded from the developer, or from consenting participants, as JSON lists of `PoseFrame` for automated tests.
- **Evaluation video (O3).** *Not used in v1 (D21, D23): the ethics approval covers surveys only, so participants are never recorded; only the developer is.* Original text: Video of evaluation participants doing the exercises, recorded only with written informed consent under the ethics approval, so the physiotherapist can rate each rep. Whether the app records the video itself or a second camera films alongside it is decided in Increment 4.
- **No network.** The app never uploads recordings. Files are moved off the device manually and stored, shared (with the physiotherapist rater only) and deleted as the ethics approval specifies.
- **Separate from user data.** Recordings are not session history, and HE-3 (delete all data) and the normal privacy statement (ON-3) do not describe them; the participant consent form does.

### 8.2 Landmark fixture format (D11)

- **One JSON file per recording**: a header, the frames, and labels.
- **Header**: format version, exercise, camera view, front or rear camera, device and OS, recording date, subject (`developer` or an anonymous participant code), image size, notes.
- **Frames**: raw landmarks before smoothing, in the existing `PoseFrame` JSON form, with real capture timestamps.
- **Labels**: the script followed while recording (e.g. 5 good reps, then 3 with trunk lean), giving the expected rep count and which reps contain which error, plus marker timestamps the recorder tapped at each rep.
- **Encoding**: readable JSON; compress only if files become large.
- **Location**: the developer's own recordings are committed under `packages/coach_core/test/fixtures/` for tests and CI. Participant recordings are never committed to the repository (8.1).
- **Transfer**: saved to the app's folder in the Files app and copied off manually; the app never sends them.

**Static content** (exercises, rules, red-flag questions, cue text) ships as versioned JSON assets.

**Storage decided (D24): SQLite via `sqflite`, settings in `shared_preferences`.** Original note: SQLite via a Dart wrapper suits the relational history queries; Hive is simpler for key–value settings. A reasonable split is SQLite for sessions and Hive or shared preferences for settings.

**Designed for later sync.** All storage sits behind repository interfaces (e.g. `SessionRepository`, `ProgrammeRepository`) with local implementations. Riverpod providers depend on the interfaces only, so optional Supabase sync can be added later as a new implementation without changing app logic. If the evaluation needs participants' session data, it is collected through a minimal export (the evaluation-only part of HE-4, built in Increment 4 even if the rest of HE-4 is deferred), not cloud sync. (Superseded by D23: v1 collects no participant data, so the export is dropped.)

## 9. Constraints, assumptions and dependencies

**Constraints**

- Solo developer, no funding; as of 16 Nov 2026, 4 weeks and 4 days remain for development and report writing combined (deadline around 18 Dec 2026)
- Single monocular phone camera; depth is estimated, so out-of-plane angles are less reliable
- Pose landmarks give no spine, scapula or pelvis-orientation points
- Must stay within the ethics approval: adult university students, convenience sample, surveys only (no recording of participants)

**Assumptions**

- Users have minor, self-manageable concerns and answer red-flag questions honestly
- Users can set up a phone so their whole body is in frame
- No physiotherapist reviews the content or rates recorded reps (D21): rules rest on published literature and the developer's baseline, and the limitation is stated
- Supervisor accepts the pivot (D1)

**Dependencies**

- Flutter and Dart; Riverpod for state
- `google_mlkit_pose_detection` (on-device pose model, 33 landmarks)
- `camera` for the live feed; `flutter_tts` for spoken cues
- A local storage package (section 8)

## 10. Evaluation and measurable objectives

These objectives replace the IR's non-measurable ones. Each maps to requirements above.

| Obj | Objective | Method | Measure and target |
| --- | --- | --- | --- |
| O1 | Joint angles are accurate enough to coach | Compare app angles with a goniometer or manually annotated video on fixed poses | Mean absolute error per joint; ≤ 10° in-plane (*provisional*) (NF-3) |
| O2 | Coaching runs in real time on a mid-range phone | Log frame rate and cue latency during sessions | ≥ 20 fps; cue latency ≤ 500 ms (*provisional*) (NF-1, NF-2) |
| O3 | The app judges rep form consistently with a human rater | The developer performs scripted good and faulty reps; the app and the developer's labels are compared per rep. If possible a second person labels video of the developer independently | Per cue: share of labelled deviations caught and rate of cues on ordinary reps, on held-out recordings (D26); Cohen's kappa per exercise; moderate agreement or better (κ ≥ 0.41). Limitation: no physiotherapist (D21) |
| O4 | Users can complete the app's main tasks | UAT: 3 participants follow a task list (onboarding and intake, programme, one coached exercise, history); each task is recorded as completed or not | Task completion per scenario (NF-8). SUS deferred (D21) |
| O5 | The rule engine is correct and safe *(changed by D40, D41; lapsed with D47: the engine and its tests are removed, so there is nothing left to measure; the result, PRs #6 and #12, stays at tag `programme-engine-final`)* | Unit tests over every rule-table entry and every red-flag path | 100% pass (RE-1, NF-7) |
| O6 | The posture check is repeatable enough to track change (D31, HE-5). **Result 2 Dec: fail (MDC95 6.4°); reported as a finding, D39** | Developer only: repeated captures in one session (phone left in place, phone re-placed), then one 3-capture check a day on at least 3 days | MDC95 of the averaged check ≤ 3.38° passes (trend shown); ≤ 5.9° is partial (snapshot only); above fails. Fixed before data; `docs/spikes/posture-repeatability.md` |

O3 follows the design of a published validation of a commercial motion coach, where physiotherapists and the system rated the same exercises. If no physiotherapist is available, O3 becomes agreement with the developer's own labels and is reported as a limitation.

## 11. Increments, risks and open items

### 11.1 Remaining work, in order (D35)

Current status per stage and per requirement: [`progress.md`](progress.md). The dated week plan of 16 Nov (D20) was replaced on 28 Nov by this ordered list; what landed when is in the progress log. Each stage starts when the one before it meets its exit criterion, except where noted. The only fixed date is the submission deadline (about 18 Dec 2026).

| Stage | Work | Exit criterion |
| --- | --- | --- |
| 1. Core app and flow | Pose pipeline, rule engine, onboarding, intake with red flags, programme, live coaching, history and delete-data, D27–D30 flow changes, sourced content (PRs #1–#25) | Done: full flow runs on the iPhone |
| 2. Cues and measurement | One dependable cue per exercise (D26): wall slide uneven elbows, split squat partial depth, each tuned and held-out tested (O3, D33); O1 knee-angle check; O2 frame rate and cue latency; O6 multi-day posture run | Both cues merged with held-out results; O1, O2 and O6 measured |
| 3. Remaining features | New flow (D40, D41): disclaimer with safety advice, home with body-part and exercise cards, intake, red-flag and programme screens removed, "Not sure where to start?" and the programme rule engine dropped (D47), posture check taken out of the user app (D39); posture module removed with the upside-down check moved into coaching (D43); then the D42 features in order (privacy mode, target overlay, set chart, demonstrations, form progress, learn notes); right-leg split squat only if its coachability test passes (D43); polish found in device checks (for example cue text in history, Back keeping a set); known issues the developer chooses to fix | Feature list agreed by the developer is merged and checked on the iPhone |
| 4. Device checks | Written smoke checklist on the iPhone (NF-1, NF-9, NF-13, NF-14 fonts and look); the Android phone only if picked up again (NF-12, deferred by D36) | Both phones pass, or failures are fixed or recorded |
| 5. UAT (O4), last | 3 participants on the finished app, following the task list (choose an exercise, one coached set, history; D40) | Task completion recorded per participant |
| 6. Analysis and report | Analyse O1–O6; write and submit the report; presentation | Submitted |

### 11.2 Key risks

| Risk | Effect | Mitigation |
| --- | --- | --- |
| Some exercises cannot be coached reliably by camera | Fewer exercises in v1 | Test coachability in Increment 1; drop or replace weak exercises early |
| No physiotherapist available | Weaker validity claim | Happened (16 Nov): fall back to literature and the developer's baseline, and state the limitation (D21) |
| Pelvic tilt and scapular motion not visible | Some cues unavailable | Cue only what landmarks support; give those cues as instructions instead |
| Supervisor rejects the pivot | Rework | Raise it by 30 Oct 2026 with the feasibility and survey evidence |
| Timeline slips | Unfinished features | Cut Could-haves first; never cut evaluation |

### 11.3 Open items

- [x] Supervisor approval of the pivot (D1)
- [x] Choose the local storage package: `sqflite` (D24)
- [x] ~~Choose red-flag questions and their action levels (D27)~~ (red-flag questions removed, D41); choose the dosage for wall slide and split squat from `docs/content/` research; set form thresholds from the baseline
- [x] ~~Confirm the local emergency step for urgent red-flag advice (Malaysia, D27)~~ (no longer needed, D41)
- [ ] Set form-rule thresholds after the Increment 1 baseline
- [x] Decide wall slide camera view: front view (spike, 26 Oct)
- [ ] Update IR problem statements and objectives to match this spec. D39 removes the posture check, so IR objective 1 (movement screening) is replaced, not stood in for; objective 2 becomes a guided starting point (D40); real-time form coaching becomes an objective. A "Changes since the proposal" section explains each change with its evidence
- [ ] Tell the supervisor about D31, the O6 result and D39–D42, in particular D39 (posture check out) and D41 (no red-flag questions)
- [x] Multi-day posture run, one 3-capture check a day on at least 3 days (O6): fail, MDC95 6.4° (2 Dec); D39
- [ ] Record wall slide takes (tuning and held-out) and split squat takes in one session; set the wall slide cue first (D26, D31)
- [ ] Recruit 3 UAT participants for stage 5 (D35); check with the supervisor whether a second rater labelling video of the developer (O3) needs any approval
- [x] ~~Replace the placeholder programme content in `assets/programme/` (red-flag questions, hips emphasis question, dosage, base programmes, rules, reason wording) with sourced content (D21); the list is in PR #6~~ (the programme content is removed, D47; the dosage in `exercise_catalogue.json` is sourced)
- [x] Tag `programme-engine-final` before the programme rule engine is removed (D47)
- [x] Build the placeholder guard with the intake screens (D19, PR #7)
- [x] Re-plan the remaining work and set the v1 exercise list (D20, D22; ordered stages, D35)
- [x] Set up CI to run `coach_core` tests on every push (NF-10, PR #3); architecture guards and pre-commit hook added (PR #10)
- [ ] *(On hold, developer's decision 7 Dec: the right side stays self-reported, D29.)* Right-leg split squat coachability test (about 30 minutes on the iPhone, D43): a few takes with the right side nearest the camera, run through the existing rep levels and depth cue; coach the right leg only if counts and cues hold
- [ ] Tag `posture-check-final` before the posture module is removed (D43)
- [ ] Write requirements for the D40 and D43 screens (disclaimer, home with expanding body-part cards, exercise screen, set summary, history entries) and the D42 features before building them; "Not sure where to start?" was dropped (D47)
