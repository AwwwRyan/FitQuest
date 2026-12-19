# Product

<!-- impeccable:product-schema 1 -->

<!-- Written by `/impeccable init`. Visual design authority is docs/DESIGN.md and the approved spec in docs/DECISIONS.md (D-020); this file holds product truth only. -->

## Platform

android

## Stack

Flutter (Android only, minSdk 26) with Supabase. Decided by the user; see docs/DECISIONS.md.

## Users

The owner and friends first, later the public (free app, Play Store). They want to log workouts and meals quickly, including Indian home and restaurant food, in plain language, voice or photos, and see their own progress. Each user sees only their own data. No social features in v1.

## Product Purpose

A free gamified workout and food tracker. Success is a user who keeps logging and training week after week, not one who eats the least.

## Positioning

Gamified through consistency (streaks, streak freezes, weekly AI-generated quests, deterministic badges) with no XP, levels or RPG stats. A food estimator that understands Indian food. A neighbouring tracker could not truthfully claim: nothing in this app ever rewards eating less or a bigger deficit.

## Operating Context

Used one-handed on a phone, often right after a meal or a workout. Photos, voice and short text are the main inputs. Day boundaries and the Monday quest reset follow the user's own timezone.

## Capabilities and Constraints

Profile and calorie/protein targets, food logging by photo and note with AI estimates, workout logging by typed or spoken text, water, sleep, weight (entered any time), read-only Health Connect, streaks, quests, badges, progress. All AI runs server-side. Estimates only, not medical advice. No comparison framing of past days against targets (D-030). Open: minimum age (Q-017), low-BMI guard (Q-018).

## Brand Commitments

Name: QuestFit. Single dark theme, Space Grotesk and Inter, lavender on navy; the approved spec is binding and wins over any plugin suggestion (docs/DECISIONS.md D-020, D-023).

## Evidence on Hand

Licensed photos in assets/images (credits in assets/images/CREDITS.md). No users, testimonials or benchmarks yet; do not invent any.

## Product Principles

- Reward consistency (logging, training, protein, sleep, water), never restriction.
- Estimates are labelled as estimates; the app informs, it does not diagnose.
- No shame and no comparison: past days are plain numbers.
- Fast to log: few taps, forgiving input, every AI result editable before saving.
- Private by default: own-data-only, no AI keys on device, photos never sent to summaries.

## Accessibility & Inclusion

Text contrast at least 4.5:1, touch targets at least 48 dp, semantic labels on icon-only buttons.
