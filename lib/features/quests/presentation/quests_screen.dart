import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/time.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/glass_kit.dart';
import '../../../core/widgets/loaders.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/widgets.dart';
import '../../profile/data/profile_repository.dart';
import '../data/quest_repository.dart';
import '../domain/gamification.dart';
import 'badge_emblem.dart';

/// "new set in 3d 14h": time left until Monday 00:00 in the user's zone (D-044).
String resetCountdown(String zone, {DateTime? now}) {
  final today = todayIn(zone);
  final next = instantIn(zone, addDays(mondayOf(today), 7), 0, 0);
  final left = next.difference((now ?? DateTime.now()).toUtc());
  final d = left.inDays, h = left.inHours % 24, m = left.inMinutes % 60;
  if (d > 0) return 'new set in ${d}d ${h}h';
  if (h > 0) return 'new set in ${h}h ${m}m';
  return 'new set in ${m < 1 ? 1 : m}m';
}

class QuestsScreen extends ConsumerWidget {
  const QuestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final zone = ref.watch(profileProvider).value?.timezone ?? 'UTC';
    final game = ref.watch(gamificationProvider);
    final g = game.value;
    final bottomInset = Q.navClearance + MediaQuery.paddingOf(context).bottom;
    final done = g?.quests.where((q) => q.completedOn != null).length;
    return RefreshIndicator(
      onRefresh: () => ref.refresh(gamificationProvider.future),
      child: ListView(
        padding: EdgeInsets.only(bottom: bottomInset),
        children: staggered(once: 'quests', [
          PhotoHeader(
            asset: 'hero_sprint',
            height: 240,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (done == null && game.isLoading)
                  Semantics(label: 'Quests loading', child: const Skeleton(width: 120, height: 48, radius: 12))
                else
                  Semantics(
                    label: done == null ? 'Quests loading' : '$done of 3 quests done this week',
                    excludeSemantics: true,
                    child: Text('${done ?? '—'} / 3', style: text.displayMedium),
                  ),
                Text(
                  'done this week · ${resetCountdown(zone)}',
                  style: text.titleMedium?.copyWith(color: Q.textTertiary),
                ),
                if (g != null) ...[
                  const SizedBox(height: 12),
                  _Pill(icon: Icons.ac_unit, label: 'Freezes: ${g.streak.held} of 2'),
                ],
              ],
            ),
          ),
          Padding(
            padding: pagePadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 12),
                ..._questSection(context, ref, game),
                SectionTitle(
                  'Badges',
                  trailing: g == null
                      ? null
                      : Text(
                          '${g.badges.length} of ${badgeCatalogue.length}',
                          style: text.titleSmall?.copyWith(color: Q.textSecondary),
                        ),
                ),
                _BadgeGrid(earned: g?.badges ?? const {}),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  List<Widget> _questSection(BuildContext context, WidgetRef ref, AsyncValue<Gamification?> game) {
    final text = Theme.of(context).textTheme;
    final g = game.value;
    if (game.hasError && g == null || g != null && g.questsFailed) {
      return [
        Semantics(
          liveRegion: true,
          child: SurfaceCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Couldn't load this week's quests.", style: text.titleMedium),
                const SizedBox(height: 4),
                Text('Check your connection.', style: text.bodyMedium?.copyWith(color: Q.textSecondary)),
                const SizedBox(height: 12),
                GlassButton(label: 'Retry', icon: Icons.refresh, onPressed: () => retryQuests(ref)),
              ],
            ),
          ),
        ),
      ];
    }
    if (g == null && !game.isLoading) return const []; // signed out
    if (g == null || g.quests.isEmpty) {
      return [
        for (var i = 0; i < 3; i++)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Skeleton(height: 132, radius: Q.radius),
          ),
      ];
    }
    final firstFreeze = g.quests.where((q) => q.freeze).firstOrNull?.slot;
    return [
      Text("Picked for you from last week's logs", style: text.bodyMedium?.copyWith(color: Q.textSecondary)),
      const SizedBox(height: 12),
      for (final q in g.quests)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: QuestCard(quest: q, progress: g.progress[q.slot]!, gradient: q.slot == firstFreeze),
        ),
    ];
  }
}

String rewardLabel(Quest q) => q.freeze ? 'streak freeze' : '${badgeDef('q_${q.kind.name}')!.name} badge';

class QuestCard extends StatelessWidget {
  const QuestCard({super.key, required this.quest, required this.progress, this.gradient = false});
  final Quest quest;
  final QuestProgress progress;
  final bool gradient;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final done = quest.completedOn;
    final count = done != null ? 'Done' : progress.label;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text(quest.title, style: text.titleMedium)),
            const SizedBox(width: 12),
            if (done != null) const Icon(Icons.check_circle, color: Q.lavender, size: 22),
            if (done == null) Text(count, style: text.titleMedium),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          done != null ? 'Done ${DateFormat('EEEE').format(done)}' : quest.why,
          style: text.bodyMedium?.copyWith(color: Q.textTertiary),
        ),
        const SizedBox(height: 12),
        QProgressBar(value: done != null ? 1 : progress.fraction, height: 4),
        const SizedBox(height: 10),
        Text(
          'Reward: ${done != null ? 'earned' : rewardLabel(quest)}',
          style: text.labelMedium?.copyWith(color: Q.textSecondary),
        ),
      ],
    );
    return Semantics(
      container: true,
      excludeSemantics: true,
      label:
          '${quest.title}, ${done != null ? 'done' : progress.label.replaceAll(' / ', ' of ')}, '
          'reward ${done != null ? 'earned' : rewardLabel(quest)}',
      child: gradient ? GradientCard(child: body) : SurfaceCard(padding: const EdgeInsets.all(20), child: body),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: Q.white10,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: Q.white18),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: Q.lavender),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.labelLarge),
      ],
    ),
  );
}

class _BadgeGrid extends StatelessWidget {
  const _BadgeGrid({required this.earned});
  final Map<String, DateTime> earned;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final order = [
      ...badgeCatalogue.where((b) => earned.containsKey(b.key)),
      ...badgeCatalogue.where((b) => !earned.containsKey(b.key)),
    ];
    // Wrap (not a fixed-ratio grid) so names can grow with the system font size.
    return LayoutBuilder(
      builder: (context, box) {
        final w = (box.maxWidth - 3 * 8) / 4;
        return Wrap(
          spacing: 8,
          runSpacing: 16,
          children: [
            for (final b in order)
              SizedBox(
                width: w,
                child: Semantics(
                  button: true,
                  label: earned.containsKey(b.key)
                      ? '${b.name}, earned ${DateFormat('d MMMM y').format(earned[b.key]!)}'
                      : '${b.name}, not earned yet',
                  excludeSemantics: true,
                  child: PressScale(
                    child: InkResponse(
                      onTap: () => _sheet(context, b, earned[b.key]),
                      radius: 48,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Column(
                          children: [
                            BadgeEmblem(badge: b, earned: earned.containsKey(b.key)),
                            const SizedBox(height: 6),
                            Text(
                              b.name,
                              textAlign: TextAlign.center,
                              style: text.labelSmall?.copyWith(
                                color: earned.containsKey(b.key) ? Q.text : Q.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  void _sheet(BuildContext context, BadgeDef b, DateTime? on) => showGlassSheet<void>(
    context,
    builder: (c) {
      final text = Theme.of(c).textTheme;
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BadgeEmblem(badge: b, earned: on != null, size: 80),
            const SizedBox(height: 12),
            Text(b.name, style: text.headlineSmall),
            Text(b.family.label, style: text.labelMedium?.copyWith(color: Q.textSecondary)),
            const SizedBox(height: 10),
            Text(b.how, style: text.bodyLarge),
            const SizedBox(height: 6),
            Text(
              on != null ? 'Earned ${DateFormat('d MMM y').format(on)}' : 'Not earned yet',
              style: text.bodyMedium?.copyWith(color: Q.textSecondary),
            ),
            const SizedBox(height: 20),
            GlossyButton(label: 'Close', onPressed: () => Navigator.of(c).pop()),
          ],
        ),
      );
    },
  );
}
