# QuestFit design spec (v1, final)

This is the source of truth for how the app looks and moves. Where it disagrees with the original kickoff prompt's "Design" section, **this file wins**. The original section described solid buttons, a full-width nav bar with a raised "+" in the middle, and the name "Quest Fit". All three are replaced here.

## What's in this folder

- `DESIGN_SPEC.md`: this file. Build from it.
- `screens/*.dc.html`: the source of each approved mockup. They are HTML/CSS made for a design canvas, so they won't run as-is. Read them for **exact values** (colours, sizes, spacing, copy, states). If this spec and a mockup disagree on a number, use the mockup.
- `screenshots/*.png`: pictures of some of the final screens, for a quick look.
- `design/brand/` (repo root): the app icon and the logo mark, already in the repo.

## Name and brand

- The name is **QuestFit**: one word, with a capital Q and a capital F. Use it everywhere: app label, sign-in screen, store listing and docs.
- The logo is the "Climb" mark: three rising rounded bars. Use the SVG as it is:
  ```svg
  <svg viewBox="0 0 120 120"><rect x="20" y="66" width="22" height="36" rx="6" fill="#5C469C"/><rect x="49" y="46" width="22" height="56" rx="6" fill="#A58BE0"/><rect x="78" y="20" width="22" height="82" rx="6" fill="#D4ADFC"/></svg>
  ```
- **Android launcher icon:** use `design/brand/adaptive-foreground-432.png` and `adaptive-background-432.png` (or the SVGs) for the adaptive icon. Use `questfit-icon-512.png` for the Play Store.

## Colour tokens

| Token | Hex | Use |
|---|---|---|
| bg | `#0C134F` | Screen background |
| card | `#141C66` | Solid cards |
| raised | `#1D267D` | Raised surfaces |
| track | `#26307F` | Progress tracks, dividers |
| purple | `#5C469C` | Gradients only |
| lavenderMid | `#A58BE0` | Logo, secondary accents |
| lavender | `#D4ADFC` | Primary actions, fills, highlights. Text on it is navy `#0C134F` |
| text | `#FFFFFF` | Main text |
| textSoft | `#B9B3E6` | Secondary text, unselected labels |
| textSoft2 | `#EDE0FF` / `#D7CFF5` | Captions on gradients |
| placeholder | `#8F89C4` | Text-field hints |
| danger | `#FFB3BE` | "Delete account and data" text and outline |

- **Gradient cards:** `#5C469C` to `#1D267D` at about 135°.
- **Fonts:** Space Grotesk (500/600/700) for headings and big numbers. Inter (400–700) for everything else.
- **Radii:** cards 20–24, inputs 20 (multi-line) or pill, buttons pill (999).

## Glass (the core style)

All controls are glass: text fields, buttons, chips, tabs, the nav and the round icon buttons. Solid gradient cards stay as they are.

**Glass surface** (from the mockups):
- Fill: white at 8% (`rgba(255,255,255,0.08)`). The nav and "+" use 10%.
- Blur: 18 px (nav: 20 px), with saturation about 150%.
- Border: 1 px of white at 18%.
- Top inner highlight: a 1 px line of white at 22% along the top edge.
- Shadow: `0 6px 20px rgba(4,8,40,0.3)`. The nav and "+" use `0 12px 32px rgba(4,8,40,0.5)`.

**Flutter build:** use `ClipRRect`, then `BackdropFilter(ImageFilter.blur(sigmaX: 18, sigmaY: 18))`, then a `DecoratedBox` with the fill and border. Draw the highlight as a 1 px top gradient or a `foregroundDecoration`. Put it in **one reusable `GlassSurface` widget** and use it everywhere.
- **Performance:** blur is costly on low-end Android. Keep blurred areas small and few on screen at once. Never blur inside list items that scroll. If a device can't keep up, fall back to a solid `#1D267D` at 85% (put a single switch in the theme).
- **Contrast:** text on glass over photos must still reach 4.5:1. The dark photo gradients handle most of this. Check it in the accessibility review.

**Primary button: glossy lavender pill**
- Fill: a vertical gradient from `rgba(236,220,255,0.96)` to `rgba(212,173,252,0.9)`.
- Border: 1 px of white at 55%.
- Inner highlight: white at 80%. Glow: `0 8px 24px rgba(212,173,252,0.28)`.
- Text: navy, 600–700 weight. Height 56–60.

**Other buttons and fields**
- **Secondary button:** a glass pill with white text.
- **Danger button:** a transparent pill with a 1 px `#FFB3BE` outline and `#FFB3BE` text.
- **Sign in with Google:** a white pill 58 high with dark text `#1F1F1F`. Use **Google's official button assets and branding rules**; the mockup's "G" is only a placeholder.
- **Text fields:** glass, white text, `#8F89C4` hint. Focus border: lavender at 55%.
- **Chips:** small glass pills.

## Bottom navigation

- It floats over content: 14 px from each side, 16 px from the bottom, 68 tall. Add a bottom content padding of about 110 so nothing hides behind it.
- **Left:** a glass pill (padding 6) with **four tabs**: Home, Body, Quests, Progress. Each tab shows its icon above its label. Labels are 11–12 px: white when active, `#B9B3E6` when not.
- **Active tab:** a lighter inner pill, white at 16% with a top highlight of white at 22% and shadow `0 4px 14px rgba(4,8,40,0.35)`.
- **Right:** a separate **68 × 68 round glass "+"** that opens Log workout.

## Motion

Use one motion language across the app: a **sliding pill with a slight springy overshoot**.

| Thing | Duration | Curve |
|---|---|---|
| Pill slide (nav, segmented controls) | 460 ms | `Cubic(0.34, 1.45, 0.64, 1.0)` |
| Label colour change | 220 ms | `Curves.easeOut` |
| Press feedback (scale to 0.95) | 160 ms | `Curves.easeOut` |
| Active nav icon (scale 1.0 to 1.08) | 460 ms | same Cubic |
| "+" button press (icon turns 90°) | 300 ms | `Curves.easeOutBack` |

- **How the pill moves:** draw one highlight behind the options. Move it with `AnimatedPositioned` or `AnimatedSlide`, and use `LayoutBuilder` to find each slot's left edge: `index × (slotWidth + gap)`. Do **not** fade the selection between buttons.
- **Reduced motion:** if `MediaQuery.of(context).disableAnimations` is true, every duration is `Duration.zero` and the pill jumps.
- **Shared widgets:** build `GlassSegmentedControl<T>` and `GlassNavBar` once and reuse them. `NavDemo.dc.html` shows the nav motion, and the segmented controls in `AthMeal`, `AthProgress` and `ProfileEdit` show the same pill.

## Segmented controls

There is one widget, `GlassSegmentedControl`, with two looks:
- **Soft** (default): the pill is lavender at 30% with a 1 px border of lavender at 55% and a top highlight of white at 30%. The selected label is white. Used for the Progress range (Week/Month/3M/6M/Year), Profile sex (Male/Female) and Profile goal (Lose/Maintain/Gain).
- **Glossy**: the pill is the primary-button gloss and the selected label is navy. Used for Log food's "Photo + note / Text only".

Track: the glass surface, pill-shaped, padding 4, gap 4 (6 on Log food). Height 38–42.

**Accessibility:** expose each option as a selectable tab or radio button with its label. Each touch target is at least 48 dp tall; grow the hit area if the pill is smaller.

## Screens

There is no XP and there are no levels anywhere. Nothing rewards eating less.

1. **Welcome / sign in** (`SignIn.dc.html`):
   - Full-bleed sprint photo with a dark gradient.
   - The QuestFit wordmark with the Climb mark.
   - Headline: "Say the workout. Snap the plate. Keep climbing."
   - Three glass feature chips, then the Google button, then a line with Terms and Privacy links.
2. **Create profile** (`ProfileEdit.dc.html`, create mode):
   - Shown after the first Google sign-in when the user has no profile.
   - Title "Set up your profile"; the button says **Create profile** and goes to Home.
3. **Home** (`AthHome.dc.html`):
   - Greeting, then a glass streak chip, then a **round avatar button** (initial, gradient ring) that opens Profile.
   - Today gradient card (calories, then protein, water and sleep).
   - Log workout and Log food photo cards.
   - Weekly quest card, Recent list, nav.
4. **Log workout** (`AthWorkout.dc.html`):
   - Input state: a big glass text field, chips, the mic, and "Fill it in for me".
   - Parsed state: Strength and Cardio rows with PR chips, "+ Add exercise", and Save.
5. **Log food** (`AthMeal.dc.html`):
   - The "Photo + note / Text only" glossy segmented control. Text-only hides the photo area.
   - Then the photo area, glass note field, AI estimate card, high-protein ideas row (no scrollbar), and Re-analyse and Save.
6. **Body** (`AthBody.dc.html`): water, sleep with "how rested" circles, weight, and Save check-in.
7. **Quests** (`AthQuests.dc.html`): sprint header, "1 / 3", quest cards, and the badge grid.
8. **Progress** (`AthProgress.dc.html`):
   - The range segmented control, then tiles and chart for the chosen range.
   - "Summarise [period] with AI", which runs only on tap and then shows insights.
   - Food over time, then PRs split into Lifts and Runs.
9. **Profile** (`Profile.dc.html`, new):
   - Blurred photo header with glass Back and **Edit** buttons, the avatar, the name, and "Training since … · Goal: …".
   - Three stat tiles: day streak, workouts, badges.
   - Grouped rows with chevrons:
     - **Body:** height, weight, date of birth, sex
     - **Goals and targets:** goal, activity level, calories, protein, water
     - **App:** Health Connect status, time zone, units
   - **Sign out** (secondary) and **Delete account and data** (danger). Delete needs a confirmation step and must really delete the server data (a Play Store requirement).
10. **Edit profile** (`ProfileEdit.dc.html`, edit mode):
    - Same form, pre-filled. Title "Edit profile", a back button, and a **Save changes** button that returns to Profile.
    - **Fields:** photo picker (circle with a + badge), name, sex (segmented control, with the note "Used only to estimate your calorie needs."), date of birth (date picker), height in cm and weight in kg.
    - **Activity:** a 5-option radio list with descriptions (Sedentary, Light, Moderate, Active, Very active).
    - **Goal:** a segmented control.
    - **Live "Your daily targets" card:** calories, protein and water update as fields change, using the same unit-tested calculator as the rest of the app. It ends with the note "Estimated from your height, weight, age and activity. These are starting points, not medical advice."

## Flows

- **Sign in:** Google sign-in, then Create profile if there's no profile, otherwise Home.
- **Profile:** Home avatar → Profile → Edit → Edit profile → Save changes → Profile (with targets recalculated).
- **Sign out:** back to Sign in.
- **Delete account:** confirm, delete the server data and auth user, then back to Sign in.
- **"+" button:** opens Log workout from any tab.
