# Formly release handoff

The developer confirmed the **v1.0.0 freeze on 15 December 2026 (Malaysia time)**. The last app commit is [`4767851`](https://github.com/lollwhat/posture_coach/commit/4767851551baff1cf10a67b07147d5dac3818f01) ([#126](https://github.com/lollwhat/posture_coach/pull/126)). Only documentation changed between that revision and the source tag. See the [source submission guide](source-submission.md).

## Frozen scope

Users choose a single exercise, a custom routine or a preset and set their own dose. Formly tracks wall slides from the front and split squats from the side. It tracks the left leg only. The user reports the right side with Done or Skip. Hitting a visual target and counting a rep are separate events. The app does not grade posture, diagnose conditions or recommend exercises.

Home includes finished standalone runs with saved work. History’s Routines view excludes standalone runs. The [December PR map](sprint-spec-v0.5.md#december-release-changes) documents the shipped behaviour where older plans differ. Additional exercises were cut (D60). Personal targets and skeleton replay were deferred.

## Verification

[Main CI](https://github.com/lollwhat/posture_coach/actions/runs/49338568795) passed. Flutter passed 1,062 tests each with system speech and with `HEART_VOICE=true`. The developer reported passing all requested iPhone preview checks, including storage and the portrait retest with rotation lock off. The preview used private Heart audio. Standard builds use system speech. Heart clips and builds containing them remain private.

The [verification record](progress.md#december-release-verification) describes coverage and storage failure cases. No Android hardware result is recorded.

## Evaluation and submission

Three participants are scheduled for user acceptance testing on 16 December 2026, also submission day. No participant outcomes are recorded. Record completion of the [O4 tasks](requirements.md#10-evaluation-and-measurable-objectives) per participant without recording video or landmarks.

The [research results](progress.md#objectives-section-10) have limits. The developer labelled their own recordings. REHAB24-6 used MediaPipe and different movements from the app’s ML Kit exercises. Incorrect lunges were often deeper, so those labels cannot establish how reliably Formly detects shallow split squats. Timing measurements predate Heart and cover short sets only.
