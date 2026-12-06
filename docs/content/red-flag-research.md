# Red-flag question research (IQ-2, NF-7, D21)

Status: research shortlist for the developer to choose from. Not yet in `assets/`. Drafted 20 Nov 2026. The developer chose C3 and C4 on 26 Nov (PR #18).

Nothing here has been reviewed by a clinician (D21). Every question traces to a published source, and the report must say so (see Limitations).

## 1. Method

**Question.** Which yes/no questions should stop the flow (IQ-2) for an adult (18+) starting low-intensity, bodyweight, standing corrective exercises (wall slide, split squat; possibly half-kneeling hip flexor stretch and standing W-pull) for a minor, self-noticed shoulder/upper-back or hip concern?

**Searched (20 Nov 2026).** Web search, then the primary pages or PDFs where they could be reached:

1. General pre-exercise screening tools: PAR-Q+ (PAR-Q+ Collaboration), Get Active Questionnaire (CSEP), ACSM pre-participation screening (Riebe et al., 2015).
2. Musculoskeletal red flags: the IFOMPT international red-flag framework (Finucane et al., 2020), NICE NG59 and NICE CKS (shoulder pain; low back pain), and the NHS website's public "when to get help" lists for back pain, sciatica, shoulder pain and hip pain.
3. The scope exclusions in `docs/requirements.md` section 2 (acute injury, post-surgical rehabilitation, under 18).

**Inclusion criteria for a source.** Published by a named professional body, government health service or peer-reviewed journal; current (still the publisher's live version); its text was actually read. A source whose content could not be read is listed, but no question rests on it alone.

**Inclusion criteria for a question.**

- Answerable by a layperson with yes or no, without examination or tests.
- A "yes" plausibly means the person should see a professional before these exercises, according to the source.
- Phrased as a question ending in "?", one sentence, never stating a condition (passes `test/architecture/copy_guard_test.dart`: condition and diagnosis words appear only inside a question).
- Does not exclude the target user by design: the target user has a minor concern, so a question that almost every target user would answer "yes" to is rejected or narrowed.

**Wording labels.** *Verbatim* = the source's exact words. *Adapted* = the source's meaning, reworded or merged. *New-from-source* = the developer's own wording of a criterion the source states in clinical or different terms.

### What could and could not be read

| Source | Read? | Notes |
| --- | --- | --- |
| PAR-Q+ 2025 form (page 1) | Yes, full text of page 1 | From the official PDF on eparmedx.com |
| PAR-Q+ terms and conditions; how-to-cite page | Yes | eparmedx.com |
| CSEP Get Active Questionnaire (GAQ) and its Reference Document | Yes, full text | Copies hosted by the Government of Newfoundland and Labrador; csep.ca refused connections |
| NHS website: back pain, sciatica, shoulder pain, hip pain; terms and conditions | Yes | nhs.uk |
| NICE reuse terms | Search-result text from nice.org.uk pages only | The pages returned HTTP 403 to automated fetches |
| NICE CKS shoulder pain, low back pain; NICE NG59 | **No** | HTTP 403. Not used as a basis for any question |
| Finucane et al. 2020 (IFOMPT framework) | Abstract and bibliographic record only | Full text behind JOSPT; repository copies refused access. Decision-tool contents **not verified** |
| Riebe et al. 2015 (ACSM) | Bibliographic record and summaries only | Full text paywalled (HTTP 402). Symptom list **not verified** |

## 2. Candidate questions

Recommendation key: **Include** (in the recommended set), **Optional** (defensible to add; trade-off noted), **Exclude** (with the reason).

| # | Proposed wording | Source(s) | Wording | Why it matters for these exercises | Rec. |
| --- | --- | --- | --- | --- | --- |
| C1 | Do you get pain, discomfort or pressure in your chest at rest, during daily activities or when you exercise? | PAR-Q+ Q2 [S1]; GAQ Q1A [S3]; NHS back pain, "chest pain" under call 999 [S6] | Adapted | Exertional chest symptoms are the core of every general pre-exercise screen; split squats and W-pulls are mild exertion | **Include** |
| C2 | In the last 12 months, have you fainted, or lost your balance because of dizziness? | PAR-Q+ Q3 [S1]; GAQ Q1C, Q1E [S3] | Adapted (PAR-Q+'s 12-month window) | All exercises are done standing or half-kneeling; the split squat challenges balance; the user is alone with a phone | **Include** |
| C3 | Has a doctor or other health professional told you to avoid or change some types of physical activity, or to exercise only under supervision? | PAR-Q+ Q7 [S1]; GAQ Q3 [S3] | Adapted (merges both) | Respects existing professional advice; also catches people in post-surgical or supervised rehabilitation (scope exclusion, section 2) | **Include** |
| C4 | Did your shoulder, back or hip problem start after a fall, accident or injury, or are you recovering from an operation? | NHS shoulder pain ("started after an injury or accident"), hip pain ("after a fall or injury"), back pain ("after a serious accident") [S5–S7]; scope exclusions in `docs/requirements.md` section 2 | New-from-source | Acute injury and post-surgical rehabilitation are out of scope; loading an injured or operated joint without assessment is the main musculoskeletal risk here | **Include** |
| C5 | Do you currently have pain or swelling anywhere in your body that limits what you can do physically? | GAQ Q2 [S3]; PAR-Q+ Q6 [S1] | Adapted | v1 is for a *minor* concern with no pain red flags (section 3); pain that already limits activity is outside that. See the over-exclusion note below | **Include** |
| C6 | Do you feel feverish or generally unwell, or hot, cold and shivery? | NHS back pain, shoulder pain, hip pain [S5–S7]; PAR-Q+ "delay becoming more active if … temporary illness, such as a cold or fever" [S1]; GAQ "delay … if you are not feeling well" [S3] | Adapted | Musculoskeletal pain with fever or feeling unwell is an urgent-referral sign on all three NHS pages; also a general "delay activity" sign | **Include** |
| C7 | Do you have numbness, tingling or weakness in both legs, numbness around your genitals or bottom, or new problems controlling your bladder or bowels? | NHS back pain and sciatica, call 999 / go to A&E lists [S6, S8]; topic also in Finucane et al. [S10] (contents not verified) | Adapted (merges the emergency items into one question) | Emergency spinal signs; a hip/low-back user may attribute them to "stiff hips". Split squat and hip flexor stretch load the lumbar region | **Include** |
| C8 | Has your shoulder or hip changed shape, become badly swollen, changed colour, or felt hot to the touch? | NHS shoulder pain ("changed shape or is badly swollen", "hot or cold to touch") [S5]; NHS hip pain ("swollen and feels hot", "skin … changed colour") [S7] | Adapted | Region-specific urgent signs for exactly the two v1 regions | **Include** |
| C9 | Did your pain start suddenly and severely, or is it getting worse quickly? | NHS shoulder pain ("sudden or very bad shoulder pain"), back pain ("severe pain that starts suddenly, or it's getting worse quickly"), hip pain ("severe hip pain that started suddenly") [S5–S7] | Adapted | Not a minor, self-noticed concern | Optional: largely covered by C4 and C5; add if the screen can take a ninth item |
| C10 | Do you have pins and needles or loss of feeling in your arm or shoulder that does not go away? | NHS shoulder pain [S5] | Adapted | Shoulder-region nerve sign; wall slide and W-pull load the arm overhead | Optional: shoulder-only; could be asked only when the shoulders region is selected (the current data shape has no per-region red flags) |
| C11 | Has a doctor ever told you that you have a heart condition or high blood pressure? | PAR-Q+ Q1 [S1]; GAQ Q1A–B [S3] | Adapted | Standard item, but both tools route a "yes" to *further questions*, not a stop; the GAQ says activity is "likely to be beneficial" for treated high blood pressure. A stop here would exclude many people the source tools clear | Exclude (C1, C2, C3 cover the symptom side) |
| C12 | Have you been diagnosed with a long-term medical condition, or do you take prescribed medicine for one? | PAR-Q+ Q4–Q5 [S1]; GAQ Q4 [S3] | Adapted | Same as C11: both tools ask follow-up questions or advise a professional consultation, not a stop. The app has no follow-up pathway | Exclude |
| C13 | Have you ever been treated for cancer? | Finucane et al. [S10] (malignancy domain; contents not verified); NICE CKS (not read) | New-from-source | A history of cancer is commonly cited as a spinal red flag, but this could not be verified from a readable source in this search | Optional, **only if** the developer verifies it in the full text of [S10] via the APU library; otherwise exclude |
| C14 | Are you pregnant? | PAR-Q+ "delay becoming more active if … you are pregnant" and talk to a practitioner [S1]; GAQ "physical activity is also an important part of a healthy pregnancy" [S3] | Verbatim-style | The two sources disagree on whether it should delay activity; neither treats it as a red flag | Exclude as a stop; could be an advisory note instead (not a red flag) |
| C15 | Are you under 18? | `docs/requirements.md` ON-2, section 3 | n/a | Already enforced at onboarding (ON-2) | Exclude (duplicate) |

**Over-exclusion note (C5).** The PAR-Q+ Q6 wording ("a bone, joint, or soft tissue … problem that could be made worse by becoming more physically active", within 12 months) would catch nearly every target user, who by definition has a shoulder or hip concern. C5 uses the GAQ's narrower test (pain or swelling that *affects your ability to be physically active*). UAT should watch whether participants with an ordinary "stiff hips" concern answer C5 "yes"; if they do, the wording needs revisiting, not the gate.

**Any "yes" stops the flow.** The app has one outcome for a "yes" (NF-7). The PAR-Q+ and GAQ instead route a "yes" to follow-up questions or advice. That is why C11, C12 and C14 are excluded: copying them into a hard stop would over-exclude relative to the source tools.

## 3. Recommended set (8 questions)

For `redFlagQuestions`, in this order (general first, then region-specific):

1. **C1** Do you get pain, discomfort or pressure in your chest at rest, during daily activities or when you exercise?
2. **C2** In the last 12 months, have you fainted, or lost your balance because of dizziness?
3. **C3** Has a doctor or other health professional told you to avoid or change some types of physical activity, or to exercise only under supervision?
4. **C6** Do you feel feverish or generally unwell, or hot, cold and shivery?
5. **C4** Did your shoulder, back or hip problem start after a fall, accident or injury, or are you recovering from an operation?
6. **C5** Do you currently have pain or swelling anywhere in your body that limits what you can do physically?
7. **C8** Has your shoulder or hip changed shape, become badly swollen, changed colour, or felt hot to the touch?
8. **C7** Do you have numbness, tingling or weakness in both legs, numbness around your genitals or bottom, or new problems controlling your bladder or bowels?

A shorter set of 6 (if the screen is too long in UAT): C1, C2, C3, C4, C5, C7. This drops C6 and C8, which are partly covered by C4 and C5 but lose the fever and region-specific signs.

Each item is one sentence ending in "?", names no condition, and makes no claim about the user, so it fits the copy guard as written. Not run against the guard: no asset was edited (task scope).

Suggested `source` values for the JSON, per item: the source IDs from section 6, e.g. `"source": "Adapted from NHS website shoulder pain and hip pain pages (OGL v3.0), reviewed 2023-05-22 / 2025-11-20; see docs/content/red-flag-research.md C8"`.

## 4. Licensing and attribution

Not legal advice; the developer should confirm with the supervisor, and with the publisher where noted.

| Source | Owner and terms (as read 20 Nov 2026) | What it means for this app |
| --- | --- | --- |
| PAR-Q+ [S1, S2] | Copyright PAR-Q+ Collaboration, all rights reserved. Unmodified official versions are free for "individual, clinical, educational, and non-commercial research purposes". Prior written authorization is required to "modify, adapt, translate, or incorporate" the materials into independently developed instruments, products or services, and also to incorporate them into "mobile applications". Citation "does not, in itself, constitute authorization". Contact: eparmedx@gmail.com | **Concern.** Reproducing or adapting PAR-Q+ questions inside the app needs written permission, even for a student project. Options: (a) email the Collaboration now for permission to use adapted wording in a non-commercial student prototype (permission may take weeks); (b) keep the recommended set in the developer's own wording and cite the PAR-Q+ in the report as a source that covers the same topics, not as the source of the text. C1–C3 and C5 are worded independently of the PAR-Q+, and each topic is also in the GAQ and/or NHS pages, but whether similar questions on the same topics count as an "adaptation" is a judgement for the supervisor. Do not show the PAR-Q+ name in the app as if the app were the PAR-Q+ |
| CSEP Get Active Questionnaire [S3, S4] | "© Canadian Society for Exercise Physiology, 2017. All rights reserved." No reuse licence was found on the forms or the CSEP store pages read | **Concern.** Treat like the PAR-Q+: do not copy GAQ wording verbatim into the app without CSEP's permission. Cite in the report |
| NHS website [S5–S9] | Content released under the Open Government Licence v3.0, which allows copying and adapting, "including commercially". For **adapted** content the attribution must be "Contains public sector information licensed under the Open Government Licence v3.0", and the adapted content must **not** be attributed to the NHS website or cite the NHS as its source. No implied NHS endorsement; logos excluded. The site says it is "intended for use only by people who live in England" | Usable. Put the OGL v3.0 statement in the app's about/credits screen; do not say "questions from the NHS" in the app. Citing the pages in the academic report is ordinary referencing and is separate from the in-app attribution. Note the audience difference (APU's users are not in England) in the limitations |
| NICE (NG59, CKS) [S11] | NICE content is reusable under the NICE UK Open Content Licence in the UK only; CKS is **not** covered by that licence; use outside the UK (including in a product or service) needs written permission and a signed licence | Not used for any wording. Do not reproduce CKS text in the app or the report beyond citation |
| Finucane et al. 2020 [S10] | Journal article (JOSPT); no open licence found on the repository record | Cite only; no wording taken |
| Riebe et al. 2015 [S12] | Journal article (Med Sci Sports Exerc) | Cite only, for the principle that screening rests on symptoms and known disease rather than risk-factor profiling |

## 5. Limitations (for the report)

> The red-flag questions were selected by the developer from published pre-exercise screening tools (PAR-Q+, Get Active Questionnaire) and public health-service guidance (NHS website), and were not reviewed or validated by a physiotherapist or other clinician, because none was available to the project (D21). The questions were adapted to a yes/no format in which any "yes" stops the programme, which is more conservative than the source tools, which route a "yes" to further questions; this may exclude some people the source tools would clear, and the adapted wording has not been tested for sensitivity, specificity or comprehension beyond three UAT participants. Published reviews note that most musculoskeletal red flags lack high-quality evidence of diagnostic accuracy and are intended to support clinical reasoning, not to stand alone (Finucane et al., 2020); a self-report questionnaire cannot replace that reasoning. The NHS guidance used is written for people living in England and the app's intended users are not, so local health-service advice may differ. Copyrighted screening tools were not reproduced verbatim; permission to adapt them [was / was not] obtained.

Further points to state if relevant:

- The clinical content of the IFOMPT framework and NICE CKS could not be read in full during this search, so no question relies on them alone.
- The red flags are self-reported and depend on honest answers (an existing assumption in `docs/requirements.md`).

## 6. References

All accessed 20 Nov 2026.

- **[S1]** PAR-Q+ Collaboration. *The Physical Activity Readiness Questionnaire for Everyone (PAR-Q+)*, 2025 version (page 1 dated 01-11-2024, "Copyright © 2025 PAR-Q+ Collaboration"). https://eparmedx.com/wp-content/uploads/2025/01/PARQPlus2025Fillable.pdf
- **[S2]** PAR-Q+ Collaboration. *Terms and conditions*; *How to cite*. eparmedx.com. https://eparmedx.com/about/terms-and-conditions/ ; https://eparmedx.com/how-to-cite/ . Requested citations include: Warburton DER, Jamnik VK, Bredin SSD, Gledhill N. *The Physical Activity Readiness Questionnaire for Everyone (PAR-Q+) and Electronic Physical Activity Readiness Medical Examination (ePARmed-X+)*. Health & Fitness Journal of Canada, 4(2), 3–17, 2011. https://doi.org/10.14288/hfjc.v4i2.103 ; and Bredin SSD, Gledhill N, Jamnik VK, Warburton DER. *PAR-Q+ and ePARmed-X+: new risk stratification and physical activity clearance strategy for physicians and patients alike*. Canadian Family Physician, 59(3), 273–277, 2013. https://www.cfp.ca/content/59/3/273
- **[S3]** Canadian Society for Exercise Physiology. *Get Active Questionnaire*. CSEP, 2017. Copy read: https://www.rnc.gov.nl.ca/files/PFA-Get-Active-Questionnaire.pdf ; publisher page: https://store.csep.ca/pages/getactivequestionnaire
- **[S4]** Canadian Society for Exercise Physiology. *Get Active Questionnaire – Reference Document: advice on what to do if you have a YES response*. CSEP, 2017. Copy read: https://www.gov.nl.ca/tcar/files/Get-Active-Questionnaire-Reference-Document.pdf
- **[S5]** NHS. *Shoulder pain*. NHS website, page last reviewed 22 May 2023 (next review was due 22 May 2026; check for an update before release). https://www.nhs.uk/conditions/shoulder-pain/
- **[S6]** NHS. *Back pain*. NHS website, page last reviewed 5 Mar 2026. https://www.nhs.uk/conditions/back-pain/
- **[S7]** NHS. *Hip pain in adults*. NHS website, page last reviewed 20 Nov 2025. https://www.nhs.uk/conditions/hip-pain/
- **[S8]** NHS. *Sciatica*. NHS website, page last reviewed 3 Dec 2024. https://www.nhs.uk/conditions/sciatica/
- **[S9]** NHS. *Terms and conditions* (sections 3.3–3.12, Open Government Licence). NHS website. https://www.nhs.uk/our-policies/terms-and-conditions/ ; Open Government Licence v3.0: https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/
- **[S10]** Finucane LM, Downie A, Mercer C, Greenhalgh SM, Boissonnault WG, et al. *International Framework for Red Flags for Potential Serious Spinal Pathologies*. Journal of Orthopaedic & Sports Physical Therapy, 50(7), 350–372, 2020. https://doi.org/10.2519/jospt.2020.9971 (record and abstract read at https://eprints.lancs.ac.uk/id/eprint/222830; full text not read)
- **[S11]** National Institute for Health and Care Excellence. *Reusing our content*; *Use of our content internationally*. NICE. https://www.nice.org.uk/re-using-our-content ; https://www.nice.org.uk/reusing-our-content/use-of-our-content-internationally (read via search-result text only; pages refused automated access)
- **[S12]** Riebe D, et al. *Updating ACSM's Recommendations for Exercise Preparticipation Health Screening*. Medicine & Science in Sports & Exercise, 47(11), 2473–2479, 2015. https://doi.org/10.1249/MSS.0000000000000664 (full text not read)

Not cited for content because they could not be read: NICE CKS *Shoulder pain* (https://cks.nice.org.uk/topics/shoulder-pain/), NICE CKS *Back pain – low (without radiculopathy)* (https://cks.nice.org.uk/topics/back-pain-low-without-radiculopathy/), NICE NG59 *Low back pain and sciatica in over 16s* (https://www.nice.org.uk/guidance/ng59).

## 7. Next steps for the developer

1. Choose the set (8 or 6). Done 26 Nov: C3 and C4 only (PR #18).
2. Decide on PAR-Q+ permission: email eparmedx@gmail.com now if adapted PAR-Q+ wording is wanted, or confirm with the supervisor that independently worded questions citing PAR-Q+/GAQ as topic sources are acceptable.
3. Optional: get the full text of Finucane et al. 2020 through the APU library to decide C13 and to strengthen the C7 citation.
4. (Not done: the red-flag questions and `intake_questions.json` were removed, D41, D47; the file is at tag `programme-engine-final`.) Then replace `rf_placeholder_*` in `assets/programme/intake_questions.json` (a separate change with its own branch and PR), with each item's `source` naming the IDs above, and add the OGL v3.0 statement to the about/credits screen.
