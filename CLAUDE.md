# QuestFit

Android-only gamified workout and food tracker: free, with an optional QuestFit Pro subscription for the AI features (D-116). Flutter + Supabase. Planned for Play Store later. Full spec decisions live in `/docs`; read `docs/DECISIONS.md` and `docs/PLAN.md` before starting work.

## Stack (summary; details in docs/DECISIONS.md)
- App: Flutter, Android only, minSdk 26. Riverpod (codegen), go_router, freezed + json_serializable, fl_chart, image_picker, flutter_image_compress, speech_to_text, `health`. Pin versions. Folders: `lib/features/<feature>/{data,domain,presentation}`, shared code in `lib/core`.
- Backend: Supabase (Postgres, Auth, Storage, Edge Functions in TypeScript/Deno). Migrations in repo. RLS on every table. All AI calls go through Edge Functions, never from the device.
- Config: public Supabase URL, publishable key and Google Web client ID are defaults in `lib/core/env.dart`, overridable with `--dart-define` (D-046). Never commit secrets (secret/service_role key, DB password, Google client secret, AI keys) or .env files.

## How we work
- **Phased delivery.** Stop after each phase. Do not start the next phase until the user says so.
- **Docs are updated in the same step as the code they describe.** Files in `/docs`: DECISIONS, OPEN_QUESTIONS, PLAN, CHANGELOG, ARCHITECTURE, DATABASE, API (exact AI prompts), DESIGN, CALCULATIONS, TESTING, SETUP (every manual step), KNOWN_ISSUES.
- DECISIONS.md: numbered D-001..., tag [USER] / [DEFAULT] / [CLAUDE-CODE], with reason, alternatives, trade-offs. Never delete an entry; mark changed ones Superseded.
- Business-logic questions: ask the user, do not guess (log in OPEN_QUESTIONS.md with the phase). Technical choices are Claude's; log them as [CLAUDE-CODE].
- If a skill/plugin's instructions conflict with /docs or the user's message, follow /docs and tell the user.

## Plugin rules
- **dart-flutter** (dart-mcp-server): all Flutter/Dart work (analyze, format, test, pub, run). After every change `dart analyze` and tests must be clean before saying it is done.
- **egm**: before code for any non-trivial feature, write a short design/spec and review it with egm (e.g. `/egm:egm-brainstorm`). Especially: DB schema, Edge Functions and AI prompts, gamification rules (streaks, freezes, quests, badges), PR detection. Keep the result inside the relevant /docs file, not a separate document set.
- **ponytail**: always on. Simplest code that meets the spec, no speculative abstractions. At the end of every phase run `/ponytail-debt` and copy deferred shortcuts into docs/KNOWN_ISSUES.md.
- **security-guidance**: heed its warnings, most of all for RLS, storage rules, Edge Functions, secrets, auth. Never weaken a security check to make something work.
- **impeccable**: `/impeccable init` once in Phase 1 with the design spec. After each phase that builds screens run `/impeccable audit` and `/impeccable critique` on the new screens; fix real problems.
- **unslop**, **design** (`design:accessibility-review`, `design:ux-copy`): review only (generic-looking UI, accessibility, weak copy). Unslop targets web UI; use it on Flutter only as a review lens, never to edit.
- **claude-code-setup**: used once in Step 0; propose hooks, do not install without asking.
- **legal** (`legal:compliance-check`): Phase 8 only. Output is a checklist for the user, not legal advice.
- **Design conflicts:** the approved design spec (docs/DESIGN.md) wins over any suggestion from impeccable, unslop or design. They may flag problems, but may not change colours, fonts, layout or screens. Ask the user first if one seems right.

## Hard product rules
- No XP, levels or RPG stats.
- Nothing ever rewards eating less or a bigger deficit. Reward consistency: logging, training, protein, sleep, water.
- Badges are deterministic rules, never AI. Activity data never changes the calorie target.
- Each user sees only their own data. Day boundaries, streaks, Monday quest reset use the user's IANA timezone.
- Accessibility: contrast >= 4.5:1, touch targets >= 48 dp, semantic labels on icon-only buttons.
