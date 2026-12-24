import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../body/data/health_sync.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/glass_kit.dart';
import '../../../core/widgets/motion.dart';
import '../../auth/data/auth_repository.dart';
import '../../quests/data/quest_repository.dart';
import '../../workout/data/workout_repository.dart';
import '../data/profile_repository.dart';
import '../domain/targets.dart';

const _activityName = {
  ActivityLevel.sedentary: 'Sedentary',
  ActivityLevel.light: 'Light',
  ActivityLevel.moderate: 'Moderate',
  ActivityLevel.active: 'Active',
  ActivityLevel.veryActive: 'Very active',
};
const _goalName = {Goal.lose: 'Lose', Goal.maintain: 'Maintain', Goal.gain: 'Gain'};

String _num(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

class _Row {
  const _Row(this.label, this.value, {this.highlight = false, this.edit = false, this.route, this.tab = false});
  final bool tab; // route is a bottom-nav tab: go there instead of pushing
  final String label;
  final String value;
  final bool highlight;
  final bool edit; // tapping opens the edit form
  final String? route; // or another screen
}

String _hcText(HcState s) => switch (s.status) {
      HcStatus.connected => s.granted.length < HealthService.types.length ? 'Connected · some access' : 'Connected',
      HcStatus.needsInstall => 'Needs install',
      _ => 'Not connected',
    };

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
    final hc = ref.watch(healthStateProvider).value;
    if (p == null) return const Scaffold();

    final sections = <(String, List<_Row>)>[
      (
        'Body',
        [
          _Row('Height', '${_num(p.heightCm)} cm', edit: true),
          _Row('Weight', weight == null ? '—' : '${_num(weight)} kg', edit: true),
          _Row('Date of birth', DateFormat('d MMM yyyy').format(p.dateOfBirth), edit: true),
          _Row('Sex', p.sex == Sex.male ? 'Male' : 'Female', edit: true),
        ],
      ),
      (
        'Goals and targets',
        [
          _Row('Goal', _goalName[p.goal]!, highlight: true, edit: true),
          _Row('Activity level', _activityName[p.activityLevel]!, edit: true),
          _Row('Calories', t == null ? '—' : '${NumberFormat.decimalPattern().format(t.kcal)} kcal'),
          _Row('Protein', t == null ? '—' : '${t.proteinG} g'),
          _Row('Water', t == null ? '—' : litres(t.waterMl)),
        ],
      ),
      ('Training', [_Row('Weekly plan', planDays == 0 ? 'Not set' : '$planDays days a week', route: '/plan')]),
      (
        'App',
        [
          if (hc != null && hc.status != HcStatus.unsupported) _Row('Health Connect', _hcText(hc), route: '/body', tab: true),
          _Row('Time zone', p.timezone),
          const _Row('Units', 'kg · cm'),
        ],
      ),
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
                  child: Semantics(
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
                for (final (title, rows) in sections) ...[
                  const SizedBox(height: 18),
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 8),
                    child: Semantics(header: true, child: Text(title, style: text.titleMedium)),
                  ),
                  GlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      children: [
                        for (var i = 0; i < rows.length; i++)
                          _InfoRow(
                            rows[i],
                            last: i == rows.length - 1,
                            onTap: rows[i].route != null
                                ? () => rows[i].tab ? context.go(rows[i].route!) : context.push(rows[i].route!)
                                : rows[i].edit
                                ? () => context.push('/profile/edit')
                                : null,
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                GlassButton(
                  label: 'Sign out',
                  onPressed: () async {
                    await ref.read(authRepositoryProvider).signOut();
                    if (context.mounted) context.go('/sign-in');
                  },
                ),
                const SizedBox(height: 10),
                GlassButton(
                  label: 'Delete account and data',
                  danger: true,
                  onPressed: () => _confirmDelete(context, ref),
                ),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
  final ok = await showGlassConfirm(
    context,
    title: 'Delete your account?',
    message: "This permanently removes your profile, logs and photos. It can't be undone.",
    confirmLabel: 'Delete everything',
    cancelLabel: 'Keep my account',
    icon: Icons.warning_amber_rounded,
    danger: true,
  );
  if (!ok || !context.mounted) return;
  try {
    await ref.read(authRepositoryProvider).deleteAccount();
    if (context.mounted) context.go('/sign-in');
  } catch (_) {
    if (context.mounted) {
      showGlassToast(ScaffoldMessenger.of(context), "We couldn't delete your account. Check your connection and try again.", icon: Icons.error_outline);
    }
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

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.row, {required this.last, this.onTap});
  final _Row row;
  final bool last;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final content = Container(
      constraints: const BoxConstraints(minHeight: 52),
      decoration: BoxDecoration(border: last ? null : const Border(bottom: BorderSide(color: Q.track))),
      child: Row(
        children: [
          Expanded(child: Text(row.label, style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w500, color: Q.text))),
          Text(row.value, style: text.bodyMedium?.copyWith(color: row.highlight ? Q.lavender : Q.textSecondary)),
          if (onTap != null) ...[
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right, size: 18, color: Q.placeholder),
          ],
        ],
      ),
    );
    if (onTap == null) {
      return Semantics(label: '${row.label}, ${row.value}', excludeSemantics: true, child: content);
    }
    return Semantics(
      button: true,
      label: '${row.label}, ${row.value}. Edit',
      excludeSemantics: true,
      child: InkWell(onTap: onTap, child: content),
    );
  }
}
