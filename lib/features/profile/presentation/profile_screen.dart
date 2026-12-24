import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/motion.dart';
import '../../quests/data/quest_repository.dart';
import '../../workout/data/workout_repository.dart';
import '../data/profile_repository.dart';
import '../domain/targets.dart';
import 'info_rows.dart';

const _activityName = {
  ActivityLevel.sedentary: 'Sedentary',
  ActivityLevel.light: 'Light',
  ActivityLevel.moderate: 'Moderate',
  ActivityLevel.active: 'Active',
  ActivityLevel.veryActive: 'Very active',
};
const _goalName = {Goal.lose: 'Lose', Goal.maintain: 'Maintain', Goal.gain: 'Gain'};

String _num(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

/// Read-only summary of the profile, opened from the Home avatar (Profile.dc.html).
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final p = ref.watch(profileProvider).value;
    final weight = ref.watch(latestWeightProvider).value;
    final game = ref.watch(gamificationProvider).value;
    final t = ref.watch(targetsProvider);
    final planDays = ref.watch(planDaysProvider).value?.length ?? 0;
    if (p == null) return const Scaffold();

    void edit() => context.push('/profile/edit');
    InfoItem e(String label, String value, {bool highlight = false}) =>
        InfoItem(label, value, highlight: highlight, onTap: edit, action: 'Edit');
    final sections = [
      InfoSection('Body', [
        e('Height', '${_num(p.heightCm)} cm'),
        e('Weight', weight == null ? '—' : '${_num(weight)} kg'),
        e('Date of birth', DateFormat('d MMM yyyy').format(p.dateOfBirth)),
        e('Sex', p.sex == Sex.male ? 'Male' : 'Female'),
      ]),
      InfoSection('Goals and targets', [
        e('Goal', _goalName[p.goal]!, highlight: true),
        e('Activity level', _activityName[p.activityLevel]!),
        InfoItem('Calories', t == null ? '—' : '${NumberFormat.decimalPattern().format(t.kcal)} kcal'),
        InfoItem('Protein', t == null ? '—' : '${t.proteinG} g'),
        InfoItem('Water', t == null ? '—' : litres(t.waterMl)),
      ]),
      InfoSection('Training', [
        InfoItem('Weekly plan', planDays == 0 ? 'Not set' : '$planDays days a week', onTap: () => context.push('/plan'), action: 'Edit'),
      ]),
    ];

    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: staggered(once: 'profile', [
          SizedBox(
            height: 290 + top,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ExcludeSemantics(
                  child: Image.asset('assets/images/hero_overhead_press.jpg', fit: BoxFit.cover, alignment: const Alignment(0.4, -0.4)),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0, 0.55, 1],
                      colors: [Color(0x8C5C469C), Color(0xBF0C134F), Q.bg],
                    ),
                  ),
                ),
                Positioned(
                  left: 20,
                  top: top + 12,
                  child: Semantics(
                    button: true,
                    label: 'Back',
                    excludeSemantics: true,
                    child: PressScale(
                      child: GestureDetector(
                        onTap: () => context.pop(),
                        child: const SizedBox(
                          width: 48,
                          height: 48,
                          child: GlassSurface(child: Center(child: Icon(Icons.chevron_left, color: Q.text))),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 20,
                  top: top + 12,
                  child: Row(
                    children: [
                      Semantics(
                        button: true,
                        label: 'Settings',
                        excludeSemantics: true,
                        child: PressScale(
                          child: GestureDetector(
                            onTap: () => context.push('/settings'),
                            child: const SizedBox(
                              width: 48,
                              height: 48,
                              child: GlassSurface(child: Center(child: Icon(Icons.settings_outlined, color: Q.text))),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Semantics(
                    button: true,
                    label: 'Edit profile',
                    excludeSemantics: true,
                    child: PressScale(
                      child: GestureDetector(
                        onTap: () => context.push('/profile/edit'),
                        child: SizedBox(
                          height: 48,
                          child: GlassSurface(
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            child: Center(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.edit_outlined, size: 16, color: Q.text),
                                  const SizedBox(width: 8),
                                  Text('Edit', style: text.labelLarge?.copyWith(fontSize: 14)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                    ],
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 18,
                  child: Column(
                    children: [
                      Avatar(name: p.displayName, size: 96, image: switch (ref.watch(avatarImageProvider).value) { final b? => MemoryImage(b), _ => null }),
                      const SizedBox(height: 8),
                      Semantics(header: true, child: Text(p.displayName, style: text.headlineMedium)),
                      const SizedBox(height: 4),
                      Text('Goal: ${_goalName[p.goal]!.toLowerCase()}', style: text.bodySmall?.copyWith(color: Q.textSecondary, fontSize: 13)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: _Stat(game?.streak.current.toString() ?? '—', 'day streak', highlight: true)),
                    const SizedBox(width: 8),
                    Expanded(child: _Stat(ref.watch(workoutCountProvider).value?.toString() ?? '—', 'workouts')),
                    const SizedBox(width: 8),
                    Expanded(child: _Stat(game?.badges.length.toString() ?? '—', 'badges')),
                  ],
                ),
                ...sections,
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label, {this.highlight = false});
  final String value;
  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      label: '$value $label',
      excludeSemantics: true,
      child: GlassSurface(
        borderRadius: BorderRadius.circular(20),
        fill: 0.07,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
            Text(value, style: text.headlineMedium?.copyWith(fontSize: 24, color: highlight ? Q.lavender : Q.text)),
            Text(label, style: text.bodySmall?.copyWith(color: Q.textSecondary)),
          ],
        )),
      ),
    );
  }
}
