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
