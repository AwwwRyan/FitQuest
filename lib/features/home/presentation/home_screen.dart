import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/widgets.dart';
import '../../food/data/food_repository.dart';
import '../../food/domain/meal.dart';
import '../../profile/data/profile_repository.dart';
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
    final recent = ref.watch(recentMealsProvider).value ?? [];
    final bottomInset = Q.navClearance + MediaQuery.paddingOf(context).bottom;

    return ListView(
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.paddingOf(context).top + 12,
        20,
        bottomInset,
      ),
      children: staggered([
        Row(
          children: [
            Expanded(
              child: Text(
                name.isEmpty ? 'Hello' : 'Hi, $name',
                style: text.headlineMedium,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Q.raised,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.local_fire_department,
                    size: 18,
                    color: Q.lavender,
                  ),
                  const SizedBox(width: 6),
                  Text('0 days', style: text.labelMedium),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Avatar(name: name, size: 48, onTap: () => context.push('/profile'), semanticLabel: 'Profile'),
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
                      value: '0 L',
                      sub: 'of ${t == null ? '—' : litres(t.waterMl)}',
                    ),
                    const SizedBox(width: 10),
                    const MiniTile(
                      onGradient: true,
                      icon: Icons.bedtime_outlined,
                      label: 'Sleep',
                      value: '—',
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
        const SectionTitle('This week'),
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Weekly quests', style: text.titleMedium),
              const SizedBox(height: 4),
              Text(
                'Quests are built from your last 7 days of logs. Start logging and they\'ll appear.',
                style: text.bodyMedium?.copyWith(color: Q.textSecondary),
              ),
              const SizedBox(height: 14),
              const SegmentBar(total: 4, filled: 0),
            ],
          ),
        ),
        const SectionTitle('Recent'),
        if (recent.isEmpty)
          const EmptyNote(
            icon: Icons.history,
            title: 'Nothing logged yet',
            body: 'Log a workout or a meal and it shows up here.',
          )
        else
          for (final m in recent) _MealTile(meal: m),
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
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.only(left: 16),
        decoration: BoxDecoration(color: Q.card, borderRadius: BorderRadius.circular(Q.radiusSmall)),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(names, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.titleSmall),
              Text('${t.kcal.round()} kcal · ${t.proteinG.round()} g protein', style: text.bodySmall?.copyWith(color: Q.textSecondary)),
            ]),
          ),
          IconButton(
            tooltip: 'Delete meal',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('Delete this meal?'),
                  content: const Text('It is removed from your totals, along with its photo.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep meal')),
                    TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete meal')),
                  ],
                ),
              );
              if (ok != true) return;
              await ref.read(foodRepositoryProvider).deleteMeal(meal);
              ref.invalidate(todayMealsProvider);
              ref.invalidate(recentMealsProvider);
            },
          ),
        ]),
      ),
    );
  }
}
