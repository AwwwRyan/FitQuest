import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/time.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/widgets.dart';
import '../../profile/data/profile_repository.dart';

const _badges = [
  ('First PR', Icons.emoji_events_outlined),
  ('7-day streak', Icons.local_fire_department_outlined),
  ('30-day streak', Icons.local_fire_department_outlined),
  ('First 5K', Icons.directions_run),
  ('100 km run', Icons.route_outlined),
  ('10 workouts', Icons.fitness_center),
  ('Protein week', Icons.egg_alt_outlined),
  ('Body-weight bench', Icons.accessibility_new),
];

/// Quests reset on Monday in the user's timezone (D-006).
String resetCountdown(String zone) {
  final today = todayIn(zone);
  final days = (DateTime.monday - today.weekday + 7) % 7;
  final left = days == 0 ? 7 : days;
  return left == 1 ? 'Resets tomorrow' : 'Resets in $left days';
}

class QuestsScreen extends ConsumerWidget {
  const QuestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final zone = ref.watch(profileProvider).value?.timezone ?? 'UTC';
    final bottomInset = Q.navClearance + MediaQuery.paddingOf(context).bottom;
    return ListView(
      padding: EdgeInsets.only(bottom: bottomInset),
      children: staggered(once: 'quests', [
        PhotoHeader(
          asset: 'hero_sprint',
          height: 240,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('0 / 3', style: text.displayMedium),
              Text('done this week · ${resetCountdown(zone)}',
                  style: text.titleMedium?.copyWith(color: Q.textTertiary)),
            ],
          ),
        ),
        Padding(
          padding: pagePadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 12),
              const EmptyNote(
                icon: Icons.flag_outlined,
                title: 'Your quests are on the way',
                body: 'Three quests built from your last week land here at the start of each week. Rewards are streak freezes and badges.',
              ),
              const SectionTitle('Badges'),
              // Wrap (not a fixed-ratio grid) so labels can grow with the system font size.
              LayoutBuilder(
                builder: (context, box) {
                  final w = (box.maxWidth - 3 * 12) / 4;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 16,
                    children: [
                      for (final b in _badges)
                        SizedBox(
                          width: w,
                          child: Semantics(
                            label: '${b.$1}, locked',
                            excludeSemantics: true,
                            child: Column(children: [
                              Container(
                                width: 64,
                                height: 64,
                                decoration: const BoxDecoration(color: Q.card, shape: BoxShape.circle),
                                child: Icon(b.$2, color: Q.textSecondary.withValues(alpha: 0.6)),
                              ),
                              const SizedBox(height: 6),
                              Text(b.$1,
                                  textAlign: TextAlign.center,
                                  style: text.labelSmall?.copyWith(color: Q.textSecondary)),
                            ]),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ]),
    );
  }
}
