import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/dictation.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/time.dart';
import '../../../core/voice_vocab.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/glass_kit.dart';
import '../../../core/widgets/loaders.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/data/auth_repository.dart';
import '../../food/domain/meal.dart' show newUuid;
import '../../profile/data/profile_repository.dart';
import '../data/workout_repository.dart';
import '../domain/exercises.dart';
import '../domain/workout.dart';
import 'exercise_icon.dart';
import 'exercise_picker.dart';

enum _Mode { pick, describe }

String _num(double v) => double.parse(v.toStringAsFixed(2)).toString().replaceAll(RegExp(r'\.0$'), '');

/// Log a workout (D-069): pick exercises and adjust sets with steppers, or describe it in words
/// (AI). Both build one session; saving is the same either way.
class LogWorkoutScreen extends ConsumerStatefulWidget {
  const LogWorkoutScreen({super.key});

  @override
  ConsumerState<LogWorkoutScreen> createState() => _LogWorkoutScreenState();
}

class _LogWorkoutScreenState extends ConsumerState<LogWorkoutScreen> {
  final _text = TextEditingController();
  final _id = newUuid();
  final DateTime _at = DateTime.now(); // fixed, so a retry keeps the same time
  // Captured while mounted: late callbacks must not touch `ref`.
  late final WorkoutRepository _repo;
  late final String _uid;
  late final Dictation _mic;
  final _vocab = VoiceVocab([for (final e in exerciseLibrary) e.name], fuzzy: true, filler: workoutFiller);

  _Mode _mode = _Mode.pick;
  List<WorkoutEntry> _entries = [];
  final List<String> _raw = []; // described text that was turned into rows
  String? _title, _provider, _model, _error;
  bool _parsing = false, _saving = false, _listening = false, _leaving = false;
  int _parseStep = 0; // StepLoader: 0 while the one parse request runs, 1 done
  Map<String, List<WorkoutEntry>> _last = const {};

  bool get _valid => _entries.isNotEmpty && _entries.every((e) => e.valid);
  bool get _dirty => _entries.isNotEmpty || _text.text.trim().isNotEmpty;
  Set<String> get _inSession => {for (final e in _entries) e.exercise.trim().toLowerCase()};

  @override
  void initState() {
    super.initState();
    _repo = ref.read(workoutRepositoryProvider);
    _uid = ref.read(authSessionProvider).value?.user.id ?? ''; // the router only reaches this screen signed in
    _mic = Dictation(
      vocab: _vocab,
      onText: (t) {
        if (!mounted) return;
        _text.value = TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
        setState(() {});
      },
      onActive: (on) {
        if (mounted) setState(() => _listening = on);
      },
      onFail: (m) {
        if (mounted) setState(() => _error = m);
      },
    );
    _loadHistory();
  }

  // shortcut: "last time" looks at the last 30 workouts only; add a per-exercise query if that misses real history.
  Future<void> _loadHistory() async {
    try {
      final h = await _repo.recent(_uid, limit: 30);
      if (!mounted) return;
      _vocab.add([for (final w in h) for (final e in w.entries) e.exercise]); // the user's own exercises too
      setState(() => _last = lastSessionSets(h));
    } catch (_) {} // prefill is a nicety; the screen works without it
  }

  @override
  void dispose() {
    _mic.dispose();
    _text.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------ session edits

  void _addExercise(String name, String kind) {
    final key = name.trim().toLowerCase();
    if (_inSession.contains(key)) return;
    _entries = [..._entries, ...startingSets(key, kind, _last)];
  }

  void _addMany(Iterable<(String, String)> picks) {
    final before = _entries.length;
    setState(() {
      for (final (n, k) in picks) {
        _addExercise(n, k);
      }
      _error = null;
    });
    if (_entries.length > before) HapticFeedback.lightImpact();
  }

  void _addPlanDay(PlanDay d) {
    _title ??= d.title;
    _addMany([for (final n in d.exercises) (n, findExercise(n)?.kind ?? 'strength')]);
  }

  void _replace(int i, WorkoutEntry e) => setState(() => _entries = [..._entries]..[i] = e);

  void _addSet(List<int> idx) {
    final last = _entries[idx.last];
    setState(() => _entries = [..._entries]..insert(idx.last + 1, last));
    HapticFeedback.selectionClick();
  }

  void _removeSet(List<int> idx) {
    setState(() => _entries = [..._entries]..removeAt(idx.last));
    HapticFeedback.selectionClick();
  }

  void _removeExercise(List<int> idx) {
    final drop = idx.toSet();
    setState(() => _entries = [for (var i = 0; i < _entries.length; i++) if (!drop.contains(i)) _entries[i]]);
  }

  Future<void> _editRow(int i) async {
    final r = await showGlassSheet<Object>(context, builder: (_) => _EntrySheet(entry: _entries[i]));
    if (!mounted || r == null) return; // dismissed
    setState(() {
      if (r is WorkoutEntry) {
        _entries = [..._entries]..[i] = r;
      } else {
        _entries = [..._entries]..removeAt(i); // 'delete'
      }
    });
  }

  Future<void> _openPicker() async {
    final picks = await showGlassSheet<List<(String, String)>>(context, builder: (_) => ExercisePickerSheet(already: _inSession));
    if (picks != null && picks.isNotEmpty && mounted) _addMany(picks);
  }

  // ------------------------------------------------------------------ describe (AI)

  Future<void> _toggleMic() async {
    if (_mic.active) return _mic.stop();
    setState(() {
      _mode = _Mode.describe;
      _error = null;
    });
    await _mic.start(_text.text);
  }

  void _prefill(String s) {
    final t = _text.text.trim();
    _text.text = t.isEmpty ? s : '$t $s';
    setState(() {});
  }

  Future<void> _templates() async {
    await _mic.stop();
    if (!mounted) return;
    final picked = await showGlassSheet<String>(context, builder: (_) => _TemplatesSheet(repo: _repo, uid: _uid));
    if (picked != null && mounted) {
      _text.text = picked;
      setState(() {});
    }
  }

  Future<void> _saveTemplate() async {
    final messenger = ScaffoldMessenger.of(context);
    final raw = _text.text.trim();
    final title = await showGlassDialog<String>(context, builder: (_) => _TemplateNameDialog(initial: _title ?? ''));
    if (title == null || title.isEmpty || !mounted) return;
    try {
      await _repo.saveTemplate(_uid, title, raw.length > 2000 ? raw.substring(0, 2000) : raw);
      showGlassToast(messenger, 'Template saved', icon: Icons.bookmark_added_outlined);
    } catch (_) {
      showGlassToast(messenger, "We couldn't save the template. Try again.", icon: Icons.error_outline);
    }
  }

  /// The AI leaves a number it couldn't read blank (D-080): take it from last time, else leave it for the user.
  WorkoutEntry _fillGaps(WorkoutEntry e) {
    if (!e.isStrength || (e.reps != null && e.weightKg != null)) return e;
    final prev = _last[e.exercise.trim().toLowerCase()]?.where((p) => p.isStrength).firstOrNull;
    return prev == null ? e : e.copyWith(reps: e.reps ?? prev.reps, weightKg: e.weightKg ?? prev.weightKg);
  }

  Future<void> _parse() async {
    if (_parsing) return;
    await _mic.stop();
    final said = _text.text.trim();
    setState(() {
      _parsing = true;
      _parseStep = 0;
      _error = null;
    });
    try {
      final p = await _repo.parse(said);
      if (!mounted) return;
      setState(() => _parseStep = 1);
      await Future<void>.delayed(const Duration(milliseconds: 450)); // let the finished checklist register
      if (!mounted) return;
      final have = _inSession;
      // The library's name, so history, records and the plan see one exercise ("calf raises" → calf raise).
      final parsed = [for (final e in p.entries) _fillGaps(e.copyWith(exercise: findExercise(e.exercise)?.name ?? e.exercise))];
      final blanks = parsed.where((e) => !e.valid).length;
      setState(() {
        // Appended; a describe after picking adds to the session instead of replacing it.
        _entries = [..._entries, ...parsed.where((e) => !have.contains(e.exercise.trim().toLowerCase()))];
        _raw.add(said);
        _text.clear();
        _title ??= p.title;
        _provider = p.provider;
        _model = p.model;
        _parsing = false;
        _mode = _Mode.pick;
      });
      showGlassToast(
        ScaffoldMessenger.of(context),
        blanks == 0 ? 'Added ${p.entries.length} rows. Check the numbers.' : 'Added ${p.entries.length} rows. Fill in the $blanks marked ones.',
        icon: Icons.auto_awesome,
      );
    } on WorkoutError catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _parsing = false;
        });
      }
    }
  }

  // ------------------------------------------------------------------ save / leave

  Future<void> _save() async {
    if (_saving || !_valid) return;
    await _mic.stop();
    if (!mounted) return;
    // Text typed or dictated but not turned into rows yet: offer to add it first (D-078).
    final typed = _text.text.trim();
    if (typed.isNotEmpty) {
      final add = await showGlassChoice(
        context,
        title: 'Add what you described?',
        message: '"${typed.length > 80 ? '${typed.substring(0, 80)}…' : typed}" isn\'t in your session yet.',
        confirmLabel: 'Add it first',
        cancelLabel: 'Save without it',
        icon: Icons.auto_awesome,
      );
      if (add == null || !mounted) return; // dismissed: nothing changes
      if (add) {
        setState(() => _mode = _Mode.describe);
        return _parse(); // rows are added for review; the user saves again
      }
      _text.clear();
    }
    if (_saving) return;
    _saving = true;
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context); // `ref` is unusable once the screen is gone
    setState(() {});
    try {
      // Bests before this workout exist, so it is compared with older ones only. Never blocks saving.
      var prs = <String>[];
      try {
        final before = await _repo.bestsBefore(_uid, _entries, exceptWorkoutId: _id);
        prs = newPrs(fresh: _entries, liftsBefore: before.lifts, runsBefore: before.runs);
      } catch (_) {}
      final raw = _raw.join('\n');
      await _repo.save(
        _uid,
        Workout(
          id: _id,
          performedAt: _at,
          title: _title == null || _title!.length <= 80 ? _title : _title!.substring(0, 80),
          rawText: raw.length > 2000 ? raw.substring(0, 2000) : raw,
          entries: _entries,
        ),
        provider: _provider,
        model: _model,
      );
      container.invalidate(recentWorkoutsProvider);
      _leaving = true;
      if (mounted) context.pop();
      showGlassToast(
        messenger,
        prs.isEmpty ? 'Workout saved' : 'New PR: ${prs.join(', ')}',
        icon: prs.isEmpty ? Icons.check_circle_outline : Icons.emoji_events_outlined,
      );
    } catch (_) {
      _saving = false;
      if (mounted) setState(() => _error = "We couldn't save this workout. Check your connection and try again.");
    }
  }

  Future<void> _leave() async {
    if (_saving) return;
    if (_dirty) {
      final ok = await showGlassConfirm(
        context,
        title: 'Discard this workout?',
        message: "What you've added so far won't be saved.",
        confirmLabel: 'Discard',
        cancelLabel: 'Keep logging',
        icon: Icons.delete_outline,
        danger: true,
      );
      if (!ok || !mounted) return;
    }
    _leaving = true;
    await _mic.stop();
    if (mounted) context.pop();
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final mic = GlassFab(
      icon: Icons.mic_none,
      activeIcon: Icons.stop_rounded,
      tooltip: _listening ? 'Stop dictation' : 'Start dictation',
      active: _listening,
      onPressed: _parsing || _saving ? null : _toggleMic,
    );
    return PopScope(
      canPop: _leaving || (!_dirty && !_saving),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        // The mic floats bottom-right; once there is a save bar it sits inside it, beside Save.
        floatingActionButton: _entries.isEmpty ? mic : null,
        bottomNavigationBar: _SaveBar(entries: _entries, valid: _valid, saving: _saving, onSave: _save, mic: mic),
        body: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.zero,
          children: [
            PhotoHeader(
              asset: 'hero_deadlift',
              height: 220,
              leading: GlassIconButton(icon: Icons.arrow_back, tooltip: 'Back', onPressed: _leave),
              child: Semantics(header: true, child: Text('Log workout', style: text.headlineLarge)),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, _entries.isEmpty ? 104 + bottom : 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GlassSegmentedControl<_Mode>(
                    options: const [GlassOption(_Mode.pick, 'Pick exercises'), GlassOption(_Mode.describe, 'Describe it')],
                    selected: _mode,
                    semanticLabel: 'How to log',
                    look: GlassLook.glossy,
                    onChanged: (m) => setState(() {
                      _mode = m;
                      _error = null;
                    }),
                  ),
                  const SizedBox(height: 20),
                  AnimatedSwitcher(
                    duration: reducedMotion(context) ? Duration.zero : const Duration(milliseconds: 260),
                    switchInCurve: motionCurve,
                    transitionBuilder: (c, a) => FadeTransition(
                      opacity: a,
                      child: SlideTransition(position: Tween(begin: const Offset(0, 0.03), end: Offset.zero).animate(a), child: c),
                    ),
                    layoutBuilder: (cur, prev) => Stack(alignment: Alignment.topCenter, children: [...prev, ?cur]),
                    child: _mode == _Mode.pick
                        ? KeyedSubtree(key: const ValueKey('pick'), child: _pick(text))
                        : KeyedSubtree(key: const ValueKey('describe'), child: _describe(text)),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Semantics(
                      liveRegion: true,
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Icon(Icons.error_outline, color: Q.error, size: 20),
                        const SizedBox(width: 8),
                        Expanded(child: Text(_error!, style: text.bodyMedium?.copyWith(color: Q.error))),
                      ]),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ pick mode

  Widget _pick(TextTheme text) {
    final groups = groupByExercise(_entries);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Reveal(child: _TodayCard(inSession: _inSession, sessionEmpty: _entries.isEmpty, onAdd: _addPlanDay)),
      const SizedBox(height: 24),
      SectionTitle('Your session', trailing: _entries.isEmpty ? null : Text('${groups.length} ${groups.length == 1 ? 'exercise' : 'exercises'}', style: text.bodySmall?.copyWith(color: Q.textSecondary))),
      if (_entries.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Text('Nothing yet. Add exercises below, or tap the mic and say what you did.', style: text.bodyMedium?.copyWith(color: Q.textSecondary)),
        ),
      for (final (i, g) in groups.indexed)
        Padding(
          key: ValueKey(g.$1),
          padding: const EdgeInsets.only(bottom: 12),
          child: Reveal(
            index: i,
            child: _ExerciseCard(
              name: g.$1,
              idx: g.$2,
              entries: _entries,
              last: _last[g.$1],
              onChange: _replace,
              onEdit: _editRow,
              onAddSet: () => _addSet(g.$2),
              onRemoveSet: () => _removeSet(g.$2),
              onRemove: () => _removeExercise(g.$2),
            ),
          ),
        ),
      GlassButton(label: 'Add exercises', icon: Icons.add, onPressed: _openPicker),
      if (_entries.isNotEmpty && !_valid) ...[
        const SizedBox(height: 12),
        Text('Fix the rows marked in red to save.', style: text.bodySmall?.copyWith(color: Q.error)),
      ],
      if (_provider != null) ...[
        const SizedBox(height: 12),
        Text('Check the numbers: the AI can misread a weight or a count.', style: text.bodySmall?.copyWith(color: Q.textSecondary)),
      ],
    ]);
  }

  // ------------------------------------------------------------------ describe mode

  Widget _describe(TextTheme text) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    AnimatedSize(
      duration: reducedMotion(context) ? Duration.zero : const Duration(milliseconds: 220),
      curve: motionCurve,
      child: _listening
          ? Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Semantics(
                liveRegion: true,
                child: GlassCard(
                  highlight: true,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(children: [
                    const Icon(Icons.graphic_eq, color: Q.lavender),
                    const SizedBox(width: 12),
                    Expanded(child: Text("Listening. Pause whenever you like; tap stop when you're done.", style: text.bodyMedium)),
                  ]),
                ),
              ),
            )
          : const SizedBox(width: double.infinity),
    ),
    FocusPulse(
      child: TextField(
        controller: _text,
        enabled: !_parsing,
        minLines: 4,
        maxLines: 8,
        maxLength: 2000,
        onChanged: (_) => setState(() {}),
        keyboardType: TextInputType.multiline,
        textInputAction: TextInputAction.done,
        onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(
          labelText: 'Describe your workout',
          hintText: 'bench 3x8 at 62.5, then ran 5k in 28 min',
          alignLabelWithHint: true,
        ),
      ),
    ),
    const SizedBox(height: 4),
    Wrap(spacing: 8, children: [
      GlassChip(label: 'Templates', icon: Icons.bookmarks_outlined, onTap: _parsing ? null : _templates),
      GlassChip(label: 'Gym', onTap: _parsing ? null : () => _prefill('Gym:')),
      GlassChip(label: 'Run', onTap: _parsing ? null : () => _prefill('Run:')),
      if (_text.text.trim().isNotEmpty)
        GlassChip(label: 'Save as template', icon: Icons.bookmark_add_outlined, onTap: _parsing ? null : _saveTemplate),
    ]),
    const SizedBox(height: 16),
    if (_parsing)
      StepLoader(
        title: 'Reading your workout',
        steps: const ['Working out your sets', 'Ready to check'],
        step: _parseStep,
        phrases: const ['Racking the weights…', 'Counting your reps…', 'Spotting each set…', 'Converting the kilos…', 'Writing it in the log…'],
      )
    else ...[
      // One glossy action per screen: once the save bar shows, Save is the primary.
      if (_entries.isEmpty)
        GlossyButton(label: 'Fill it in for me', onPressed: _text.text.trim().isEmpty ? null : _parse)
      else
        GlassButton(label: 'Fill it in for me', onPressed: _text.text.trim().isEmpty ? null : _parse),
      const SizedBox(height: 10),
      Text(
        'Uses 1 of your daily AI reads. Picking exercises uses none.',
        textAlign: TextAlign.center,
        style: text.bodySmall?.copyWith(color: Q.textSecondary),
      ),
    ],
  ]);
}

// ==================================================================== pieces

/// Today's planned day, a rest day, or an invite to set up a plan.
class _TodayCard extends ConsumerWidget {
  const _TodayCard({required this.inSession, required this.sessionEmpty, required this.onAdd});
  final Set<String> inSession;
  final bool sessionEmpty;
  final ValueChanged<PlanDay> onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final zone = ref.watch(profileProvider).value?.timezone;
    final weekday = zone == null ? DateTime.now().weekday : todayIn(zone).weekday; // worked out on every build
    final plan = ref.watch(planDaysProvider);
    final days = plan.value;
    if (days == null) return plan.hasError ? const SizedBox.shrink() : const Skeleton(height: 216, radius: Q.radius); // same height as the card: no jump
    final today = days.where((d) => d.weekday == weekday).firstOrNull;
    final editPlan = GlassChip(label: days.isEmpty ? 'Set up a plan' : 'Edit plan', icon: Icons.calendar_month_outlined, onTap: () => context.push('/plan'));

    if (today == null) {
      return GradientCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(days.isEmpty ? 'PLAN YOUR WEEK' : 'TODAY · ${weekdayNames[weekday - 1].toUpperCase()}', style: text.labelMedium?.copyWith(color: Q.textTertiary)),
          const SizedBox(height: 6),
          Text(days.isEmpty ? 'Know what to train each day' : 'Rest day', style: text.titleLarge),
          const SizedBox(height: 4),
          Text(
            days.isEmpty ? "Pick a ready-made plan or build your own. Each day's exercises show up here." : 'Recovery counts too. Log anything you did anyway.',
            style: text.bodyMedium?.copyWith(color: Q.textTertiary),
          ),
          const SizedBox(height: 12),
          editPlan,
        ]),
      );
    }
    final missing = today.exercises.where((e) => !inSession.contains(e)).toList();
    return GradientCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('TODAY · ${weekdayNames[weekday - 1].toUpperCase()}', style: text.labelMedium?.copyWith(color: Q.textTertiary))),
          editPlan,
        ]),
        Text(today.title, style: text.headlineSmall),
        const SizedBox(height: 6),
        Text(today.exercises.map(displayName).join(' · '), style: text.bodyMedium?.copyWith(color: Q.textTertiary)),
        const SizedBox(height: 16),
        if (missing.isEmpty)
          Row(children: [
            const Icon(Icons.check_circle, color: Q.lavender, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text("All of today's exercises are in your session", style: text.bodyMedium)),
          ])
        else if (sessionEmpty)
          GlossyButton(label: 'Start ${today.title}', onPressed: () => onAdd(today))
        else
          GlassButton(label: 'Add the other ${missing.length}', icon: Icons.playlist_add, onPressed: () => onAdd(today)),
      ]),
    );
  }
}

/// One exercise in the session: its sets with steppers, "last time", add set, remove.
class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard({
    required this.name,
    required this.idx,
    required this.entries,
    required this.last,
    required this.onChange,
    required this.onEdit,
    required this.onAddSet,
    required this.onRemoveSet,
    required this.onRemove,
  });
  final String name;
  final List<int> idx;
  final List<WorkoutEntry> entries;
  final List<WorkoutEntry>? last;
  final void Function(int, WorkoutEntry) onChange;
  final ValueChanged<int> onEdit;
  final VoidCallback onAddSet, onRemoveSet, onRemove;

  String? get _lastLine {
    final l = last;
    if (l == null || l.isEmpty) return null;
    final s = l.map((e) => e.summary).toList();
    if (s.toSet().length == 1) return l.first.isStrength ? '${s.length} × ${s.first}' : s.first;
    return s.take(4).join(', ') + (s.length > 4 ? '…' : '');
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final strength = entries[idx.first].isStrength;
    final title = displayName(name);
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 8, 4, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          ExerciseIcon(name, cardio: !strength, color: Q.lavender),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: text.titleMedium),
              if (_lastLine case final l?)
                Text('Last time: $l', style: text.bodySmall?.copyWith(color: Q.textSecondary)),
            ]),
          ),
          GlassIconButton(icon: Icons.close, size: 36, tooltip: 'Remove $title', onPressed: onRemove),
        ]),
        const SizedBox(height: 6),
        for (final (n, i) in idx.indexed)
          strength
              ? _SetRow(number: n + 1, entry: entries[i], onChange: (e) => onChange(i, e), onEdit: () => onEdit(i))
              : _CardioRow(number: n + 1, entry: entries[i], onEdit: () => onEdit(i)),
        Wrap(spacing: 8, children: [
          GlassChip(label: strength ? 'Add set' : 'Add another', icon: Icons.add, onTap: onAddSet),
          // One row left: the card's × removes the exercise instead.
          if (idx.length > 1)
            GlassChip(
              label: strength ? 'Remove set' : 'Remove last',
              icon: Icons.remove,
              semanticLabel: strength ? 'Remove set ${idx.length} of $title' : 'Remove the last $title entry',
              onTap: onRemoveSet,
            ),
        ]),
      ]),
    );
  }
}

class _SetBadge extends StatelessWidget {
  const _SetBadge(this.n, {this.bad = false});
  final int n;
  final bool bad;

  @override
  Widget build(BuildContext context) => Container(
    width: 28,
    height: 28,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: (bad ? Q.error : Q.lavender).withValues(alpha: 0.16),
    ),
    child: bad
        ? const Icon(Icons.priority_high, size: 16, color: Q.error)
        : Text('$n', style: Theme.of(context).textTheme.labelLarge?.copyWith(color: Q.lavender)),
  );
}

/// "1  [–] 8 reps [+]  [–] 60 kg [+]". Tapping a number opens the row editor to type it.
class _SetRow extends StatelessWidget {
  const _SetRow({required this.number, required this.entry, required this.onChange, required this.onEdit});
  final int number;
  final WorkoutEntry entry;
  final ValueChanged<WorkoutEntry> onChange;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final reps = entry.reps ?? 0, kg = entry.weightKg ?? 0;
    return Row(children: [
      _SetBadge(number, bad: !entry.valid),
      const SizedBox(width: 4),
      Expanded(
        child: _Stepper(
          value: entry.reps == null ? '—' : '$reps', // blank: the AI couldn't read it (D-080)
          unit: 'reps',
          what: 'reps, set $number',
          onMinus: reps > 1 ? () => onChange(entry.copyWith(reps: reps - 1)) : null,
          onPlus: reps < 1000 ? () => onChange(entry.copyWith(reps: reps + 1)) : null,
          onTap: onEdit,
        ),
      ),
      Expanded(
        child: _Stepper(
          value: entry.weightKg == null ? '—' : kg == 0 ? 'BW' : _num(kg),
          unit: entry.weightKg != null && kg == 0 ? 'body' : 'kg',
          what: 'weight, set $number',
          onMinus: entry.weightKg == null ? () => onChange(entry.copyWith(weightKg: 0)) : kg > 0 ? () => onChange(entry.copyWith(weightKg: (kg - 2.5).clamp(0, 1000).toDouble())) : null,
          onPlus: kg < 1000 ? () => onChange(entry.copyWith(weightKg: (kg + 2.5).clamp(0, 1000).toDouble())) : null,
          onTap: onEdit,
        ),
      ),
    ]);
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.value, required this.unit, required this.what, required this.onMinus, required this.onPlus, required this.onTap});
  final String value, unit, what;
  final VoidCallback? onMinus, onPlus;
  final VoidCallback onTap;

  Widget _btn(IconData icon, String tip, VoidCallback? f) => GlassIconButton(
    icon: icon,
    size: 36,
    tooltip: tip,
    onPressed: f == null
        ? null
        : () {
            HapticFeedback.selectionClick();
            f();
          },
  );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(children: [
      _btn(Icons.remove, 'Decrease $what', onMinus),
      Expanded(
        child: Semantics(
          button: true,
          liveRegion: true,
          label: value == '—' ? 'Not set, $what. Tap to type.' : '$value $unit, $what. Tap to type.',
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                AnimatedSwitcher(
                  duration: reducedMotion(context) ? Duration.zero : const Duration(milliseconds: 160),
                  transitionBuilder: (c, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: 0.85, end: 1.0).animate(a), child: c)),
                  child: Text(value, key: ValueKey(value), style: text.titleMedium?.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                ),
                Text(unit, style: text.labelSmall?.copyWith(color: Q.textSecondary)),
              ]),
            ),
          ),
        ),
      ),
      _btn(Icons.add, 'Increase $what', onPlus),
    ]);
  }
}

class _CardioRow extends StatelessWidget {
  const _CardioRow({required this.number, required this.entry, required this.onEdit});
  final int number;
  final WorkoutEntry entry;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final bad = !entry.valid;
    final label = bad ? 'Add a distance or a time' : entry.summary;
    return Semantics(
      button: true,
      label: '${bad ? 'Needs a fix: ' : ''}$label. Tap to edit.',
      excludeSemantics: true,
      child: InkWell(
        onTap: onEdit,
        borderRadius: BorderRadius.circular(Q.radiusSmall),
        child: SizedBox(
          height: 52,
          child: Row(children: [
            _SetBadge(number, bad: bad),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: text.bodyLarge?.copyWith(color: bad ? Q.error : Q.text))),
            const Padding(padding: EdgeInsets.only(right: 12), child: Icon(Icons.edit_outlined, size: 20, color: Q.textSecondary)),
          ]),
        ),
      ),
    );
  }
}

/// Pinned at the bottom once the session has something in it.
class _SaveBar extends StatelessWidget {
  const _SaveBar({required this.entries, required this.valid, required this.saving, required this.onSave, required this.mic});
  final List<WorkoutEntry> entries;
  final bool valid, saving;
  final VoidCallback onSave;
  final Widget mic;

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: reducedMotion(context) ? Duration.zero : const Duration(milliseconds: 260),
      curve: motionCurve,
      child: entries.isEmpty
          ? const SizedBox(width: double.infinity)
          : GlassPanel(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 16, 12),
                  child: Row(children: [
                    Expanded(child: GlossyButton(label: 'Save workout', busyLabel: 'Saving workout', busy: saving, onPressed: valid ? onSave : null)),
                    const SizedBox(width: 12),
                    mic,
                  ]),
                ),
              ),
            ),
    );
  }
}

/// Edit one set (strength) or effort (cardio). Returns a WorkoutEntry, or 'delete'.
class _EntrySheet extends StatefulWidget {
  const _EntrySheet({required this.entry});
  final WorkoutEntry entry;

  @override
  State<_EntrySheet> createState() => _EntrySheetState();
}

class _EntrySheetState extends State<_EntrySheet> {
  late final bool _strength = widget.entry.isStrength;
  late final _reps = TextEditingController(text: widget.entry.reps?.toString() ?? '');
  late final _kg = TextEditingController(text: widget.entry.weightKg == null ? '' : _num(widget.entry.weightKg!));
  late final _km = TextEditingController(text: widget.entry.distanceKm == null ? '' : _num(widget.entry.distanceKm!));
  late final _min = TextEditingController(text: widget.entry.durationS == null ? '' : _num(widget.entry.durationS! / 60));

  double? _d(TextEditingController c) => double.tryParse(c.text.trim().replaceAll(',', '.'));

  WorkoutEntry get _built => _strength
      ? WorkoutEntry(
          kind: 'strength',
          exercise: widget.entry.exercise,
          reps: int.tryParse(_reps.text.trim()),
          weightKg: _d(_kg) ?? (_kg.text.trim().isEmpty ? 0 : null),
        )
      : WorkoutEntry(
          kind: 'cardio',
          exercise: widget.entry.exercise,
          distanceKm: _d(_km),
          durationS: _d(_min) == null ? null : (_d(_min)! * 60).round(),
        );

  @override
  void dispose() {
    for (final c in [_reps, _kg, _km, _min]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _field(TextEditingController c, String label, {bool whole = false, bool first = false, String? helper}) => Expanded(
    child: TextField(
      controller: c,
      autofocus: first,
      onChanged: (_) => setState(() {}),
      keyboardType: TextInputType.numberWithOptions(decimal: !whole),
      textInputAction: TextInputAction.done,
      decoration: InputDecoration(labelText: label, helperText: helper),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(displayName(widget.entry.exercise), style: text.titleLarge),
        const SizedBox(height: 16),
        Row(children: _strength
            ? [_field(_reps, 'Reps', whole: true, first: true, helper: ' '), const SizedBox(width: 12), _field(_kg, 'Weight kg', helper: '0 = bodyweight')]
            : [_field(_km, 'Distance km', first: true), const SizedBox(width: 12), _field(_min, 'Minutes')]),
        if (!_built.valid)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                _strength ? 'Reps must be 1 or more, weight 0 to 1000 kg.' : 'Enter a distance, a time, or both.',
                style: text.bodySmall?.copyWith(color: Q.error),
              ),
            ),
          ),
        const SizedBox(height: 20),
        Row(children: [
          Expanded(child: GlassButton(label: 'Delete', danger: true, onPressed: () => Navigator.pop(context, 'delete'))),
          const SizedBox(width: 12),
          Expanded(child: GlossyButton(label: 'Done', onPressed: _built.valid ? () => Navigator.pop(context, _built) : null)),
        ]),
      ]),
    );
  }
}

class _TemplatesSheet extends StatefulWidget {
  const _TemplatesSheet({required this.repo, required this.uid});
  final WorkoutRepository repo;
  final String uid;

  @override
  State<_TemplatesSheet> createState() => _TemplatesSheetState();
}

class _TemplatesSheetState extends State<_TemplatesSheet> {
  late Future<List<WorkoutTemplate>> _f = widget.repo.templates(widget.uid);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: FutureBuilder<List<WorkoutTemplate>>(
        future: _f,
        builder: (_, snap) {
          if (snap.hasError) return Text("We couldn't load your templates.", style: text.bodyMedium?.copyWith(color: Q.error));
          if (!snap.hasData) return const SkeletonList(count: 2, label: 'Loading templates');
          final list = snap.data!;
          if (list.isEmpty) {
            return const EmptyNote(
              icon: Icons.bookmark_border,
              title: 'No templates yet',
              body: 'Describe a workout you repeat, then tap "Save as template".',
            );
          }
          return ListView(shrinkWrap: true, children: [
            Text('Templates', style: text.titleLarge),
            const SizedBox(height: 12),
            for (final (i, t) in list.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Reveal(
                  index: i,
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(Q.radius),
                      onTap: () => Navigator.pop(context, t.rawText),
                      child: GlassCard(
                        padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
                        child: Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(t.title, style: text.titleMedium),
                              Text(t.rawText, maxLines: 2, overflow: TextOverflow.ellipsis, style: text.bodySmall?.copyWith(color: Q.textSecondary)),
                            ]),
                          ),
                          GlassIconButton(
                            icon: Icons.delete_outline,
                            size: 36,
                            danger: true,
                            tooltip: 'Delete template ${t.title}',
                            onPressed: () async {
                              try {
                                await widget.repo.deleteTemplate(t.id);
                              } catch (_) {
                                return;
                              }
                              if (mounted) setState(() => _f = widget.repo.templates(widget.uid));
                            },
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
          ]);
        },
      ),
    );
  }
}

class _TemplateNameDialog extends StatefulWidget {
  const _TemplateNameDialog({required this.initial});
  final String initial;

  @override
  State<_TemplateNameDialog> createState() => _TemplateNameDialogState();
}

class _TemplateNameDialogState extends State<_TemplateNameDialog> {
  late final _name = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _name.dispose(); // owned here, so it outlives the dialog's closing animation
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Semantics(header: true, child: Text('Save as template', style: Theme.of(context).textTheme.titleLarge)),
    const SizedBox(height: 16),
    TextField(
      controller: _name,
      maxLength: 60,
      autofocus: true,
      onChanged: (_) => setState(() {}),
      textInputAction: TextInputAction.done,
      onSubmitted: (v) => Navigator.pop(context, v.trim()),
      decoration: const InputDecoration(labelText: 'Template name'),
    ),
    const SizedBox(height: 12),
    GlossyButton(label: 'Save template', onPressed: _name.text.trim().isEmpty ? null : () => Navigator.pop(context, _name.text.trim())),
    const SizedBox(height: 10),
    GlassButton(label: 'Cancel', onPressed: () => Navigator.pop(context)),
  ]);
}
