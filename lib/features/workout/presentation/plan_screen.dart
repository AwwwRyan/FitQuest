import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/loaders.dart';
import '../../../core/widgets/glass_kit.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/data/auth_repository.dart';
import '../data/workout_repository.dart';
import 'exercise_icon.dart';
import '../domain/exercises.dart';
import 'exercise_picker.dart';

bool _sameWeek(List<PlanDay> a, List<PlanDay> b) {
  if (a.length != b.length) return false;
  for (final x in a) {
    final y = b.where((d) => d.weekday == x.weekday).firstOrNull;
    if (y == null || y.title != x.title || y.exercises.join('|') != x.exercises.join('|')) return false;
  }
  return true;
}

/// The weekly plan (D-070): start from a built-in plan, then change any day. The Log workout
/// screen shows today's day and adds its exercises in one tap.
class PlanScreen extends ConsumerWidget {
  const PlanScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final week = ref.watch(planDaysProvider);
    final days = week.value ?? const <PlanDay>[];
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          PhotoHeader(
            asset: 'hero_overhead_press',
            height: 200,
            leading: GlassIconButton(icon: Icons.arrow_back, tooltip: 'Back', onPressed: () => context.pop()),
            child: Semantics(header: true, child: Text('Weekly plan', style: text.headlineLarge)),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 8, 20, 32 + MediaQuery.paddingOf(context).bottom),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: week.hasError
                  ? [Text("We couldn't load your plan. Check your connection.", style: text.bodyMedium?.copyWith(color: Q.error))]
                  : !week.hasValue
                  ? [const SkeletonList(count: 4, label: 'Loading your plan')]
                  : staggered([
                      Text(
                        "Each day's exercises show up when you log a workout that day. Sets and weights come from your last session.",
                        style: text.bodyMedium?.copyWith(color: Q.textSecondary),
                      ),
                      const SectionTitle('Start from a plan'),
                      for (final p in builtInPlans)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: GlassRadioTile(
                            title: p.name,
                            description: p.blurb,
                            selected: _sameWeek(p.days, days),
                            onTap: () => _apply(context, ref, p, days),
                          ),
                        ),
                      const SectionTitle('Your week'),
                      for (var w = 1; w <= 7; w++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _DayRow(weekday: w, day: days.where((d) => d.weekday == w).firstOrNull),
                        ),
                    ]),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _apply(BuildContext context, WidgetRef ref, BuiltInPlan p, List<PlanDay> current) async {
    if (_sameWeek(p.days, current)) return;
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context);
    if (current.isNotEmpty) {
      final ok = await showGlassConfirm(
        context,
        title: 'Replace your week?',
        message: 'Your current days will be swapped for ${p.name}. Logged workouts stay as they are.',
        confirmLabel: 'Use ${p.name}',
        cancelLabel: 'Keep my week',
        icon: Icons.calendar_month_outlined,
      );
      if (!ok) return;
    }
    final uid = ref.read(authSessionProvider).value?.user.id ?? '';
    final repo = ref.read(workoutRepositoryProvider);
    showGlassToast(messenger, 'Setting up ${p.name}…', icon: Icons.event_repeat); // the save takes a moment
    try {
      await repo.applyPlan(uid, p.days);
      container.invalidate(planDaysProvider);
      showGlassToast(messenger, '${p.name} is your plan now', icon: Icons.event_available);
    } catch (_) {
      showGlassToast(messenger, "We couldn't change your plan. Check your connection and try again.", icon: Icons.error_outline);
    }
  }
}

class _DayRow extends ConsumerWidget {
  const _DayRow({required this.weekday, required this.day});
  final int weekday;
  final PlanDay? day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final name = weekdayNames[weekday - 1];
    final d = day;
    return Semantics(
      button: true,
      label: '$name, ${d == null ? 'rest day' : '${d.title}: ${d.exercises.join(', ')}'}. Edit',
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(Q.radius),
          onTap: () => _edit(context, ref),
          child: GlassCard(
            highlight: d != null,
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(children: [
              SizedBox(
                width: 44,
                child: Text(name.substring(0, 3), style: text.labelLarge?.copyWith(color: d == null ? Q.textSecondary : Q.lavender)),
              ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(d?.title ?? 'Rest', style: text.titleMedium?.copyWith(color: d == null ? Q.textSecondary : Q.text)),
                  if (d != null)
                    Text(d.exercises.map(displayName).join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis, style: text.bodySmall?.copyWith(color: Q.textSecondary)),
                ]),
              ),
              const Icon(Icons.chevron_right, color: Q.placeholder),
            ]),
          ),
        ),
      ),
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context);
    final uid = ref.read(authSessionProvider).value?.user.id ?? '';
    final repo = ref.read(workoutRepositoryProvider);
    final r = await showGlassSheet<Object>(context, builder: (_) => _DaySheet(weekday: weekday, day: day));
    if (r == null) return; // dismissed
    try {
      if (r is PlanDay) {
        await repo.savePlanDay(uid, r);
      } else {
        await repo.deletePlanDay(uid, weekday); // 'rest'
      }
      container.invalidate(planDaysProvider);
      showGlassToast(messenger, r is PlanDay ? '${weekdayNames[weekday - 1]} saved' : '${weekdayNames[weekday - 1]} is a rest day', icon: Icons.event_available);
    } catch (_) {
      showGlassToast(messenger, "We couldn't save that day. Check your connection and try again.", icon: Icons.error_outline);
    }
  }
}

/// Edit one weekday. Returns a PlanDay, or 'rest'.
class _DaySheet extends StatefulWidget {
  const _DaySheet({required this.weekday, required this.day});
  final int weekday;
  final PlanDay? day;

  @override
  State<_DaySheet> createState() => _DaySheetState();
}

class _DaySheetState extends State<_DaySheet> {
  late final _title = TextEditingController(text: widget.day?.title ?? '');
  late List<String> _ex = [...?widget.day?.exercises];

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  bool get _ok => _title.text.trim().isNotEmpty && _ex.isNotEmpty;

  Future<void> _add() async {
    final picks = await showGlassSheet<List<(String, String)>>(
      context,
      builder: (_) => ExercisePickerSheet(already: _ex.toSet(), max: 15 - _ex.length),
    );
    if (picks == null || !mounted) return;
    setState(() => _ex = [..._ex, for (final (n, _) in picks) if (!_ex.contains(n)) n].take(15).toList());
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(weekdayNames[widget.weekday - 1], style: text.titleLarge),
        const SizedBox(height: 16),
        TextField(
          controller: _title,
          maxLength: 40,
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.done,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Name of the day', hintText: 'Push, Legs, Long run'),
        ),
        const SizedBox(height: 4),
        Text('Exercises', style: text.titleSmall),
        const SizedBox(height: 8),
        if (_ex.isEmpty) Text('None yet.', style: text.bodyMedium?.copyWith(color: Q.textSecondary)),
        for (final (i, e) in _ex.indexed)
          Reveal(
            key: ValueKey(e),
            index: i,
            child: SizedBox(
              height: 52,
              child: Row(children: [
                ExerciseIcon(e, cardio: findExercise(e)?.cardio == true, size: 20, color: Q.textSecondary),
                const SizedBox(width: 12),
                Expanded(child: Text(displayName(e), style: text.bodyLarge)),
                GlassIconButton(
                  icon: Icons.close,
                  size: 36,
                  tooltip: 'Remove ${displayName(e)}',
                  onPressed: () => setState(() => _ex = [..._ex]..removeAt(i)),
                ),
              ]),
            ),
          ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: GlassChip(label: 'Add exercises', icon: Icons.add, onTap: _ex.length >= 15 ? null : _add),
        ),
        const SizedBox(height: 20),
        Row(children: [
          if (widget.day != null) ...[
            Expanded(child: GlassButton(label: 'Rest day', danger: true, onPressed: () => Navigator.pop(context, 'rest'))),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: GlossyButton(
              label: 'Save day',
              onPressed: _ok ? () => Navigator.pop(context, PlanDay(weekday: widget.weekday, title: _title.text.trim(), exercises: _ex)) : null,
            ),
          ),
        ]),
      ]),
    );
  }
}
