# Visual design spec (v0.4 UI)

Draft, 4 Dec 2026. The implementation spec (`docs/implementation-spec-v0.4.md`) has no screen section of its own: what each screen shows and does is in the "Do" list of the module that builds it (M8: disclaimer, home, exercise screen; M9: coaching run, rest, set summary; M10: History; M11: privacy mode, target overlay, upside-down prompt; M12: demonstration player). This spec covers how the app looks: the theme, the shared components and the visual rules every screen follows. Without it, M8 to M12 would each style their own screens and drift apart.

**Status.** **B3 is replaced by visual design v2 (D54, mockups approved 7 Dec, built in sprint module U1): see section 8.** Sections 2 to 6 are kept for the record and for the principles; where they disagree with section 8, section 8 wins. Earlier status: direction chosen 4 Dec: **B3 · Day Session, cleaner** (light mode, D45). The mockups of all directions are on the design canvas "Posture Coach visual design directions" (claude.ai artifact, private to the developer); B3 is the reference for V1 and M8 to M12. Section 2 keeps the other directions for the record.

---

## 1. Principles

These come from the hard rules in `CLAUDE.md` and apply to every direction.

1. **No grading colours.** The app never grades the user (NF-6). So there is no red for "bad" and no green for "good", anywhere. A rep with a form cue uses a neutral accent (orange, cyan or similar), never red. A rep without a cue is not "green". Summary wording stays "without a form cue".
2. **Colour is never the only signal.** Every coloured state also has a shape, symbol or label: rep row markers differ in shape (filled vs outlined or diamond) and carry the rep number or a symbol; selected buttons have a thicker border or a tick, not only a fill (V1's `ChoiceGroup` uses a tick, see section 6).
3. **Calm, not clinical, not gamified.** No badges, streaks, scores, confetti or "great job". The app reports what happened.
4. **The camera screen comes first.** Everything on the live screen is readable at about 2 to 2.5 metres away, over a moving camera picture or the privacy cover: big rep count, short cue in a solid banner, nothing that relies on fine detail.
5. **Safety text is never hidden.** The disclaimer, the pain note and the framing and stop prompts use body text at full contrast, never greyed out or collapsed behind a tap.
6. **Accessible as drawn** (NF-8): text contrast at least 4.5:1 (3:1 for text 24 pt and up), tap targets at least 44 × 44 pt, layouts survive the largest text size (`lib/app/accessible_layout.dart` rules stay), every icon-only button has a label, motion respects reduce-motion.
7. **Front-camera mirroring is shown, not explained.** The skeleton, target overlay and demonstration figure are drawn mirrored for front-camera exercises so they match what the user sees (M11, M12).

## 2. The three directions

All three show the same four screens: home with a card expanded, the exercise screen with a set offer, live coaching, and a set summary. Text on the mockups uses the real exercise names, dosages, cue lines, history labels and pain note from the assets. The Learn note is not drawn yet; its text comes from M7.

| | A · Calm Studio | B · Night Session | C · Colour Blocks |
| --- | --- | --- | --- |
| Feel | Light, quiet, clinic-calm | Dark, sporty, training app | Bright, friendly, bold |
| Ground / surface | `#F6F8F7` / `#FFFFFF` | `#121212` / `#1E1F22` | `#F7F7FA` / `#FFFFFF` |
| Text | `#13231F` | `#F2F2F0` | `#1A1B2E` |
| Primary accent | Teal `#0F6E64` (keeps today's seed colour) | Amber `#FFB547` (dark text on it) | One colour per body part: indigo `#3341A8` (shoulders), orange `#F28A2E` (hips and legs) |
| Form-cue marker | Burnt orange `#C2571A`, dashed outline with "!" | Cyan `#5CC8E6`, outline with ◆ | Orange diamond with the rep number |
| Type | Figtree | Space Grotesk headings, Inter body | Bricolage Grotesque headings, DM Sans body |
| Shape | 16–24 pt radius, soft cards | 10–16 pt radius, sharp, numbered lists | 22–32 pt radius, pills, full-colour blocks |
| Camera screen | The only dark screen | Same dark as every screen | Dark, with the body-part colour on the cue banner |
| Dark mode | Needs a separate dark theme (extra work) | Already dark; a light theme is optional | Needs a separate dark theme (extra work) |
| Risk | Can look plain | Dark everywhere suits evening use less well in daylight; amber reads as "warning" to some | Two accents must both pass contrast in both themes; busier |

Ideas in single directions that can be mixed into any of them:
- **B:** numbered body parts and setup steps; a huge rep count at the bottom-left of the live screen.
- **C:** a live progress strip (one segment per rep) at the top of the live screen; the rest countdown on the set summary screen itself, with "Start set 2 now" (M9 open question: whether to have that button).
- **A:** a speaker icon on the cue banner, showing the cue is also spoken.

### B2 · Night Session, cleaner (added 4 Dec, developer prefers B)

B's dark ground, amber and cyan, made cleaner using two reference shots the developer liked (Dribbble: "Nutrition App UI – DailyMe" and "Doctor Appointment Mobile App Design – DocSpot", both by Phenomenon Studio). Style only, taken from those shots; no layouts or assets copied:
- **Lighter type:** Inter at 400 to 600, with no heavy uppercase headings. Space Grotesk is used only for the big numbers (rep count, summary).
- **Thin outlines in place of filled boxes:** 1 px borders (`#2E2E33`) on surface cards (`#17171A`) over the ground (`#0D0D0F`).
- **Pill shapes:** every button and chip is fully rounded. Amber goes on the one main action per screen (Start, Done); the secondary choice in a pair (Do 2 sets, About right) is near-white.
- **Ring gauges:** the live rep count sits in a ring that fills as reps are done, and the set summary shows "9/10 reps without a form cue" in a larger ring.
- **Rows instead of blocks:** setup and Learn open from plain rows with hairline dividers, not inline text blocks.
- **Rep row markers:** reps without a cue are filled pills; reps with a cue are dashed cyan outlines, so they differ in shape as well as colour.
- **History:** a small stacked bar chart per exercise. The amber part is reps without a form cue and the dashed cyan part is reps with one; it has a text alternative and a legend.
- **New ideas, not in the implementation spec yet:** a "Last time" card on home (agreed 7 Dec as a line on each exercise card, HO-1), and the privacy toggle drawn as a switch. Each needs the developer's agreement before M8 or M11 builds it. (Switch: declined for M11, 6 Dec; a labelled chip was built.)

Tokens if B2 is chosen: ground `#0D0D0F`, surface `#17171A`, outline `#2E2E33` (stronger `#3A3A40` on controls), ink `#F4F4F5`, ink muted `#A1A1AA`, primary amber `#FFB547` with ink `#0D0D0F` on it, cue marker cyan `#67D3EE`, radius 18 / 24 / 28, pills fully rounded. Dark only at first; a light theme would be extra work.

### B3 · Day Session, cleaner (added 4 Dec, light mode of B2)

Same layouts and components as B2, in light mode. The live coaching screen stays dark, because the camera picture and the privacy cover (`#121212`, M11) are dark. Its controls and cue card become white pills and cards on top of it.

Tokens if B3 is chosen:
- **Surfaces:** ground `#F4F4F5`, surface `#FFFFFF`, outline `#E4E4E7` (stronger `#D4D4D8` on controls).
- **Text:** ink `#18181B`, ink muted `#52525B` (7:1 on white), secondary text `#3F3F46`.
- **Main action:** teal-blue `#0E7490` fill with white text (developer swapped amber and teal-blue, 4 Dec).
- **Choices:** the selected choice and secondary pill buttons are near-black `#18181B` with white text.
- **Charts and rings:** teal-blue `#0E7490` for the summary ring and the History bars.
- **Form cue marker:** amber. Use `#F5A524` for fills with dark text, `#D97706` for dashed outlines and chart parts (3:1 on white), and `#B45309` for cue text (4.5:1 on white). Bright amber on white is too faint for lines and text.
- **Camera screen:** the target arc, landmarks, rep ring and privacy switch use a brighter teal `#3AAFCB` so they show on the dark ground. The cue card is white with an amber speaker dot, and the skeleton is white.

If B3 is chosen, the dark theme (B2) can follow later as an option that follows the system setting, since the components are the same.

**Chosen: B3 (D45, developer's decision, 4 Dec).** Light mode only for now; B2 stays on the canvas as a possible dark theme later (section 7).

## 3. Design tokens

**Replaced by section 8 (D54).** The B3 values below are no longer in the code.

Tokens live in one Dart file and nowhere else; widgets read them through `Theme.of(context)` and a `ThemeExtension`, never as literal colours.

**B3 values (D45).** Each text pair must pass the V1 contrast test; the ratios below are estimates to confirm there.

| Role | Value |
| --- | --- |
| `ground` | `#F4F4F5` |
| `surface` | `#FFFFFF` |
| `surfaceMuted` | `#F4F4F5` (nested rows, icon tiles) |
| `outline`, `outlineStrong` | `#E4E4E7` (cards, dividers), `#8A8A92` (borders of tappable controls). The canvas drew `#D4D4D8` (1.5:1 on white); darkened in V1 so control borders reach 3:1 on white and the ground (WCAG 1.4.11, the NF-8 test; developer's decision, 5 Dec) |
| `ink`, `inkMuted`, `inkSecondary` | `#18181B`, `#52525B`, `#3F3F46` |
| `primary`, `onPrimary` | Teal-blue `#0E7490`, `#FFFFFF`: Start, Done, rings, History bars |
| `choiceSelected`, `onChoiceSelected` | `#18181B`, `#FFFFFF`: selected choice, secondary pill buttons |
| `cueMarker`, `cueMarkerLine`, `cueMarkerText` | Amber `#F5A524` (fills, with `#0D0D0F` on it), `#D97706` (dashed outlines, chart parts), `#B45309` (text) |
| `camera`, `onCamera`, `onCameraMuted` | `#121212`, `#FFFFFF`, `#A1A1AA` |
| `overlayLine` | Bright teal `#3AAFCB` (target guide, landmarks, rep ring, privacy switch on the camera screen) |
| `overlayReached` | Same as `overlayLine` (`#3AAFCB`); reached is shown by a thicker stroke (5 → 8 px) plus a tick, not a colour (developer's decision, 5 Dec). V1 adds the token and stroke widths; M11 draws it. Amended by D61 (target mode, 11 Dec): ring markers that fill and grow when reached, and a burst on a hit (none with Reduce Motion); the thicker stroke and tick stay |
| `error`, `onError` | Near-black `#18181B`, `#FFFFFF`: only for saving or loading failures, told apart by an icon and wording, so the app has no red anywhere (developer's decision, 5 Dec) |

Type: Inter 400/500/600 for all text, Space Grotesk 400 for the big numbers (rep count, summary ring). Headings at weight 500 with tight letter spacing (−0.02 to −0.03 em), no uppercase headings; small uppercase overlines allowed at 12 to 13 pt. Radii: 18 (tiles), 24 (cards), 28 (demonstration frame, large cards); buttons and chips fully rounded. Outlines 1 px; no shadows. Tappable controls are at least 48 pt tall (44 pt for iOS, 48 for Android, NF-12; the accessibility tests check both).

**Colour roles** (each has a light value; dark values if the direction supports dark mode):

| Role | Use |
| --- | --- |
| `ground` | Page background |
| `surface`, `surfaceMuted` | Cards; nested or secondary cards |
| `ink`, `inkMuted` | Body text; secondary text (must still pass 4.5:1 on `surface`) |
| `primary`, `onPrimary` | Main buttons, selected state, progress |
| `primaryContainer`, `onPrimaryContainer` | Set-offer card. In B3 this is the white surface with ink (the canvas draws the set offer as a white card); the selected choice uses `choiceSelected` |
| `cueMarker`, `onCueMarker` | Rep row markers and labels for reps with a form cue; never used for errors |
| `outline` | Card borders, unselected buttons |
| `camera`, `onCamera` | Live screen ground and privacy cover (`#121212`, M11) and text on it |
| `overlayLine`, `overlayReached` | Skeleton landmarks and target guide; reached state (M11) |
| `error`, `onError` | Saving or loading failures only (not user form) |
| Body-part colours | Only if direction C is chosen |

**Type scale** (sizes in logical points at text scale 1.0; all scale with the system text size, headings clamped as `ScreenHeading` does today):

| Style | Size / weight | Use |
| --- | --- | --- |
| `display` | 64–88 / heavy (B3: Space Grotesk 400) | Live rep count |
| `headlineLarge` | 30–34 / heavy | Screen titles |
| `titleMedium` | 17–20 / bold (B3: Inter 500) | Card titles, section headings |
| `bodyLarge` | 17 / medium | Live cue banner, safety text |
| `bodyMedium` | 15 / regular | Body text |
| `labelSmall` | 12–13 / bold, uppercase allowed | Overlines such as "Wall slide · Set 1 of 2" |

**Spacing:** 4 pt grid; screen padding 20; gaps 8, 12, 16, 24. **Radius:** small, medium and large from the direction. **Elevation:** none or a single border; no drop-shadow stacks. **Motion:** 150–250 ms ease-out for expand and collapse; none when reduce-motion is on (demonstration shows a still frame, M12).

**Fonts.** Bundle the chosen fonts as assets in the app (no runtime download: NF-4 forbids network use during coaching, and the allow-list must not grow for fonts). Check each font's licence (all three directions use SIL Open Font License fonts) and record it in About.

## 4. Shared components

Built once in V1 and used by M8 to M12. Each takes its colours from the tokens and has its accessibility built in.

| Component | Used by | Notes |
| --- | --- | --- |
| `PrimaryButton`, `SecondaryButton` | All | Height 56 (primary) / 44+; full-width on phones; label never only an icon |
| `ChoiceGroup` | Set offer, "How did that feel?" | Selected = fill plus thicker border, announced as selected |
| `BodyPartCard` (expandable) | Home (M8) | Header is one button with expanded/collapsed state for VoiceOver; children are `ExerciseCard`s |
| `ExerciseCard` | Home (M8) | Name, dosage line, camera-view chip, and a "Last time" line in `bodySmall` (HO-1): "Last time: 6 Dec · 9 of 10 reps without a form cue", or "Not done yet". Counts only, no grading colour (principles 1 and 3). Whole card is one link; the line is the last part of its screen-reader label (the dot is spoken as a comma) |
| `InfoChip` | Camera view, privacy toggle | 44 pt tall when tappable |
| `SetOfferCard` | Exercise screen (M8) | `primaryContainer`; two buttons |
| `DemonstrationFrame` | Exercise screen (M12) | Dark frame, "Demonstration" label, pause button |
| `SafetyNote` | Disclaimer, final summary, camera privacy note | Full-contrast text, never collapsible |
| `LiveTopBar` | Live (M9, M11) | Stop pill (icon and word), privacy toggle; over `camera` colour; wraps to two rows when they do not fit |
| `RepCounter` | Live | `display` style, not scaled with text; "of 10" smaller, scales; a new rep announced (holds are not: every second) |
| `CueBanner` | Live | Solid white card, `bodyLarge`, no line cap (text never cut short); amber speaker dot for form cues, near-black info dot for framing, paused and upside-down prompts (M11) |
| `TargetGuidePainter` styling | Live (M11) | Line or arc in `overlayLine`; reached = `overlayReached` plus thicker stroke or tick |
| `RepRow` | Set summary (M9), History (M10) | One marker per rep; cued reps differ by shape and symbol as well as colour; one text alternative for the whole row |
| `RestTimer` | Rest (M9) | Ring plus mm:ss; `role=timer` equivalent label |
| `HistoryChart` | History (M10) | Text alternative listing each entry |
| `EmptyState`, `ErrorState`, `LoadingState` | All lists and loads | One look across the app |
| `AppDialog` | Delete all data, leave coaching | Destructive action named in the button |

## 5. Screen notes

What each screen module takes from this spec, on top of its own "Do" list:

- **M8** disclaimer, home, exercise screen: use `SafetyNote`, `BodyPartCard`, `ExerciseCard`, `SetOfferCard`, `PrimaryButton`. App bar: title left, History and About icon buttons right.
- **M9** live, set summary, rest: `LiveTopBar`, `RepCounter`, `CueBanner`, `RepRow`, `ChoiceGroup`, `RestTimer`, `SafetyNote` (pain note).
- **M10** History: `HistoryChart`, `RepRow` (small), `EmptyState`, `AppDialog`.
- **M11** privacy cover in `camera` colour, target guide styling, upside-down prompt in `CueBanner`.
- **M12** `DemonstrationFrame`, figure drawn with the skeleton style in the chosen direction's colours.

## 6. Module V1: Theme and shared widgets

**Needs.** Nothing (direction chosen: B3, D45). Build before M8 so M8 to M12 use it.

**Read first.** This spec, `lib/app/app.dart` (today: `ColorScheme.fromSeed(Colors.teal)`), `lib/app/accessible_layout.dart`, `test/support/accessibility.dart`, `lib/features/coaching/skeleton_painter.dart`.

**Do.**
1. `lib/app/theme/tokens.dart` (colour roles, type scale, spacing, radii) and `lib/app/theme/app_theme.dart` (`ThemeData` for light, and dark if the direction has it, plus a `ThemeExtension` for roles Material lacks: `cueMarker`, `camera`, `overlayLine`, `overlayReached`). `MaterialApp.router` uses it; `themeMode` follows the system if both themes exist.
2. Bundle the fonts under `assets/fonts/` and register them in `pubspec.yaml`. Adding font asset files is not a new package dependency; ask the developer before adding any package (for example `google_fonts`, which fetches at runtime and is ruled out by NF-4).
3. The shared widgets in section 4 that M8 needs first (buttons, `ChoiceGroup`, cards, `SafetyNote`, states, `AppDialog`) in `lib/app/widgets/`. The live and summary widgets (`CueBanner`, `RepCounter`, `RepRow`, `RestTimer`) come with M9, with the `RepRow` shape test (developer's decision, 5 Dec).
4. Restyle the screens that exist today only through the theme (no per-screen rewrites; those come with M8 to M12).

**Do not.** Use red or green for user form states. Hard-code colours in feature widgets. Add a network font loader.

**Tests.**
- A token contrast test: every text/background pair the theme uses (`ink`/`ground`, `inkMuted`/`surface`, `onPrimary`/`primary`, `onCueMarker`/`cueMarker`, `onCamera`/`camera`, and dark pairs) meets 4.5:1. Show it failing on a planted low-contrast pair.
- A guard that feature code (`lib/features/`) contains no `Color(0x…)` or `Colors.` literals, except the privacy cover until M11 moves it to `camera`. Show it failing on a planted literal.
- Widget tests per shared widget with `test/support/accessibility.dart` (labels, tap targets, large text).
- `RepRow`: markers for cued reps differ in more than colour (a test that checks the symbol or shape, not only the colour).

**Done when.** `flutter analyze` and `flutter test` pass; the app runs with the new theme.

**Built (5 Dec, PR #49). Notes for M8 to M12.**
- **Reading colours.** Every colour is in `lib/app/theme/tokens.dart` (`B3`, `DevColors`). Widgets read `Theme.of(context).colorScheme` or `CoachColors.of(context)`, never `B3.x` directly. The guard `test/architecture/colour_literal_guard_test.dart` fails on any colour literal anywhere in `lib/` outside `tokens.dart`, which is stricter than "Tests" above. Its allow-list is empty: there is no privacy cover yet, so M11 builds it in `camera` from the start.
- **New colour pairs.** A widget that puts a new text/background or meaningful line/background pair on screen adds it to `contrastPairs` in `tokens.dart`; `test/app/theme/contrast_test.dart` checks it.
- **Where the Material roles point** (`app_theme.dart`): `secondary` is `choiceSelected` (near-black); `secondaryContainer` is `#E4E4E7` (`FilledButton.tonal`, e.g. Finish on the coaching screen); `outline` is the control border `#8A8A92` and `outlineVariant` the card border `#E4E4E7`; `primaryContainer` is the white surface.
- **Tap targets.** `Sizes.minTapTarget` is 48 (44 pt for iOS, 48 for Android): `test/support/accessibility.dart` checks both.
- **`ChoiceGroup`.** Selected = near-black fill plus a tick (the shape cue); a thicker border on a near-black fill cannot be seen, so the tick replaces it. Announced as a selected button in a mutually exclusive group. Stacks into a column at large text (`actionsScrollWithContent`).
- **`SecondaryButton`.** Near-black filled by default (Do 2 sets); `outlined: true` for the quieter choice (Keep 1 set, Delete all my data). `AppDialog` uses it: the named action near-black, Cancel outlined. There is no red destructive style.
- **Existing coaching screen until M9/M11** (moved onto roles, layout unchanged): form-cue banner `cueMarker` with `onCueMarker` text; framing and paused prompts a white surface card with ink (the "Paused." wording tells them apart); panels `camera` at 54 % alpha with `onCamera`/`onCameraMuted` text. M9's `CueBanner` replaces these.
- **Skeleton until M11** (restyled in M11 PR 2, see below; this paragraph is kept for the record). Side colours stay (`DevColors.skeletonLeft` orange, `skeletonRight` light blue) for the mirroring check on device. The FC-4 joint ring is `overlayLine` teal, not amber, because the coached left leg is orange (developer's decision, 5 Dec). `SkeletonPainter` takes a `SkeletonPalette` (`CoachColors.of(context).skeleton`); M11 restyles it to the B3 look (white skeleton, teal landmarks) and can then reconsider the ring.
- **Dev-only colours.** The pose spike, DEBUG THRESHOLDS banner and recording mode use `DevColors` through `CoachColors.dev`. The recording status bar's idle text is now dark on orange (white on it was 2.2:1).
- **Fonts.** Only Inter 400/500/600 and Space Grotesk 400 are bundled. `FontWeight.bold` (700, still used for the coaching screen's count and some recording text) falls back to 600 or a synthetic bold; new code uses the theme's text styles, which stay within 400 to 600. Licence credit: `fontLicenceStatement` in About.
- **Built in M9 (#52, 6 Dec):** `RepRowView` (`lib/app/widgets/rep_row.dart`: un-cued reps near-black filled pills with white numbers, cued reps dashed `cueMarkerLine` outlines with `cueMarkerText` numbers; one screen-reader label for the row; shape test in `test/app/widgets/rep_row_test.dart`) and `RestTimer` (`rest_timer.dart`: `primary` ring on `outlineVariant`, m:ss in Space Grotesk, label "Rest timer, 0:25 left", not a live region).
- **Built in M10 (#53, 6 Dec):** `HistoryChart` (`lib/app/widgets/history_chart.dart`): stacked bars, solid `primary` for reps without a form cue and a dashed `cueMarkerLine` outline for reps with one, one scale per chart with an "N reps" label, legend, one screen-reader label for the bars; History uses `RepRowView` at its normal size.
- **Built in M11 PR 1 (#54, 6 Dec):** the privacy cover (`camera` colour, between the preview and the skeleton); `TargetGuidePainter` styling (line or arc in `overlayLine`, 5 px; reached `overlayReached` at 8 px plus a tick; the line clipped to the preview); the privacy toggle as a labelled chip, "Skeleton only" (developer's decision, 6 Dec: not a switch): off an opaque `camera` fill with `onCamera` text and outline, on an `overlayLine` fill with `camera` text (contrast pair `camera/overlayLine` added). The upside-down prompt used the old white prompt card until `CueBanner` (M11 PR 2).
- **Built in M11 PR 2 (#55, 6 Dec):** `LiveTopBar` (`lib/features/coaching/live_top_bar.dart`; Stop is a white pill with an X icon and the word, developer's decision), `RepCounterView` (the `RepCounter` above, `lib/app/widgets/rep_counter.dart`: Space Grotesk 56 pt count that does not grow with the text size, teal `overlayLine` ring filling toward the target on a faint track, opaque `camera` inside; the ring grows to hold "of 10", which goes under the ring when it would not fit the screen) and `CueBanner` (`lib/app/widgets/cue_banner.dart`; one white card for cues and prompts told apart by the dot, the spec's "max 3 lines" dropped, developer's decisions). Live layout: top bar, cue card, an opaque caption (phase, "Left side · Set 1 of 2"), and the ring pinned at the bottom centre; the canvas put the caption under the ring, moved above it so the ring can stay pinned at large text. **Skeleton restyled** to B3 (developer's decision, 6 Dec): white bones, teal landmark rings on a dark fill, the FC-4 ring amber `cueMarker` and three times a landmark's size; the dev screens keep the side colours (`DevPalette.skeleton`). New contrast pairs: white skeleton and amber ring on `camera`.
- **Built in M12 (6 Dec):** `DemonstrationFrame` as `DemonstrationPlayer` (`lib/features/exercise/demonstration_player.dart`; renamed because `coach_core` has a `DemonstrationFrame`): `camera` frame with `Radii.large`, "Demonstration" title in `onCamera`, Pause/Play icon button, the figure in the coaching skeleton's palette (since M11 PR 2 the B3 white bones and teal landmarks, which suit the dark frame). Developer's decision (6 Dec): keep the dark frame and the coaching figure so the demonstration looks like the live skeleton; the canvas's white frame with an ink figure was not taken, caption in `inkMuted` below. Reduced motion: a still frame.
- **Not yet built from section 4:** none. The B3 canvas draws un-cued `RepRow` markers as near-black filled pills with the rep number and cued ones as dashed `cueMarkerLine` outlines with `cueMarkerText` numbers; the canvas legend's "lines #0E7490" for amber is a typo, and the tokens here win.
- **`CoachColors.of`** falls back to the B3 values when a theme has no extension (bare `MaterialApp` in widget tests). The app always sets it through `buildAppTheme()`.
- **Device check still open** (developer): fonts render, the coaching screen's amber cue banner and teal ring are readable, the largest text size on existing screens.

**Device check (developer).** Fonts render on the iPhone; light (and dark, if any) look right; the largest text size does not break the home or exercise screens.

## 7. Historical design questions

- ~~Which direction~~ Decided: B3 (D45).
- Dark mode: B3 is light only for now. Whether to add B2 as a dark theme that follows the system, and when.
- ~~App name~~ Decided: Formly (D48, 7 Dec). The icon was undecided on 7 Dec. The final artwork shipped in #107.
- Whether V1 includes the live and summary widgets or leaves them to M9.
- ~~Requirement ID for the visual design~~ Decided: NF-14 in `docs/requirements.md` (D46, 5 Dec).

## 8. Visual design v2 (D54, sprint module U1)

**15 December 2026 implementation note (v1.0.0).** The workout stays in portrait across sets and on resume. Leaving the workout restores normal rotation (#126). The [release map](sprint-spec-v0.5.md#december-release-changes) records changes since the mockups. See [theme tokens](../lib/app/theme/tokens.dart) and [movement frames](../lib/app/widgets/movement_frame.dart) for #99, and the [launcher artwork](../design/formly.svg) for #107. The History chart and rep rows pair a solid blue fill with a dashed orange outline and text labels. The set comparison appears on the set summary. History compares saved entries across workouts. Home says “Last run”. Multi-step History labels exercises with saved sets. Pause and End warn when counted reps would be lost.

Approved by the developer on 7 Dec 2026; mockups in [`design/v0.5-mockups/`](design/v0.5-mockups/index.html) (`Style.html` for the tokens). Replaces B3 (D45). Monochrome with one blue accent; the live coaching screen stays dark (camera, skeleton and recording colours unchanged). Principles 1 to 7 (section 1) still apply: amber marks a rep with a form cue by shape as well as colour, there is no red or green for form (NF-6, NF-8), and every text pair reaches 4.5:1 (NF-14).

**Tokens** (`lib/app/theme/tokens.dart`, class `D54`; checked by `test/app/theme/contrast_test.dart`):

| Role | Value | Notes |
| --- | --- | --- |
| Page | `#FFFFFF` | Tab pages, summaries, sheets |
| Detail page | `#F4F5F7` | The exercise screen, with white cards |
| Row | `#F3F4F6` | Borderless grey rows, secondary button |
| Ink, main action | `#0C0D10` | Black main button; also the tab bar's unselected labels and icons (D55) |
| Secondary text | `#5B616B` | 4.5:1 or more on every ground |
| Muted text | `#6E747D` | On the white page only (below 4.5:1 on the grey row and detail page) |
| Line | `#D5D8DD` | Decorative: chevron circles, sheet handle |
| Dividers | `#EDEEF0` in white cards, `#E3E5E8` on grey panels | |
| Control border | `#868B94` | Stepper buttons and outlined buttons. The mockups draw `#C9CDD3` and `#D5D8DD` (about 1.5:1); darkened to reach 3:1 on every ground (WCAG 1.4.11), developer's decision 8 Dec |
| Accent | `#2B59D6`, white text on it | Progress, selection, today, reps without a form cue |
| Accent tint | `#EAF0FD` | Behind the one large figure on a screen, the hero panel |
| Tab bar (D55, built in U2) | `#FFFFFF` with a 1 px `#E3E5E8` edge | Replaces D54's black bar (and its `#9CA1A9` unselected label). The edge is decorative (labels and the selected pill carry the meaning) |
| Figure, far limb | `#0C0D10`, `#B9BEC5` | The far limb is decorative |
| Form cue | `#F5A524` fill, `#D97706` dashed line, `#B45309` text | Kept from B3. The dashed line reaches 3:1 on white only (2.9:1 on the grey row), so rep rows and bars sit on white; on a grey panel use a white inset, as the History mockup does |
| Error | `#18181B` | Near-black, never red; told apart by icon and wording |
| Scrim | ink at 40 % | Behind a sheet |

**Shape.** Rows 16, cards 20, figure tiles 12, sheets 28 at the top; buttons and chips fully round. Icons 18 pt (Material icons are filled glyphs; the mockups' 1.5 px stroke is noted as `Strokes.icon` for a stroked set). Main and secondary buttons 52 pt tall; tap targets 48 pt.

**Type (D56, built in U2).** Manrope (Google Fonts' variable font, OFL, weight axis 200 to 800) for every style, with tabular figures (`tnum`, checked in the font file by a test) on every style and the weight also set on the weight axis. To change a weight, use `withWeight` (it sets both); `copyWith(fontWeight:)` alone keeps the old axis value and draws the old weight (`weight_axis_test.dart`). iOS Bold Text adds only `fontWeight`, so with one variable font it may not draw heavier: check on the iPhone. Names and notes keep the `SerifText` theme extension and its sizes (36, 32, 26, 24, 17, 15 and a 16 pt note), now Manrope: names 600 with −0.02 em letter spacing, the note 400. Inter, Newsreader (D54) and Space Grotesk are removed. `labelMedium` stays 13 (mockups 14) so the live screen's large-text layout is unchanged. The widget tests draw text in the test font, not Manrope, so Manrope's extra width is checked on the iPhone.

**Shared widgets** (`lib/app/widgets/`):
- `PrimaryButton` (black) and `SecondaryButton` (grey, or `outlined` white with a control border); both take an optional icon.
- `FigureListRow`: grey row, white figure tile, serif name, one or two secondary lines, a chevron circle; one button for screen readers.
- `NotePage`, `NoteRow`, `NoteSectionHeading`, `NoteText` (`note_page.dart`, U3): a white page of text with one pinned main action (pinned at every text size unless `actionScrollsAtLargeText`, which only the disclaimer sets, so its accept button follows the advice at the accessibility sizes); `NoteRow` is full-contrast text in a grey row with an optional decorative icon in a white circle, not a button. The disclaimer, About, the camera-privacy note, the setup step and the camera-denied step. `AppDialog`'s `primaryConfirm` makes confirm the black main button (delete all data only).
- `SegmentedToggle`: grey track, the selected segment white with a tick and a heavier label; each half of the 48 pt track is its tap area.
- `ValueStepper`: label, − value +, limits and step from the caller (D52's limits); a button at a limit is disabled and greyed; one adjustable value for screen readers. At large text (over 1.4×) the label sits above the − value + row (U2).
- `AppSheet` and `showAppSheet`: handle, serif title with a quiet action (Reset), the body, a black main button; the whole sheet scrolls when it does not fit. `DividedRows` for the rows inside.
- `RepMarkerPill` / `RepRowView` (blue pill or dashed amber outline, with the rep number) and `RepBar` (the summaries' bar: a solid blue part and a dashed amber part by share).
- `FloatingTabBar`: a white pill (D55) 64 pt tall with a 1 px `#E3E5E8` edge, inset 24; the other tabs 400-weight ink, the selected tab a blue pill with a white 600-weight label. Its labels follow large text up to 1.5× (`maxTextScale`, U2): at 3× on a small phone the bar would take over half the screen, so it stops growing there, as the system tab bar does.
- `PoseFigure`: below.
- A widget gallery on the developer screen (dev tools only) shows all of these, the type (with live numbers) and the colours, for the on-device check.

**App shell and exercise widgets (U2).**
- `AppShell` (`lib/app/app_shell.dart`): go_router `StatefulShellRoute` with Home, Exercises and History; each tab keeps its stack, and tapping the current tab goes to its start. Pages scroll under the floating bar (`extendBody`), with its height in their bottom padding. The bar is hidden until the content gate lets the app run (D19). The exercise screen, pick mode, coaching and the summaries open above the shell.
- `ExercisesScreen` (`lib/features/exercises/`): title, subtitle, `FilterPill` chips (grey, or blue with a tick and a 600 label; one selected button each), and a `FigureListRow` per library exercise (figure, name, default dose and view, Last time line). `pickMode` (route `/pick-exercise`) closes with the chosen id for R4's Add exercise.
- `showDoseSheet` / `DoseSheet` (`lib/features/exercise/dose_sheet.dart`, shared with R4): sets, reps or hold, and rest before a later exercise and between sets, each a `ValueStepper` at `DoseLimits`; Reset to the default, Done gives `DoseChosen`; with `removeLabel` it also offers `DoseRemoved`. `doseText` / `doseSpokenText` give "2 × 10 · 30 s rest" and its words.
- `DemonstrationCircle`: the demonstration as a looping `PoseFigure`-style figure in the accent-tint circle, one box for the whole clip (`PoseFigurePainter.rawBounds`), pause and play from the screen's top bar; reduced motion shows the halfway still until Play. It replaces M12's dark-frame player.

### Silhouettes and setup

**Pose figures (#120).** `PoseFigure` uses a demonstration frame, preserving proportions and mirroring the front-camera preview. The figure wears a blue shirt with navy limbs and a grey far leg in side view. A missing required joint leaves the square empty. The chosen frame is a display choice only.

The [merged implementation](sprint-spec-v0.5.md#december-release-changes) uses silhouettes for small exercise figures and demonstrations. Both demos keep mirrored playback, Pause/Play and the reduced-motion still. The wall slide uses its full clip. The split squat loops recorded frames 11–43 inclusive to omit the trailing descent. The full clip still determines framing.

The setup illustration (#125) shows a phone framing raised hands through knees for the wall slide. For the split squat the left side faces the phone, left foot leading, both feet visible. The accompanying text supplies the framing information to VoiceOver. The drawing is excluded from semantics. Live tracking, skeleton and target overlays are unchanged.
