# Spoken cue wording research

27 Nov 2026 · research for D34 (per-rep spoken feedback) · input to the `cues` in `assets/exercises/*.json`

This document collects published guidance on how spoken corrections and confirmations in exercise coaching should be worded. It turns that guidance into wording rules and candidate sentences for the two v1 cues: uneven elbows in the wall slide and partial depth in the split squat. It recommends wording; it does not change any asset. No physiotherapist has reviewed it (D21).

The flow it serves (D34, decided 27 Nov): at the end of a faulty rep the app speaks one sentence made of an attention word, the problem, and the fix ("Wait, your elbows are uneven. Keep them level."). On the next rep, if the fault is gone, a short confirmation is spoken once ("That's it"). If the fault is still there, the correction is spoken again. Rep counts are also spoken. A rep takes about 1.5–2 s. Users are adult beginners with a minor self-noticed concern and no clinician present.

## 1. Method

- **Questions.** (1) Does an attention word before a correction help or harm, and which word? (2) Problem-then-fix or fix only, and internal or external focus? (3) What to say after a corrected rep, how often, and how to avoid overpraise? (4) Repeat the same words or vary them when a fault persists, and when to stop? (5) Length, pacing, plain language, tone and safety qualifiers.
- **Search.** Web search on 27 Nov 2026, preferring reviews, meta-analyses and the original experiments they cite, then voice-interface design guides from platform vendors.
- **Reading.** For most papers only the abstract, publisher record or citing papers were read, not the full text. Section 6 lists this per source. Claims below stay at the level of what the abstracts say.
- **Rules.** Every rule in section 3 names its source. Where no source covers a point, the rule is marked **design choice** and is not presented as evidence.

## 2. Evidence summary

### 2.1 Attention word before a correction

No study was found that tests a spoken attention word ("Wait", "Hold on", "Pause") before an exercise correction. The question is open; the points below are indirect.

- **Hazard words raise perceived hazard.** Work on printed warning signal words found that DANGER is read as more hazardous than WARNING or CAUTION, and that adding any signal word raises intended carefulness [12, 13]. "Wait" is not one of the tested words, but the finding implies that alarm words ("Stop", "Careful", "Warning", "No") would make a routine form correction sound like danger. That conflicts with the app's non-alarming, non-clinical tone.
- **Feedback that turns attention to the self harms performance.** Kluger and DeNisi's meta-analysis (607 effect sizes) found that over a third of feedback interventions lowered performance, and that feedback is less effective the more it draws attention away from the task and toward the self [8]. An attention word that sounds like a reprimand risks doing this; one that only signals "listen" does not.
- **Voice design guides prefer short, consistent signals.** Google's conversation design guide says non-verbal sounds (earcons) add cognitive load because users must learn them, and should be few, brief and used consistently [15]. A spoken word needs no learning, which favours a word over a tone, and favours using the same word every time.
- **Assessment.** "Wait" is one syllable, everyday, and carries no hazard meaning. It also names the behaviour the flow wants (stay at the start position until the sentence ends). "Hold on" is two words and longer. "Pause" may be heard as an instruction to pause the session. "Stop" sounds like a hazard signal. "Wait" is the best fit, but no evidence shows it works better than no prefix; this needs checking in the iPhone evaluation (section 5).

### 2.2 Problem-then-fix, and internal versus external focus

- **External focus.** Wulf's 15-year review [1] and the Chua et al. meta-analyses [2] (73 performance studies, 40 learning studies) report that instructions directing attention to the movement's effect (external focus) beat instructions about body movements (internal focus) for both performance and learning, with no moderation by age, health status or skill level [2]. More distant external foci did a little better than near ones in the few studies that tested it [2].
- **The effect is contested.** A 2024 Bayesian re-analysis by McKay et al. argues the external-focus advantage largely reflects reporting bias [3]. The conservative reading is: external wording is unlikely to hurt and may help, but it is not a guaranteed gain.
- **Rehabilitation practice.** Gokeler et al. report that physical therapists give internally focused feedback about 95% of the time and argue that external wording may transfer better [4]. Coaching texts recommend one cue, one focus point at a time, in short visual phrases [5, 6].
- **Problem-then-fix.** No study was found comparing "problem + fix" with "fix only" in spoken exercise cues. Kluger and DeNisi [8] support keeping the problem statement about the task ("one elbow is lower"), not about the person ("you're doing it wrong"). The OPTIMAL theory [9] holds that feedback which raises the learner's expectation of success helps learning, so the fix should be the part that carries the weight.
- **What this means for the two cues.** In the wall slide the only object in the scene is the wall, so a fully external cue is hard. "Slide both hands up the wall together" points at the hands' path on the wall, which is closer to external than "keep your elbows level". The app measures elbow height, not hand height, so a hand-based cue may not fix what is measured; section 4 offers both for testing. In the split squat "back knee toward the floor" uses the floor as an external reference and is a common coaching cue.

### 2.3 Confirmation after a corrected rep

- **Feedback after good trials helps learning.** Chiviacowsky and Wulf gave feedback on three of six throws: one group heard about its best three, the other about its worst three. Practice scores did not differ, but the "good trials" group retained more in a no-feedback test. The authors read this as a motivational effect [10]. This supports confirming a fixed rep.
- **Less feedback can be better.** Winstein and Schmidt found that giving knowledge of results on 50% of trials led to better retention than giving it on every trial [11]. Bandwidth feedback, given only when an error is outside a tolerance band, is a standard way to reduce frequency [14]. D34's design already works this way: it speaks only when a rep is faulty or when a fault is fixed, and says nothing on routine good reps beyond the count. Wulf and Shea caution that rules from simple lab tasks may not carry over to complex skills [16], and a study titled "Frequent external-focus feedback enhances motor learning" [7] suggests frequent feedback can help when it is worded with an external focus (task and details not checked). So this is supporting reasoning, not a tested rule for these exercises.
- **Overpraise.** Mueller and Dweck found that praising children for ability ("you must be smart") hurt later motivation more than praising effort [17]. The study was on children and on ability praise, so it transfers only loosely. Together with Kluger and DeNisi [8], it supports confirmations that name the task result ("That's it", "level now") rather than the person ("You're great"), and confirming once per fix rather than every rep.

### 2.4 Repeating a correction when the fault persists

- No study was found on whether a repeated spoken exercise correction should use the same or different words.
- **Consistency.** Google's guidance says repeated signals should be consistent so users link them to their meaning [15].
- **Tapering.** The same guide recommends making repeated prompts shorter, since users have already heard the long form [15]. Amazon's Alexa guide says to use the fewest simple statements that communicate clearly [18].
- **Assessment.** Keep the same key words (so the user recognises the cue) but drop the problem statement on a repeat: the user already knows the problem. Repeating the same correction many times in a row risks becoming nagging, which Kluger and DeNisi's finding on self-directed attention [8] warns against. A limit on repeats is a **design choice**; no source gives a number. D34 first used a limit of three; D38 (29 Nov) removed it (rule 8).

### 2.5 Length, pacing, plain language and tone

- **Brevity.** Both platform guides say to keep spoken responses short and use the fewest words that carry the meaning [15, 18]. Coaching texts favour short phrases with one focus [5, 6].
- **Speech rate.** Studies of broadcast English report about 160–170 words per minute [19]; BBC bulletins have been reported at 168 wpm (secondary source, not checked). Apple does not document a words-per-minute value for the iOS default text-to-speech rate [20]. This document uses **2.5 words per second (150 wpm) plus about 0.25 s per comma or full stop** as a cautious estimate. The real length must be measured on the iPhone (section 5).
- **The 2.5 s target cannot hold for the full D34 form.** At 2.5 words per second, 2.5 s is about six words. An attention word, a problem and a fix need about 8–12 words (3.5–5.5 s), including about 1.4 s for "if it's comfortable". That is longer than one rep. The D34 design relies on "Wait" making the user stop at the start position; if users keep going, the shorter repeat form (rule 7) is the fallback.
- **Tone.** Describe the movement, not the person, and avoid evaluative words ("wrong", "bad", "poor") [8]. This also keeps the cue inside the copy guard (NF-6), which blocks wording such as "you have poor …".
- **Safety qualifier.** The existing depth and range cues end with "if it feels comfortable". Any cue that asks the user to move further keeps a comfort qualifier, because no clinician is present and the app sets no clinical depth target (D21). Brevity never outranks this.

## 3. Wording rules

1. **One attention word: "Wait", followed by a comma.** Never "Stop", "Careful", "Warning", "No" or "Uh-oh", which read as hazard or reprimand [8, 12, 13]. Use it only on corrections, never on confirmations or counts.
2. **Problem, then fix, in two short sentences.** The problem names what the movement did ("one elbow is lower", "that one was shallow"), not what the person is ("you're lopsided"). The fix says what to do next time [8, 9].
3. **One fault per sentence.** If more than one fault is detected on a rep, speak only the highest-priority one [5, 6]. (Priority order is a **design choice** for the mechanism session.)
4. **Prefer an external reference in the fix when one exists and matches what is measured** (the floor, the wall) [1, 2, 4]. Where the external version would coach something other than the measured point, keep the plain body-part wording and say so.
5. **Plain everyday words.** No anatomical or technical terms (no "scapula", "flexion", "range of motion"). Short words a beginner already uses [15, 18].
6. **Keep "if it's comfortable" on any cue that asks for more range or depth,** on every repeat. Never on cues that only ask for evenness.
7. **Repeat form: same key words, no problem statement.** First correction: "Wait, [problem]. [Fix]." Same fault on the next rep: "Wait. [Fix]." [15].
8. **No repeat limit (design choice, D38, 29 Nov).** Correct every rep that still has the fault: the full form the first time, the repeat form (rule 7) on each further rep in a row. This replaces the first recommendation here, to go quiet after three corrections in a row: on the iPhone the developer read the silence that followed as the half reps being accepted. Sets are short (1–2 sets of 10), so the extra speech is small. The trade-off: feedback on every attempt may build reliance on it (the guidance hypothesis; compare [11]), which this design accepts for a short-session prototype.
9. **Confirm once, about the task.** When a fault is fixed, say "That's it." once. Do not confirm again on later good reps; the rep count is enough [10, 11, 14]. No superlatives ("Perfect!", "Amazing!") and no praise of the person [17].
10. **Length budget.** Correction ≤ 12 words (about 5.5 s), repeat ≤ 7 words (about 3.5 s), confirmation ≤ 3 words (about 1 s). Measure on the device and cut words if the real time is longer.
11. **No diagnosis, cause or posture-outcome wording** (NF-6, D32). The cue talks about this rep only. Never "improve your posture", "fix your shoulders", or any reason the fault happens.
12. **Speech must not cut itself off.** `TtsSpeaker.say` in `lib/platform/speech/speaker.dart` calls `stop()` before speaking, so a rep count spoken while a correction is playing would cut the correction short. The mechanism should not start the next utterance until the current one ends, or should drop the count when a correction is playing. (Implementation note for the mechanism session, not a wording rule.)

## 4. Recommended sentences

Lengths are estimates at 2.5 words per second plus 0.25 s per comma or full stop (section 2.5). Measure them on the iPhone before choosing.

### 4.1 Wall slide: uneven elbows (correction)

The app measures elbow height on each side. The current asset text is "Keep both elbows at the same height." (7 words, about 3 s).

| Use | Sentence | Words | Est. length | Notes |
| --- | --- | --- | --- | --- |
| **First correction (recommended)** | Wait, one elbow is lower. Keep them level. | 8 | ~3.7 s | Plain; names what was measured; neutral "one elbow" avoids blaming |
| First correction (developer's example) | Wait, your elbows are uneven. Keep them level. | 8 | ~3.7 s | Equally fine; "uneven" is three syllables, so slightly longer when spoken |
| First correction (external variant, to test) | Wait, one arm is lower. Slide both hands up together. | 10 | ~4.5 s | Refers to the hands' path on the wall (closer to external focus, rule 4). Hands level may not mean elbows level; test against recordings before using |
| **Repeat** | Wait. Keep your elbows level. | 5 | ~2.5 s | Rule 7 |

No comfort qualifier: the cue asks for evenness, not more range (rule 6).

### 4.2 Split squat: partial depth (correction)

The app measures the front knee angle. The current asset text is "Lower a little further, if it feels comfortable." (8 words, about 3.5 s).

| Use | Sentence | Words | Est. length | Notes |
| --- | --- | --- | --- | --- |
| **First correction (recommended)** | Wait, that one was shallow. Lower your back knee, if it's comfortable. | 12 | ~5.5 s | External-ish reference (back knee toward the floor) that deepens the front knee; keeps the qualifier |
| First correction (shorter) | Wait, not quite low enough. Go a little lower, if it's comfortable. | 12 | ~5.5 s | No body part named; same length, vaguer |
| First correction (shortest) | Wait, a bit shallow. Go lower, if it's comfortable. | 9 | ~4.3 s | Use if the measured length of the recommended form is too long |
| **Repeat** | Wait. Back knee lower, if it's comfortable. | 7 | ~3.3 s | Rule 7; qualifier kept (rule 6) |

"Lower your back knee" is already a common split squat cue, but whether it moves the measured front knee angle as intended should be checked on the fixtures, not assumed.

### 4.3 Confirmation after a fixed rep (both exercises)

| Use | Sentence | Words | Est. length | Notes |
| --- | --- | --- | --- | --- |
| **Recommended** | That's it. | 2 | ~1.0 s | Developer's choice; about the task, not the person; short enough to fit before the next rep |
| Specific variant, wall slide | That's it, level. | 3 | ~1.4 s | Names what improved; optional |
| Specific variant, split squat | That's it, good depth. | 4 | ~1.8 s | Optional; slightly long |
| Avoid | Perfect! / Great job! / You're doing amazing! | | | Superlative or person-directed praise (rule 9) |

Copy check: none of these sentences names a cause, condition or cure, claims a posture change, or uses "you have"; they fit the NF-6 guard's patterns and intent.

### 4.4 Squat: partial depth and trunk lean (sprint module E1, 8 Dec 2026)

Proposed for the squat's two candidate cues (pre-registration section 6). A cue ships only if its rule passes the held-out criteria; otherwise its rule keeps `threshold: null` and the sentences are not spoken.

**Partial depth.** The app measures the near-side knee angle at the rep's lowest point.

| Use | Sentence | Words | Est. length | Notes |
| --- | --- | --- | --- | --- |
| **First correction (recommended)** | Wait, that one was shallow. Sit a little lower, if it's comfortable. | 12 | ~5.5 s | Same problem words as the split squat ("shallow"); "sit" matches the setup's "sit the hips back and down"; qualifier kept (rule 6) |
| **Repeat** | Wait. Sit lower, if it's comfortable. | 6 | ~3.0 s | Rule 7 |

**Trunk lean.** The app measures the tilt of the near-side hip-to-shoulder line from vertical; the rule uses the rep's largest tilt.

| Use | Sentence | Words | Est. length | Notes |
| --- | --- | --- | --- | --- |
| **First correction (recommended)** | Wait, your chest tipped forward. Keep your chest up. | 9 | ~4.1 s | Names what the movement did, not the person; no comfort qualifier, since it does not ask for more range (rule 6) |
| First correction (external variant, to test) | Wait, your chest tipped forward. Show your chest to the wall ahead. | 12 | ~5.3 s | External reference (rule 4); only works if a wall or object is ahead, which the setup does not promise |
| **Repeat** | Wait. Keep your chest up. | 5 | ~2.5 s | Rule 7 |

Confirmation: "That's it." (section 4.3). If both faults occur on one rep, the higher-priority rule speaks (rule 3); the proposed order is partial depth first, as in the split squat. Copy check: no cause, condition, cure or posture-outcome wording (NF-6).

## 5. Limitations

- **No direct evidence on the attention word.** The case for "Wait" rests on indirect findings (hazard words, self-directed feedback, voice design guides). Whether it makes users pause, startles them, or annoys them over a session is untested. Check it in the iPhone evaluation (`docs/evaluation/`) by asking after the session and by watching whether the user stops at the start position.
- **External-focus evidence is contested** [3], and most studies used young adults and lab or sport tasks, not home exercise for beginners.
- **Most sources were read only as abstracts or citing papers** (section 6). Effect sizes and details quoted come from abstracts.
- **Lengths are estimates.** No source gives a words-per-minute figure for the iOS default voice [20]. The real spoken length depends on the voice, the rate and punctuation. Time each sentence on the iPhone and update the table.
- **The 2.5 s goal and the D34 sentence form conflict** (section 2.5). The design depends on the user pausing.
- **Mueller and Dweck [17] studied children and ability praise.** Its use here is by analogy.
- **Having no repeat limit (rule 8) and the fault priority (rule 3) are design choices.** No source says when to stop repeating a spoken correction, and correcting every faulty rep goes against the findings on less frequent feedback (section 2.3) and may sound like nagging (section 2.4).
- **No physiotherapist review and no user testing** (D21).

## 6. References

Reading level: **A** = abstract, publisher or index record only; **C** = known through citing papers or a secondary summary; **W** = web page read via search summary. No full text was read for any paper.

1. Wulf, G. (2013). Attentional focus and motor learning: a review of 15 years. *International Review of Sport and Exercise Psychology*, 6(1), 77–104. (A)
2. Chua, L.-K., Jimenez-Diaz, J., Lewthwaite, R., Kim, T., & Wulf, G. (2021). Superiority of external attentional focus for motor performance and learning: Systematic reviews and meta-analyses. *Psychological Bulletin*, 147(6), 618–645. doi:10.1037/bul0000335 (A)
3. McKay, B., et al. (2024). Reporting bias, not external focus: A robust Bayesian meta-analysis and systematic review of the external focus of attention literature. *Psychological Bulletin*, 150(11). (A; full author list and pages not verified)
4. Gokeler, A., Benjaminse, A., Hewett, T. E., Paterno, M. V., Ford, K. R., Otten, E., & Myer, G. D. (2013). Feedback techniques to target functional deficits following anterior cruciate ligament reconstruction: implications for motor control and reduction of second injury risk. *Sports Medicine*, 43(11), 1065–1074. doi:10.1007/s40279-013-0095-0 (A; volume, issue, pages and author list not verified)
5. Benz, A., Winkelman, N., Porter, J., & Nimphius, S. (2016). Coaching instructions and cues for enhancing sprint performance. *Strength and Conditioning Journal*, 38(1), 1–11. doi:10.1519/SSC.0000000000000185 (A)
6. Winkelman, N. (2020). *The Language of Coaching: The Art and Science of Teaching Movement*. Human Kinetics. (C; book not read)
7. Wulf, G., Chiviacowsky, S., Schiller, E., & Ávila, L. T. G. (2010). Frequent external-focus feedback enhances motor learning. *Frontiers in Psychology*, 1, 190. doi:10.3389/fpsyg.2010.00190 (A; author initials not verified)
8. Kluger, A. N., & DeNisi, A. (1996). The effects of feedback interventions on performance: A historical review, a meta-analysis, and a preliminary feedback intervention theory. *Psychological Bulletin*, 119(2), 254–284. (A)
9. Wulf, G., & Lewthwaite, R. (2016). Optimizing performance through intrinsic motivation and attention for learning: The OPTIMAL theory of motor learning. *Psychonomic Bulletin & Review*, 23(5), 1382–1414. doi:10.3758/s13423-015-0999-9 (A)
10. Chiviacowsky, S., & Wulf, G. (2007). Feedback after good trials enhances learning. *Research Quarterly for Exercise and Sport*, 78(2), 40–47. (A; issue and pages not verified)
11. Winstein, C. J., & Schmidt, R. A. (1990). Reduced frequency of knowledge of results enhances motor skill learning. *Journal of Experimental Psychology: Learning, Memory, and Cognition*, 16(4), 677–691. (C; issue number not verified)
12. Wogalter, M. S., Kalsher, M. J., Frederick, L. J., Magurno, A. B., & Brewster, B. M. (1998). Hazard level perceptions of warning components and configurations. *International Journal of Cognitive Ergonomics*, 2(1–2), 123–143. (C; author list, venue and pages not verified)
13. Lim, R. W., & Wogalter, M. S. (2004). Printed warning statements and signal words on intended carefulness. (C; venue not verified)
14. Sherwood, D. E. (1988). Effect of bandwidth knowledge of results on movement consistency. *Perceptual and Motor Skills*, 66(2), 535–542. (A; findings known only through citing papers)
15. Google. Conversation design: Earcons; Language. developers.google.com/assistant/conversation-design (W, accessed 27 Nov 2026; Google Assistant actions have since been retired, so these pages may be archived)
16. Wulf, G., & Shea, C. H. (2002). Principles derived from the study of simple skills do not generalize to complex skill learning. *Psychonomic Bulletin & Review*, 9(2), 185–211. doi:10.3758/BF03196276 (A)
17. Mueller, C. M., & Dweck, C. S. (1998). Praise for intelligence can undermine children's motivation and performance. *Journal of Personality and Social Psychology*, 75(1), 33–52. (A; pages not verified)
18. Amazon. Alexa design principles: Be brief; Best practices for text responses. developer.amazon.com/alexa (W, accessed 27 Nov 2026)
19. Tauroza, S., & Allison, D. (1990). Speech rates in British English. *Applied Linguistics*, 11(1), 90–105. (C; the 160–170 wpm figure is inferred from a citing paper, not read in the original)
20. Apple. AVSpeechUtterance `rate` documentation. developer.apple.com/documentation/avfaudio/avspeechutterance/rate (W, accessed 27 Nov 2026)
