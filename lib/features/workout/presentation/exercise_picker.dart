import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/glass_kit.dart';
import '../../../core/widgets/motion.dart';
import 'exercise_icon.dart';
import '../domain/exercises.dart';
import '../domain/workout.dart';

/// Search and tap to select several exercises; returns (name, kind) pairs.
class ExercisePickerSheet extends StatefulWidget {
  const ExercisePickerSheet({super.key, required this.already, this.max = 30});
  final Set<String> already;
  final int max; // a plan day holds at most 15

  @override
  State<ExercisePickerSheet> createState() => ExercisePickerSheetState();
}

class ExercisePickerSheetState extends State<ExercisePickerSheet> {
  final _q = TextEditingController();
  String? _group;
  final _picked = <String, String>{}; // name -> kind, in tap order

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _toggle(String name, String kind) {
    if (!_picked.containsKey(name) && _picked.length >= widget.max) return;
    HapticFeedback.selectionClick();
    setState(() => _picked.containsKey(name) ? _picked.remove(name) : _picked[name] = kind);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final q = exerciseKey(_q.text); // "calf raises" finds Calf raise; a custom plural isn't a new exercise
    final list = searchExercises(q, group: _group);
    final custom = q.isNotEmpty && q.length <= 80 && findExercise(q) == null && !widget.already.contains(q);
    final n = _picked.length;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.82,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Add exercises', style: text.titleLarge),
            const SizedBox(height: 12),
            FocusPulse(
              child: TextField(
                controller: _q,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.search,
                onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search or type your own'),
              ),
            ),
          ]),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(children: [
            for (final g in [null, ...exerciseGroups])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: GlassChip(label: g ?? 'All', selected: _group == g, onTap: () => setState(() => _group = g)),
              ),
          ]),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            children: [
              if (custom)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GlassCard(
                    highlight: true,
                    padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Add "${displayName(q)}" as', style: text.bodyLarge),
                      const SizedBox(height: 4),
                      Wrap(spacing: 8, children: [
                        GlassChip(label: 'Strength', leading: ExerciseIcon(q, cardio: false, size: 18), selected: _picked[q] == 'strength', onTap: () => setState(() => _picked[q] = 'strength')),
                        GlassChip(label: 'Cardio', leading: ExerciseIcon(q, cardio: true, size: 18), selected: _picked[q] == 'cardio', onTap: () => setState(() => _picked[q] = 'cardio')),
                      ]),
                    ]),
                  ),
                ),
              if (list.isEmpty && !custom)
                Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: Text('No match. Type the full name to add your own.', textAlign: TextAlign.center, style: text.bodyMedium?.copyWith(color: Q.textSecondary)),
                ),
              for (final e in list) _row(text, e),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          child: GlossyButton(
            label: n == 0 ? 'Pick exercises to add' : 'Add $n ${n == 1 ? 'exercise' : 'exercises'}',
            onPressed: n == 0 ? null : () => Navigator.pop(context, [for (final p in _picked.entries) (p.key, p.value)]),
          ),
        ),
      ]),
    );
  }

  Widget _row(TextTheme text, Exercise e) {
    final had = widget.already.contains(e.name);
    final on = had || _picked.containsKey(e.name);
    return Semantics(
      button: true,
      selected: on,
      enabled: !had,
      label: '${displayName(e.name)}, ${e.group}${had ? ', already in your session' : ''}',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(Q.radiusSmall),
        onTap: had ? null : () => _toggle(e.name, e.kind),
        child: SizedBox(
          height: 56,
          child: Row(children: [
            ExerciseIcon(e.name, cardio: e.cardio, color: on ? Q.lavender : Q.textSecondary),
            const SizedBox(width: 14),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(displayName(e.name), style: text.bodyLarge),
                Text(had ? 'In your session' : e.group, style: text.bodySmall?.copyWith(color: Q.textSecondary)),
              ]),
            ),
            AnimatedContainer(
              duration: reducedMotion(context) ? Duration.zero : const Duration(milliseconds: 200),
              curve: motionCurve,
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: on ? Q.lavender : Colors.transparent,
                border: Border.all(color: on ? Q.lavender : Q.white40, width: 1.5),
              ),
              child: on ? const Icon(Icons.check, size: 18, color: Q.bg) : null,
            ),
          ]),
        ),
      ),
    );
  }
}

