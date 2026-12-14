# Heart US · private iPhone candidate

System speech is the default. The opt-in candidate is for local evaluation only.
Keep the bank, builds containing it and all rendering inputs private pending
rights review. No model, synthesizer runtime, new plugin, permission or network
request is added to the app.

## Build from the repository root

If the bank is already staged, omit the file argument on the first line.
Use a private backup outside the checkout before removing a worktree.

```sh
python3 -B tool/heart/stage.py /path/to/private/Heart.bank
flutter build ios --release --dart-define=HEART_VOICE=true
cmp .build/heart/Heart.bank build/ios/iphoneos/Runner.app/Heart.bank
```

Add `--no-codesign` for a compilation check. The signed command uses the
project's existing signing setup. Neither command installs anything.
To return to system speech run `flutter build ios --release` without the
define and check `test ! -e build/ios/iphoneos/Runner.app/Heart.bank`.
Use the Flutter command each time to refresh Xcode's generated defines.

The Xcode phase runs every build and removes any previous product copy before
optionally copying the bank from ignored `.build/heart/`. Any conflicting
`HEART_VOICE` value vetoes packaging in either order. A missing bank gives a
build warning and system speech. Android always uses the existing TTS path.
Normal builds need no private files. Staging validates keys and PCM structure and prints a digest. Compare it with
the trusted private backup before use. Local rerenders may differ, so the
build does not pin the audio digest. The candidate bank is 24,972,227 bytes,
SHA-256 `3656691abbea78705edd90a19d9a55051ac1ba0e2c1f0edb4850b18cfdb33a80`.

## Guidance audition · 14 December 2026

Only iOS with `HEART_VOICE=true` requests these lines. Durations come from
the private PCM render, excluding device startup. Seven new keys extend the
253-segment bank. The turn instruction reuses an existing clip.

| Spoken line | Trigger | Seconds |
| --- | --- | ---: |
| Next up, wall slides. Face the phone. | Later routine step, front view | 2.302 |
| Next up, split squats. Turn so your left side faces the phone. | Later routine step, left side tracked | 3.508 |
| Five seconds left. | First tick down to five on the set summary | 1.234 |
| Workout complete. Nicely done. | Last summary after all planned work | 1.979 |
| Check your summary. | Last set summary with incomplete work | 0.992 |

Change-over speech is offered once before setup, after any rest. Start,
Skip, End, pause and disposal cancel it. The first step and standalone
setup keep the usual greeting. Rest and transition lines yield to active
speech. The timer never waits for speech. Ending rest early cancels the
set's audio. Extending a rest cannot trigger a second reminder.

The voice commands switch controls microphone input only. Turning it off
keeps spoken coaching enabled. Manual Stop before a summary cancels the
current set's greeting or correction so the summary prompt can play. A
replacement voice reply keeps priority.

Completion uses the existing target event for every coached side and
requires Done for each untracked side. A run-local set of step and set
numbers prevents double credit. On a final tracked count the completion
line replaces “Done.” in the same utterance, preserving any correction.
On a self-paced side, Done or Skip retires the handoff first. The neutral
line makes no claim about saving or completing work. Leaving early or
skipping the final exercise produces no completion announcement. The
routine overview never repeats it. No new speech runs on a separate timer.

## Coverage on top of 70c7727

The 260 keys are case-sensitive sentences without terminal periods.

- [37 fixed phrases](phrases.json) cover the two-part greeting, Start, Carry on,
  Paused, general and specific framing prompts, left/right/other orientation,
  both milestones, Done, and all sentences in the self-paced and coached
  side handoffs, including the generic hold variant, plus the guidance above.
- Those 37 include “Keep your elbows level.”, “Elbows level.”,
  “If comfortable, lower your back knee.”, “If comfortable, go lower.”
  and “That's it.” The exercise JSON remains authoritative.
- 30 counts cover 1–30. Halfway and Two to go follow the original count.
  A final instruction or confirmation can precede the count, Done and the
  rest or handoff. The workout clock is unchanged.
- 13 complete starting-rest sentences cover 15–180 in steps of 15 plus the
  singular one-second branch. Zero has no prompt.
- 180 complete extension replies cover the **actual** addition from 1–180,
  including singular grammar. With 173 seconds remaining, adding 30 says
  “Rest extended by 7 seconds.” At the cap the existing screen-only reply stays.
- Developer recording prompts keep their own TTS speaker. Unknown text,
  including changed wording, falls back to the unchanged full string.

One shared speaker runs session setup and the microphone gate. The native
player validates all keys and joins their PCM into one WAV before starting.
Missing segments and failures before playback starts use TTS for the entire
utterance. After the first playback start, errors release suppression without
repeating the count or instruction. A 15-second watchdog releases command
suppression if the fallback engine loses its callback. Replacement, background
and interruption cancel without retry. The first observed positive
playback position reports one start against the original text. The 10 ms poll
is a playback-clock observation, not an acoustic latency measurement.

## Render locally

[The original model](https://huggingface.co/hexgrad/Kokoro-82M) and
[voice inventory](https://huggingface.co/hexgrad/Kokoro-82M/blob/main/VOICES.md)
identify Kokoro v1.0 and US af_heart. The audition used the
[ONNX conversion](https://huggingface.co/onnx-community/Kokoro-82M-v1.0-ONNX/tree/1939ad2a8e416c0acfeecc08a694d14ef25f2231).
The repository license is Apache 2.0. The model card also credits CC BY
training material. These sources do not resolve all redistribution,
voice or attribution questions for generated recordings. Review those before
any distribution and retain the provenance and applicable notices.

Copy the existing local audition's `model.onnx`, `af_heart.bin` and
`tokenizer.json` into `.build/heart/source/`. [render.py](render.py) checks
their SHA-256 hashes. Use the existing offline Python environment (3.11.15,
NumPy 2.4.6 and ONNX Runtime 1.32.0 for this render). The script follows the
audition's hand-authored phonemes, speed 1, trim, fade and normalization.
Output is mono 24 kHz 16-bit little-endian PCM in a binary property list.

```sh
python3 -B tool/heart/render.py
python3 -B tool/heart/stage.py
swiftc ios/Runner/HeartBank.swift tool/heart/check.swift -o .build/heart/check
.build/heart/check .build/heart/Heart.bank
```

The Swift check uses Apple's decoder without playing the clips. Flutter tests
use mock channels and run without the bank. Run the enabled path with
`flutter test --dart-define=HEART_VOICE=true test/platform/speech test/features/voice test/features/routines/heart_guidance_test.dart test/architecture`.
The ordinary pre-commit hook covers the default path.

## Physical device checks

Check an offline cold start, voice commands off/on/off, the silent switch,
speaker and Bluetooth routing, and a recognizer restart during counts.
Listen for intelligible numbers and clean joins at both 1.4 and 2 seconds per rep.
Check correction priority, recovery, the final handoff, a capped extension,
rapid pause/resume, calls and backgrounding. Check for self-triggered
commands and stale playback. Measure frame-to-start delay and camera throughput
on the phone. Platform TTS availability offline depends on installed voices.

Try both changes of view and an immediate Start or Skip. Pause at six
seconds remaining, resume, extend after five and try Start now during the
reminder. Compare the last corrected count with a quick right-side Done or
Skip. Check standalone and routine endings, including an early stop.
The voice-command switch controls microphone input. FC-8 output mute
is still unimplemented. Check system volume and interruptions on device.
