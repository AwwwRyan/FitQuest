# Known issues and deferred shortcuts

## Ponytail debt (end of Phase 1)
`/ponytail-debt` found 0 `shortcut:` markers in code, 0 without a trigger. The deferrals below are real but were not marked in code; they are listed here so they do not rot.

## Deferred on purpose
- **Tablets and landscape.** Layouts are phone-portrait first. Tablets get a stretched phone UI and a bottom bar instead of a rail (Material guidance). Trigger: before listing on tablets, or if testers use tablets. Cheap stop-gap: cap content width, or exclude tablets in Play Console.
- **Custom bottom bar, not Material NavigationBar.** Needed for the raised "+" (spec). Loses the built-in "Tab 1 of 4" semantics; selected state and labels are set manually. Trigger: accessibility review in Phase 8.
- **`profiles.updated_at` is set by the app,** not a database trigger. Trigger: Phase 2 schema review.
- **Placeholder screens have disabled buttons without explanations.** Body, Quests, Progress, Log workout and Log food are layout-only. Each is replaced in its own phase.
- **Quest reset countdown assumes a Monday 00:00 reset in the user's timezone** (D-006). Confirm when quests are built (Phase 6).
- **Single dark theme, no Material You dynamic colour** (spec D-020).
- **Google sign-in and Supabase calls are not covered by automated tests** (no project to test against yet). First real test is SETUP.md step 5. If Supabase reports a nonce error, log it here and revisit "Skip nonce checks".
- **`freezed` is a prerelease (4.0.0-dev.3).** The only freezed version compatible with the current `riverpod_generator` (analyzer 13+). Trigger: switch to the stable release as soon as freezed 4 is published; re-run build_runner.
- **Widget-test screenshots are not device screenshots** (no emulator run yet: the app needs Supabase config to get past "Setup needed"). Trigger: first emulator pass once SETUP.md is done.
- **Debug APK builds** (`flutter build apk --debug`, first build about 11 minutes). It has not been installed or launched on a device or emulator yet.
- **Terms and Privacy links on the welcome screen are not live** (D-048). Phase 8: host the pages, then open them with `url_launcher` (needs approval as a direct dependency).
- **Launcher icon not yet checked on a device.** Themed (monochrome) icon uses the coloured foreground layer; check on Android 13+.
- **Welcome photo crop** is tuned by eye against the mock (`alignment` in `sign_in_screen.dart`); adjust if it differs on your phone.
- **Animations are tested for behaviour only**, not for feel. Check timing on a real phone (fan-out, screen reveals, bars) and tell me what to speed up or tone down.
- **Glass blur cost on low-end Android is unmeasured.** Blur is on the nav, the round +, segmented controls and fan-out buttons. If a device janks, set `Q.glassBlur = false` (solid fallback). Check on a real budget phone.
- **Glass in widget-test renders is flat**: no photo behind it, and icon glyphs show as boxes. Check the blur and contrast on a device with a photo behind the nav.
- **Nav contrast over photos** relies on the D-056 fade; re-check when Progress (food photo card) and Quests get real content.
- **Buttons are not glass yet**: primary glossy pill, secondary glass pill, danger outline, glass chips and the round icon buttons from DESIGN_SPEC are still the old Material buttons. Not in this step.
- **Sign-in "Continue with Google"** is a custom white pill with Google's G. DESIGN_SPEC asks for Google's official button assets and branding rules; check them before Play Store.
- **Home**: avatar button is done (Phase 1b); the "Goal: maintain" label and quest card restyle from AthHome.dc.html are not.
- **Glass looks (soft/glossy) pill is fixed 42 dp high** inside a 50 dp track; labels at 1.5x text size were checked, 2x was not.
- **/ponytail-debt not run** (it runs at the end of a phase).
- **Profile photo not built.** Avatar is an initial only; upload, storage bucket and policy come with Phase 2 (D-058). The form's avatar has no + badge for the same reason.
- **Delete account and data is a stub** (snackbar). Real deletion needs a service-role Edge Function in Phase 2; the Play Store in-app deletion link in Phase 8.
- **Profile stat tiles are 0** until workouts, streaks and badges exist (Phases 4 and 6). Health Connect row and "Training since" line are omitted.
- **Time zone fix (D-059):** profiles saved as UTC stay UTC until the user saves Edit profile once.
- **Phase 1b glass buttons**: primary is glossy and secondary/danger exist as widgets, but the Log food, Log workout and sign-in buttons still use the older Material buttons.
- **Profile header photo** is `hero_overhead_press.jpg` chosen by eye (the mockup's image is not in the repo); no blur applied.
