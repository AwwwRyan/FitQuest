import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../pro/presentation/pro_promo.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/glass_kit.dart';
import '../../../core/widgets/loaders.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/widgets.dart';
import '../../body/data/body_repository.dart';
import '../../body/data/health_sync.dart';
import '../../food/data/food_repository.dart';
import '../../food/domain/meal.dart';
import '../../profile/data/profile_repository.dart';
import '../../quests/data/quest_repository.dart';
import '../../quests/presentation/quests_screen.dart';
import '../../workout/presentation/exercise_icon.dart';
import '../../workout/domain/exercises.dart';
import '../../workout/data/workout_repository.dart';
import '../../workout/domain/workout.dart';
import '../../profile/domain/targets.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final name = ref.watch(profileProvider).value?.displayName ?? '';
    final t = ref.watch(targetsProvider);
    final eaten = totalsOf((ref.watch(todayMealsProvider).value ?? []).expand((m) => m.items));
    final target = t?.kcal ?? 0;
    final kcal = (target - eaten.kcal.round()).clamp(0, target); // shortcut: never shows a negative or "over" number; add a neutral over state if it's asked for
    final mealsAsync = ref.watch(recentMealsProvider), workoutsAsync = ref.watch(recentWorkoutsProvider);
    final loading = !mealsAsync.hasValue && !mealsAsync.hasError || !workoutsAsync.hasValue && !workoutsAsync.hasError;
    final meals = mealsAsync.value ?? [];
    final workouts = workoutsAsync.value ?? [];
    ref.watch(planDaysProvider);
    ref.watch(healthAutoSyncProvider); // Health Connect sync once per app launch (D-091)
    final game = ref.watch(gamificationProvider);
    final water = (ref.watch(todayWaterProvider).value ?? []).fold<int>(0, (a, e) => a + e.ml);
    final night = ref.watch(lastNightProvider).value; // load the plan now (kept alive), so Log workout's Today card shows at once
    // Newest first, 5 in total across meals and workouts.
    final recent = <(DateTime, Widget)>[
      for (final m in meals) (m.eatenAt, _MealTile(meal: m)),
      for (final w in workouts) (w.performedAt, _WorkoutTile(workout: w)),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    final bottomInset = Q.navClearance + MediaQuery.paddingOf(context).bottom;

    return ListView(
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.paddingOf(context).top + 12,
        20,
        bottomInset,
      ),
      children: staggered(once: 'home', [
        Row(
          children: [
            Expanded(
              child: Text(
                name.isEmpty ? 'Hello' : 'Hi, $name',
                style: text.headlineMedium,
              ),
            ),
            if (game.value == null && game.isLoading)
              Semantics(label: 'Loading your streak', child: const Skeleton(width: 190, height: 40, radius: 20))
            else
              GlassChip(
                label: streakLabel(game),
                icon: Icons.local_fire_department,
                onTap: () => context.go('/quests'),
                semanticLabel: '${streakLabel(game)}. Open quests',
              ),
            const SizedBox(width: 8),
            Avatar(name: name, size: 48, image: _photo(ref), onTap: () => context.push('/profile'), semanticLabel: 'Profile'),
          ],
        ),
        const SizedBox(height: 20),
        GradientCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Today',
                style: text.titleMedium?.copyWith(color: Q.textTertiary),
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  CountUp(kcal, style: text.displayMedium),
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'kcal left',
                      style: text.titleMedium?.copyWith(color: Q.textTertiary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              QProgressBar(
                value: target == 0 ? 0 : (eaten.kcal / target).clamp(0.0, 1.0),
                semanticLabel: 'Calories eaten today',
              ),
              const SizedBox(height: 16),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    MiniTile(
                      onGradient: true,
                      icon: Icons.egg_alt_outlined,
                      label: 'Protein',
                      value: '${eaten.proteinG.round()} g',
                      sub: 'of ${t?.proteinG ?? 0} g',
                    ),
                    const SizedBox(width: 10),
                    MiniTile(
                      onGradient: true,
                      icon: Icons.water_drop_outlined,
                      label: 'Water',
                      value: litres(water),
                      sub: 'of ${t == null ? '—' : litres(t.waterMl)}',
                    ),
                    const SizedBox(width: 10),
                    MiniTile(
                      onGradient: true,
                      icon: Icons.bedtime_outlined,
                      label: 'Sleep',
                      value: night == null ? '—' : '${night.length.inHours}h ${night.length.inMinutes % 60}m',
                      sub: 'last night',
                    ),
                  ],
                ),
              ),
              if (t != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    'Estimates, not medical advice.',
                    style: text.bodySmall?.copyWith(color: Q.textTertiary),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: PhotoCard(
                asset: 'hero_boxing',
                title: 'Log workout',
                showPlus: true,
                onTap: () => context.push('/log-workout'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: PhotoCard(
                asset: 'food_chicken_bowl',
                title: 'Log food',
                showPlus: true,
                onTap: () => context.push('/log-food'),
              ),
            ),
          ],
        ),
        const ProPromoCard(),
        const SectionTitle('This week'),
        _WeeklyQuestCard(game: game),
        const SectionTitle('Recent'),
        if (loading)
          const SkeletonList(label: 'Loading your recent logs')
        else if (recent.isEmpty)
          const EmptyNote(
            icon: Icons.history,
            title: 'Nothing logged yet',
            body: 'Log a workout or a meal and it shows up here.',
          )
        else
          for (final r in recent.take(5)) r.$2,
      ]),
    );
  }
}

class _MealTile extends ConsumerWidget {
  const _MealTile({required this.meal});
  final Meal meal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final t = meal.totals;
    final names = meal.items.map((i) => i.name).join(', ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassCard(
        padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
        child: Row(children: [
          const Icon(Icons.restaurant, size: 20, color: Q.lavender),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(names, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.titleSmall),
              Text('${t.kcal.round()} kcal · ${t.proteinG.round()} g protein', style: text.bodySmall?.copyWith(color: Q.textSecondary)),
            ]),
          ),
          GlassIconButton(
            icon: Icons.delete_outline,
            size: 40,
            tooltip: 'Delete meal',
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final ok = await showGlassConfirm(
                context,
                title: 'Delete this meal?',
                message: 'It is removed from your totals, along with its photo.',
                confirmLabel: 'Delete meal',
                cancelLabel: 'Keep meal',
                icon: Icons.delete_outline,
                danger: true,
              );
              if (!ok) return;
              try {
                await ref.read(foodRepositoryProvider).deleteMeal(meal);
                ref.invalidate(todayMealsProvider);
                ref.invalidate(recentMealsProvider);
                showGlassToast(messenger, 'Meal deleted', icon: Icons.delete_outline);
              } catch (_) {
                showGlassToast(messenger, "We couldn't delete it. Check your connection and try again.", icon: Icons.error_outline);
              }
            },
          ),
        ]),
      ),
    );
  }
}

class _WorkoutTile extends ConsumerWidget {
  const _WorkoutTile({required this.workout});
  final Workout workout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final sets = workout.entries.where((e) => e.isStrength).length;
    final efforts = workout.entries.length - sets;
    final detail = [
      if (sets > 0) '$sets ${sets == 1 ? 'set' : 'sets'}',
      if (efforts > 0) '$efforts cardio',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassCard(
        padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
        child: Row(children: [
          ExerciseIcon(
            workout.entries.isEmpty ? '' : workout.entries.first.exercise,
            cardio: workout.entries.isNotEmpty && !workout.entries.first.isStrength,
            size: 20,
            color: Q.lavender,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(displayName(workout.label), maxLines: 1, overflow: TextOverflow.ellipsis, style: text.titleSmall),
              Text(detail, style: text.bodySmall?.copyWith(color: Q.textSecondary)),
            ]),
          ),
          GlassIconButton(
            icon: Icons.delete_outline,
            size: 40,
            tooltip: 'Delete workout',
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final ok = await showGlassConfirm(
                context,
                title: 'Delete this workout?',
                message: 'It is removed from your history and personal records.',
                confirmLabel: 'Delete workout',
                cancelLabel: 'Keep workout',
                icon: Icons.delete_outline,
                danger: true,
              );
              if (!ok) return;
              try {
                await ref.read(workoutRepositoryProvider).delete(workout.id);
                ref.invalidate(recentWorkoutsProvider);
                showGlassToast(messenger, 'Workout deleted', icon: Icons.delete_outline);
              } catch (_) {
                showGlassToast(messenger, "We couldn't delete it. Check your connection and try again.", icon: Icons.error_outline);
              }
            },
          ),
        ]),
      ),
    );
  }
}

ImageProvider? _photo(WidgetRef ref) {
  final b = ref.watch(avatarImageProvider).value;
  return b == null ? null : MemoryImage(b);
}

/// "12-day streak", "Start a streak" at 0, "—" while loading or on error.
String streakLabel(AsyncValue<Gamification?> game) {
  final s = game.value?.streak.current;
  if (s == null) return '—';
  return s == 0 ? 'Start a streak' : '$s-day streak';
}

class _WeeklyQuestCard extends StatelessWidget {
  const _WeeklyQuestCard({required this.game});
  final AsyncValue<Gamification?> game;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final g = game.value;
    final next = g?.quests.where((q) => q.completedOn == null).firstOrNull;
    final header = Row(children: [
      Expanded(child: Text('Weekly quest', style: text.titleMedium)),
      TextButton(onPressed: () => context.go('/quests'), child: const Text('All quests')),
    ]);
    // Loading, or this week's quests are still being made: a placeholder shaped like the card.
    if ((g == null && game.isLoading) || (g != null && g.quests.isEmpty && !g.questsFailed)) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        header,
        Semantics(label: "Loading this week's quest", child: const Skeleton(height: 132, radius: Q.radius)),
      ]);
    }
    if (g == null || g.quests.isEmpty) {
      return SurfaceCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          header,
          Text(
            "Couldn't load this week's quests. Open Quests to retry.",
            style: text.bodyMedium?.copyWith(color: Q.textSecondary),
          ),
        ]),
      );
    }
    if (next == null) {
      return SurfaceCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          header,
          Text('All 3 done this week. New set Monday.', style: text.bodyMedium?.copyWith(color: Q.textSecondary)),
        ]),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      header,
      QuestCard(quest: next, progress: g.progress[next.slot]!, gradient: next.freeze),
    ]);
  }
}
