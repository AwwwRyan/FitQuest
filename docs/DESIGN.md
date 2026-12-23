# Design

The approved mockups and tokens are the authority (DECISIONS D-020, D-021, D-023). Plugins may flag problems, not change colours, fonts, layout or screens.

## Tokens (`lib/core/theme/tokens.dart`, class `Q`)
Background `#0C134F`, card `#141C66`, raised `#1D267D`, track/divider `#26307F`, purple `#5C469C` (gradients only), lavender `#D4ADFC` (primary; navy text on it), text `#FFFFFF`, secondary `#B9B3E6`, `#EDE0FF`. Gradient cards `#5C469C -> #1D267D` top-left to bottom-right. Radius 20 for cards, 16 for controls, buttons 56 high. Error colour `#FFB4AB` is not in the spec (D-041).

## Type (`lib/core/theme/theme.dart`)
Space Grotesk (headings, big numbers) and Inter (body), bundled variable fonts in `assets/fonts` (D-040), weights via `FontVariation`. Mapped onto the Material type scale roles. Sizes scale with the system font size.

## Shared widgets (`lib/core/widgets/widgets.dart`)
GradientCard, SurfaceCard, PhotoHeader (scrim: 0.1 alpha top, 0.6 at 40%, solid navy bottom), PhotoCard (transparent to 25%, 0.95 navy at the bottom), QProgressBar, SegmentBar, MiniTile, EmptyNote, SectionTitle.

## Navigation
Custom bottom bar (`lib/core/shell/app_shell.dart`): Home, Body, raised lavender "+" (fans out Workout and Food, D-049), Quests, Progress. Custom rather than Material NavigationBar because the spec requires the raised centre button. Back gesture is handled by go_router; predictive back is enabled in the manifest.

## Source of truth
`docs/design/DESIGN_SPEC.md` (D-051). Glass widgets: `lib/core/widgets/glass.dart` (D-053).

## Motion
See D-050. Helpers in `lib/core/widgets/motion.dart`: `Reveal`/`staggered` (screen load), `CountUp`, `PressScale`; animated `QProgressBar` and `SegmentBar`; `_rise` page transition in `lib/core/router.dart`. All respect reduced motion.

## Brand
Logo = three ascending bars (`#5C469C`, `#A58BE0`, `#D4ADFC`), drawn in code by `LogoMark` / `LogoLockup` (`lib/core/widgets/logo.dart`) from the exact proportions of `design/brand/questfit-mark.svg`. Launcher icon: adaptive icon with the supplied foreground and background layers (`android/app/src/main/res/mipmap-*`). Source files for every size are in `design/brand/`. The Google "G" on the sign-in button is Google's official asset (`assets/brand/google_g.png`).

## Screens in Phase 1
Sign-in (welcome), profile form (first run and edit, with live target preview), Home, Body, Quests, Progress, Log workout, Log food. Body, Quests, Progress, Log workout and Log food are layout placeholders with honest empty states and disabled controls; real data arrives in their own phases.

## Rules applied
- Empty states say what will appear, never fake data. No XP, levels or stats (D-016).
- Targets always carry "Estimates, not medical advice."
- Touch targets >= 48 dp, icon-only buttons have tooltips/semantic labels, progress bars expose their value. Enforced by `test/a11y_test.dart` at 1.0x and 1.5x text size.
- Photos are decorative (excluded from semantics); their text sits on the scrim.

## Visual checks
`SHOTS=1 flutter test --update-goldens test/shots_test.dart` renders every screen to `test/_shots/` (git-ignored). It is a widget-test render, not a device screenshot: icons show as empty boxes there only because the icon font is not loaded in tests.

## Logging redesign (Phase 4b, D-068 to D-071)
Goal: logging a normal gym day takes taps, not typing, and spends no AI quota. Text/voice stays for odd days.

**Glass everywhere (D-068).** Every control follows DESIGN_SPEC "Glass": glossy pill for the one primary action per screen, glass pill for secondary, glass chips, round glass icon buttons. The kit is `glass.dart` + `glass_kit.dart`: `GlassChip` (40 dp pill, 48 dp hit area, selected = lavender tint), `GlassIconButton` (round, tooltip required, 48 dp hit area even when drawn smaller), `GlassFab` (64 dp, glossy when active, breathing glow while listening; static under reduced motion), `GlassCard` (glass look without blur, for cards inside scrolling lists), `GlassPanel` (frosted, navy-tinted, for sheets/dialogs/toasts). `GlassButton` gains a disabled state, an optional icon and ellipsis instead of overflow. Overlays are glass too: `showGlassSheet` (grab handle, follows the keyboard), `showGlassDialog` / `showGlassConfirm` (page blurs behind, card springs in; icon, title, message, glossy or danger action plus a glass cancel), `showGlassToast` (floating glass toast with an icon) replace every AlertDialog, Material sheet and SnackBar. Add/stepper taps give a selection haptic. The Google sign-in button stays white (Google brand rules). Solid gradient cards stay solid.

**Log workout (D-069).** Hero photo stays (back = glass arrow button top-left, D-077; Log food and the plan screen match). Below it a glossy segmented control: **Pick exercises** (default) | **Describe it**; the two modes cross-fade.
- *Today card* (gradient card): planned day: "TODAY · WEDNESDAY", the day's name, its exercises, and **Start Push** (glossy, empty session) or **Add the other N** (glass, skips exercises already in the session); **Edit plan** chip. Rest day: "Rest day", "Recovery counts too", Edit plan. No plan yet: "Know what to train each day" and **Set up a plan**.
- *Your session*: one glass card per exercise (no blur), staggered in with `Reveal`. Header: the exercise's icon (UIX Icons line SVG in lavender, D-073/D-075), name, "Last time: 3 × 8 × 60 kg" when there is history, remove button. Strength rows: set badge, reps stepper (−/+1, stops at 1), kg stepper (−/+2.5, stops at 0, 0 shows "BW"); the number changes with a small scale-fade; tapping a number opens the row sheet to type it or delete the row. **Add set** copies the last set; **Remove set** beside it removes the last set when there is more than one (D-077). Cardio rows: "5 km · 28:00", or "Add a distance or a time" in the error colour with an icon; tap to edit. A new exercise starts with its sets from the last workout that had it (last 30 workouts), else one set of 8 reps at bodyweight. An invalid row shows an error icon in its badge (not colour alone). A number the AI could not read shows "—" until set (D-080).
- *Add exercises*: a glass button opens a glass sheet: search field, group chips (All, Chest, Back, Legs, Shoulders, Arms, Core, Cardio), rows with a check circle (multi-select), rows already in the session marked "In your session". A search with no match offers **Add "…" as Strength / Cardio**. Glossy **Add N exercises**.
- *Describe it*: text field, Templates / Gym / Run chips (+ **Save as template** once there is text), **Fill it in for me**, and the note "Uses 1 of your daily AI reads. Picking exercises uses none." Parsed rows are appended to the session (exercises already there are skipped), the text is kept as the workout's raw text, and the mode switches back to Pick: one editor, no separate review stage.
- *Mic FAB* bottom right, above the save bar. Tap: switch to Describe and dictate; a glass "Listening…" banner appears; tap again to stop. Dictation keeps going across pauses (the phone's recogniser stops after 1-3 s of silence; we restart it and append) until Stop, 2 minutes, or the app goes to the background. Labels "Start dictation" / "Stop dictation".
- *Save bar*: a glass panel pinned at the bottom once the session has rows, glossy "Save workout" (disabled until every row is valid) with the mic beside it; the mic is the bottom-right FAB only while the session is empty. One glossy action per screen: while the save bar shows, **Fill it in for me** becomes a glass button. Saving shows a glass toast: "Workout saved" or "New PR: …" with a trophy icon.
- *Leaving* with anything added asks "Discard this workout?" (glass confirm), from the close button and the system back gesture.

**Weekly plan (D-070).** Route `/plan`, reached from the Today card and Profile ("Training · Weekly plan · 4 days a week"). Hero photo, then four built-in plans as glass radio tiles (Full body 3x, Upper/Lower 4x, Push/Pull/Legs 6x, Runner 3+2); the tile matching the current week is selected. Choosing one asks "Replace your week?" (only when a week exists) then writes the days. Below: Mon-Sun glass rows ("Mon · Push · Bench press · …" or "Rest"); tapping a day opens a glass sheet with the day's name, its exercises with remove buttons, **Add exercises** (same picker, 15 max), **Save day** and **Rest day**. Today is the ISO weekday in the profile time zone, worked out on every build.

**Log food (D-071).** Same hero header as Log workout (berries photo, glass close). Camera / Gallery become glass buttons with icons; the photo sits in a glass card; the same mic FAB dictates into the note (input stage only); "Add an item" and "Enter it by hand instead" are glass chips; item rows are glass cards (error rim when grams are 0); the item editor is a glass sheet; leaving with a photo, note or items asks "Discard this meal?"; saving shows "Meal saved".

**Home.** Recent meal and workout rows are glass cards with an icon, a glass delete button, a glass "Delete this meal?" confirm and a toast after deleting (or an error toast if it fails).

**Loaders (D-079).** AI work shows a *live checklist* card: title and % on one line, a 4 dp lavender bar, then a row per real step (done = lavender circle with check, active = lavender spinner with a rotating phrase in secondary text, to do = outlined circle with secondary label). On success every step ticks and the card holds 450 ms. Lists that load show *shimmer skeletons* shaped like their cards (icon tile, two lines, value) instead of a spinner or an empty state. Reduced motion: no easing, spinner, phrase change or shimmer.

**Busy buttons (D-082).** While the primary pill works, it keeps full colour and shows what is happening ("Saving workout") with three navy dots pulsing in turn and a soft white sweep across the pill every 1.4 s. Reduced motion: the label only.

## Body (Phase 5, planned, egm-reviewed; mock `AthBody.dc.html`)
Order as in the mock: header "Body" + "Water, sleep and weight in one place", Water, Last night's sleep, Weight, then the Activity card (D-089). No Save button: water, sleep and weight all save on their own (D-097). Each card loads with a shimmer skeleton (D-079) and has its own error line with Retry; one failing card never blocks the others. "Today" is recomputed on resume and on save.
- **Water (D-087):** "1.8 / 2.75 L" (target D-057; "—" without one), 12-segment bar, filled = floor(12 × ml / target), all 12 when over target with the true litres shown. +250 ml / +500 ml / Custom (glass sheet, 50-2000 ml). Each tap saves one entry at once (rapid taps are separate entries) and shows a glass toast with **Undo** (deletes that entry; `showGlassToast` gains one optional action). A failed save or undo shows an error toast and the total does not move.
- **Last night's sleep (D-088):** duration big ("7h 10m", from the two instants so DST nights are right), Bed and Woke as glass time pickers shown in the profile time zone. Wake = `day`; Bed is on the day before when its clock time is at or after Woke's. Inline errors: same times, more than 16 h, wake time in the future. "How rested?" five 48 dp circles (1-5, optional, selected lavender) with "Tired" and "Fully rested" captions under the ends (D-096). Tapping the hour or minutes in the time sheet opens a 4-column grid, so any time is one tap (D-096). Caption "Filled in from Health Connect when available." only when connected. A saved night shows and stays editable.
- **Weight:** "Today (kg)" stepper (the Log workout `_Stepper`, made shared) prefilled with the latest weight, empty when there is none; 30-300, step 0.1. "Last 6 weeks: −0.8 kg" with six bars, ISO weeks (Monday) in the profile time zone, this week plus five earlier; each bar = that week's latest entry; empty weeks are gaps; bars scale over at least a 4 kg span centred on the data, so a small change looks small (D-096); past bars use `Q.placeholder` (at least 3:1 on the card), this week lavender; the change = newest bar − oldest non-empty bar, hidden with fewer than 2 bars. The mock's "Weigh-in: Mondays" label is dropped (D-027). Neutral copy only; no praise for losing.
- **Saving (D-097, replaces Save check-in):** sleep and weight save on their own 2 s after the last change, and at once when the app is hidden or the screen closes; one write at a time, an unchanged value is not written (a touched weight still saves once even if equal to the latest, so a same-value weigh-in counts for its week). Health Connect's night is saved without a touch, like steps. Under the sleep and weight cards a quiet status: "Saving…", a lavender check "Saved", or "Couldn't save. Check your connection." with Retry (TalkBack live region).
- **Activity (D-089, D-090):** glass card: today's steps and active kcal ("—" for a metric without permission or while loading; 0 once read with nothing recorded, plus the line "Nothing recorded today yet. Your phone or watch adds steps through Health Connect.", D-096), then today's Health Connect sessions as rows (icon, "Run · 5.2 km · 31 min", distance omitted when missing) with an **Add as workout** chip, or "Added" when a workout has that session's id. Other states as in ARCHITECTURE (install, connect, allow more access, open settings; hidden on unsupported phones). Pull-to-refresh on the screen syncs.
- **Profile:** new "Health Connect" row in the App section with the status text and the same tap action as the card (hidden on unsupported phones).
- **Avatar (D-086):** the shared `Avatar` widget takes an optional image, so the photo shows everywhere the avatar does (Home, Profile header, edit form). Tap the circle in the edit form: camera or gallery through the Log food picker, moved to `lib/core` with a size parameter (512 px longest side, JPEG), cover-cropped in the circle. Uploads at once (not on Save); disabled on the first-run form until the profile exists. "Remove photo" when one exists. Image bytes come from `storage.download`, cached by `avatar_updated_at`; the initial shows while loading, on error and when there is no photo.
- Home's Today card shows water and last night's sleep ("—" when none) from the same providers.

## Motion and interaction rules (D-093, from the user's 10 tips)
Apply on every screen; they refine, never replace, the approved look (colours, fonts, layout stay).
1. **Pause to confirm success.** A save never ends on a toast alone: the button that saved holds a short success state (check + "Saved", about 900 ms) before the screen moves on.
2. **Expand the same element.** A value that changes grows or fills in place (water bar segments fill, numbers count up, a row expands into its editor) instead of being replaced, so the eye keeps it.
3. **Crossfade icons with a blur.** Icon changes (mic on/off, play/stop, check marks, rested circles) cross-fade through a short blur instead of a hard swap.
4. **Rubber band past the edge.** Scrolling past the end stretches (Android's stretch overscroll on every scroll view), never a hard stop.
5. **Reveal with masks.** Entrances wipe in (a clip that grows) rather than only fading.
6. **Stage the focus.** When one thing needs attention (a sheet, a dialog, a step in progress), everything else dims.
7. **Frequency of use.** The more often something is used, the less it animates: list staggers and entrances play on the first visit of a session only; repeat taps (water +250, steppers) give only a quick press response.
8. **Fitts's law.** The main action is big and close to the thumb: primary buttons full width at the bottom, 56-60 dp tall; nothing important in the top corners except back/close.
9. **Hick's law.** Fewer choices: one primary action per screen, secondary actions as chips, no menus that list everything.
10. **Doherty threshold.** Every tap answers in under 400 ms: optimistic updates where a write is cheap to undo (water), a pressed state at once, a skeleton or progress for anything slower.
Reduced motion: rules 2, 3, 5 and 7 fall back to instant changes; 1 keeps the success state without animation.
