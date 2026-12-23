import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:health/health.dart' show HealthDataType;

import '../../../core/theme/tokens.dart';
import '../../../core/time.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/glass_kit.dart';
import '../../../core/widgets/loaders.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/data/auth_repository.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/domain/targets.dart';
import '../../workout/data/workout_repository.dart';
import '../../workout/domain/workout.dart';
import '../../workout/presentation/exercise_icon.dart';
import '../data/body_repository.dart';
import '../data/health_sync.dart';
import '../domain/body.dart';

/// Water, last night's sleep, weight and Health Connect activity (Phase 5, DESIGN "Body").
class BodyScreen extends ConsumerStatefulWidget {
  const BodyScreen({super.key});

  @override
  ConsumerState<BodyScreen> createState() => _BodyScreenState();
}

enum _Save { idle, saving, saved, failed }

class _BodyScreenState extends ConsumerState<BodyScreen> {
  // Sleep: wall-clock times in the profile zone.
  (int, int)? _bed, _wake;
  int? _rested;
  bool _sleepTouched = false; // the user edited: a late Health Connect prefill must not overwrite
  // Weight.
  double? _kg;
  bool _kgTouched = false;
  // Water typed in but not confirmed by the server yet (D-093 rule 10: the bar moves at once).
  int _pendingMl = 0;

  // Sleep and weight save on their own (D-097): 2 s after the last change, or at once when the
  // app is hidden or the screen closes. One write at a time; an unchanged value is not written.
  static const _settle = Duration(seconds: 2);
  Timer? _sleepTimer, _kgTimer;
  Future<void> _sleepWrites = Future.value(), _kgWrites = Future.value();
  (int, int, int, int, int?)? _savedSleep; // last night as stored
  double? _savedKg; // weight this screen stored; a same-value re-weigh still saves once
  _Save _sleepState = _Save.idle, _kgState = _Save.idle;
  late final AppLifecycleListener _life;
  // Captured at the first edit, so a save that runs after the screen closes needs no ref.
  BodyRepository? _repo;
  ProfileRepository? _profiles;
  String _me = '';
  String? _zone;

  String get _uid => ref.read(authSessionProvider).value?.user.id ?? '';

  @override
  void initState() {
    super.initState();
    _zone = ref.read(profileProvider).value?.timezone;
    _life = AppLifecycleListener(onHide: _flushNow);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadForms());
  }

  @override
  void dispose() {
    _life.dispose();
    _flushNow();
    super.dispose();
  }

  /// Writes any edit still waiting for its timer.
  void _flushNow() {
    if (_sleepTimer?.isActive ?? false) _saveSleep();
    if (_kgTimer?.isActive ?? false) _saveKg();
  }

  (int, int, int, int, int?)? _sleepKey() =>
      _bed == null || _wake == null ? null : (_bed!.$1, _bed!.$2, _wake!.$1, _wake!.$2, _rested);

  /// Call inside setState after any sleep edit.
  void _capture() {
    _repo ??= ref.read(bodyRepositoryProvider);
    _profiles ??= ref.read(profileRepositoryProvider);
    if (_me.isEmpty) _me = _uid;
  }

  void _sleepChanged() {
    _capture();
    _sleepState = _Save.idle;
    _sleepTimer?.cancel();
    _sleepTimer = Timer(_settle, _saveSleep);
  }

  void _kgChanged() {
    _capture();
    _kgState = _Save.idle;
    _kgTimer?.cancel();
    _kgTimer = Timer(_settle, _saveKg);
  }

  Future<void> _saveSleep() {
    _sleepTimer?.cancel();
    return _sleepWrites = _sleepWrites.then((_) => _writeSleep());
  }

  Future<void> _saveKg() {
    _kgTimer?.cancel();
    return _kgWrites = _kgWrites.then((_) => _writeKg());
  }

  Future<void> _writeSleep() async {
    final night = _night().$1, key = _sleepKey(); // read now: the newest edit wins
    if (night == null || key == _savedSleep) return;
    if (mounted) setState(() => _sleepState = _Save.saving);
    try {
      await _repo!.saveSleep(_me, night);
      _savedSleep = key;
      if (!mounted) return;
      setState(() => _sleepState = _Save.saved);
      ref.invalidate(lastNightProvider);
    } catch (_) {
      if (mounted) setState(() => _sleepState = _Save.failed);
    }
  }

  Future<void> _writeKg() async {
    final kg = _kg;
    if (!_kgTouched || kg == null || kg == _savedKg) return;
    if (mounted) setState(() => _kgState = _Save.saving);
    try {
      await _profiles!.addWeight(_me, kg);
      _savedKg = kg;
      if (!mounted) return;
      setState(() => _kgState = _Save.saved);
      ref
        ..invalidate(latestWeightProvider)
        ..invalidate(weightTrendProvider);
    } catch (_) {
      if (mounted) setState(() => _kgState = _Save.failed);
    }
  }

  /// Fills the forms from the saved night and latest weight, or from Health Connect (D-091).
  Future<void> _loadForms() async {
    final zone = _zone;
    if (zone == null) return;
    final saved = await ref.read(lastNightProvider.future).catchError((_) => null);
    final kg = await ref.read(latestWeightProvider.future).catchError((_) => null);
    if (!mounted) return;
    setState(() {
      _kg ??= kg;
      if (saved != null && !_sleepTouched) {
        _bed = localClockOf(zone, saved.bedAt);
        _wake = localClockOf(zone, saved.wakeAt);
        _rested = saved.rested;
        _savedSleep = _sleepKey(); // already stored: nothing to write
      }
    });
    if (saved != null) return;
    try {
      final night = await ref.read(healthServiceProvider).lastNight(_uid, zone);
      if (night == null || !mounted || _sleepTouched) return;
      setState(() {
        _bed = localClockOf(zone, night.start);
        _wake = localClockOf(zone, night.end);
        _sleepChanged(); // Health Connect's night is saved like steps (D-097)
      });
    } catch (_) {} // no prefill is fine
  }

  Future<void> _refresh() async {
    final zone = _zone;
    if (zone != null) {
      try {
        await ref.read(healthServiceProvider).sync(_uid, zone, ref.read(bodyRepositoryProvider));
      } catch (_) {
        if (mounted) showGlassToast(ScaffoldMessenger.of(context), "Couldn't read Health Connect. Try again.", icon: Icons.error_outline);
      }
    }
    ref
      ..invalidate(healthStateProvider)
      ..invalidate(healthSessionsProvider)
      ..invalidate(todayActivityProvider)
      ..invalidate(todayWaterProvider)
      ..invalidate(lastNightProvider)
      ..invalidate(weightTrendProvider);
    await _loadForms();
  }

  // ------------------------------------------------------------------ water (D-087)

  Future<void> _addWater(int ml) async {
    HapticFeedback.selectionClick();
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(bodyRepositoryProvider);
    setState(() => _pendingMl += ml);
    try {
      final id = await repo.addWater(_uid, ml);
      // Toast as soon as the row is saved; the list reload behind it can take a second or two.
      showGlassToast(messenger, '+$ml ml water', icon: Icons.water_drop_outlined, action: 'Undo', onAction: () async {
        try {
          await repo.deleteWater(id);
          ref.invalidate(todayWaterProvider);
        } catch (_) {
          showGlassToast(messenger, "Couldn't undo. Try again.", icon: Icons.error_outline);
        }
      });
    } catch (_) {
      if (mounted) setState(() => _pendingMl -= ml);
      showGlassToast(messenger, "Couldn't save water. Check your connection.", icon: Icons.error_outline);
      return;
    }
    try {
      final _ = await ref.refresh(todayWaterProvider.future);
    } catch (_) {
      // Saved already; the card shows its own retry line if the reload failed.
    }
    if (mounted) setState(() => _pendingMl -= ml);
  }

  Future<void> _customWater() async {
    final ml = await showGlassSheet<double>(
      context,
      builder: (_) => const _NumberSheet(title: 'Add water', unit: 'ml', min: 50, max: 2000, decimals: false),
    );
    if (ml != null) await _addWater(ml.round());
  }

  // ------------------------------------------------------------------ sleep and weight (D-097)

  (SleepNight?, String?) _night() {
    final zone = _zone;
    if (zone == null || _bed == null || _wake == null) return (null, null);
    return buildNight(zone: zone, day: todayIn(zone), bed: _bed!, wake: _wake!, rested: _rested);
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final bottomInset = Q.navClearance + MediaQuery.paddingOf(context).bottom;
    _zone = ref.watch(profileProvider).value?.timezone;
    return RefreshIndicator(
      color: Q.lavender,
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 12, 20, bottomInset),
        children: staggered(once: 'body', [
          Semantics(header: true, child: Text('Body', style: text.headlineMedium)),
          const SizedBox(height: 4),
          Text('Water, sleep and weight in one place', style: text.bodyLarge?.copyWith(color: Q.textSecondary)),
          const SizedBox(height: 16),
          _waterCard(text),
          const SizedBox(height: 16),
          _sleepCard(text),
          const SizedBox(height: 16),
          _weightCard(text),
          const SizedBox(height: 16),
          _ActivityCard(uid: _uid),
        ]),
      ),
    );
  }

  Widget _waterCard(TextTheme text) {
    final target = ref.watch(targetsProvider)?.waterMl;
    final water = ref.watch(todayWaterProvider);
    final ml = (water.value ?? []).fold<int>(0, (a, e) => a + e.ml) + _pendingMl;
    return GradientCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Water', style: text.titleMedium?.copyWith(color: Q.textTertiary)),
        const SizedBox(height: 4),
        if (water.isLoading && !water.hasValue)
          const Skeleton(width: 140, height: 32)
        else
          Semantics(
            liveRegion: true,
            label: '${litres(ml)} of ${target == null ? 'no target' : litres(target)} water today',
            excludeSemantics: true,
            child: Text('${litres(ml)} / ${target == null ? '—' : litres(target)}', style: text.headlineMedium),
          ),
        if (water.hasError) ...[
          const SizedBox(height: 6),
          _RetryLine(message: "Couldn't load water.", onRetry: () => ref.invalidate(todayWaterProvider)),
        ],
        const SizedBox(height: 14),
        SegmentBar(total: 12, filled: waterSegments(ml, target), height: 14, gap: 3),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: GlassButton(label: '+250 ml', onPressed: () => _addWater(250))),
          const SizedBox(width: 10),
          Expanded(child: GlassButton(label: '+500 ml', onPressed: () => _addWater(500))),
          const SizedBox(width: 10),
          Expanded(child: GlassButton(label: 'Custom', onPressed: _customWater)),
        ]),
      ]),
    );
  }

  Widget _sleepCard(TextTheme text) {
    final (night, err) = _night();
    final connected = ref.watch(healthStateProvider).value?.status == HcStatus.connected;
    final length = night?.length;
    final saved = ref.watch(lastNightProvider);
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text("Last night's sleep", style: text.titleMedium)),
          AnimatedSwitcher(
            duration: reducedMotion(context) ? Duration.zero : const Duration(milliseconds: 220),
            transitionBuilder: blurSwitch,
            child: Text(
              length == null ? '—' : '${length.inHours}h ${length.inMinutes % 60}m',
              key: ValueKey(length),
              style: text.headlineSmall,
            ),
          ),
        ]),
        if (saved.hasError) ...[
          const SizedBox(height: 6),
          _RetryLine(message: "Couldn't load last night.", onRetry: () {
            ref.invalidate(lastNightProvider);
            _loadForms();
          }),
        ],
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: _TimeField(label: 'Bed', value: _bed, onPick: (t) => setState(() {
            _bed = t;
            _sleepTouched = true;
            _sleepChanged();
          }))),
          const SizedBox(width: 10),
          Expanded(child: _TimeField(label: 'Woke', value: _wake, onPick: (t) => setState(() {
            _wake = t;
            _sleepTouched = true;
            _sleepChanged();
          }))),
        ]),
        if (err != null) ...[
          const SizedBox(height: 8),
          Semantics(liveRegion: true, child: Text(err, style: text.bodyMedium?.copyWith(color: Q.error))),
        ],
        const SizedBox(height: 16),
        Text('How rested?', style: text.bodyLarge?.copyWith(color: Q.textSecondary)),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (var n = 1; n <= 5; n++)
            _RestedDot(n: n, selected: _rested == n, onTap: () => setState(() {
              _rested = _rested == n ? null : n;
              _sleepTouched = true;
              _sleepChanged();
            })),
        ]),
        const SizedBox(height: 6),
        ExcludeSemantics(
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('Tired', style: text.bodySmall?.copyWith(color: Q.textSecondary)),
            Text('Fully rested', style: text.bodySmall?.copyWith(color: Q.textSecondary)),
          ]),
        ),
        if (connected) ...[
          const SizedBox(height: 12),
          Text('Filled in from Health Connect when available.', style: text.bodySmall?.copyWith(color: Q.textSecondary)),
        ],
        _SaveNote(state: _sleepState, onRetry: _saveSleep),
      ]),
    );
  }

  Widget _weightCard(TextTheme text) {
    final bars = ref.watch(weightTrendProvider);
    final change = bars.hasValue ? weightChange(bars.value!) : null;
    String fmt(double v) => v.toStringAsFixed(1);
    void set(double v) => setState(() {
          _kg = (v.clamp(30, 300) * 10).round() / 10;
          _kgTouched = true;
          _kgChanged();
        });
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Weight', style: text.titleMedium),
        const SizedBox(height: 12),
        Text('Today (kg)', style: text.bodyLarge?.copyWith(color: Q.textSecondary)),
        const SizedBox(height: 4),
        GlassStepper(
          value: _kg == null ? '—' : fmt(_kg!),
          unit: 'kg',
          what: 'weight today',
          onMinus: _kg == null ? null : () => set(_kg! - 0.1),
          onPlus: _kg == null ? null : () => set(_kg! + 0.1),
          onTap: () async {
            final v = await showGlassSheet<double>(
              context,
              builder: (_) => _NumberSheet(title: 'Weight today', unit: 'kg', min: 30, max: 300, decimals: true, initial: _kg),
            );
            if (v != null) set(v);
          },
        ),
        const SizedBox(height: 16),
        if (bars.isLoading && !bars.hasValue)
          const Skeleton(height: 56)
        else if (bars.hasError)
          _RetryLine(message: "Couldn't load your weight trend.", onRetry: () => ref.invalidate(weightTrendProvider))
        else ...[
          _WeightBars(bars: bars.value!),
          const SizedBox(height: 8),
          Text(
            change == null
                ? 'Log a few weeks to see your trend.'
                : 'Last 6 weeks: ${change > 0 ? '+' : change < 0 ? '−' : ''}${fmt(change.abs())} kg',
            style: text.bodyMedium?.copyWith(color: Q.textSecondary),
          ),
        ],
        _SaveNote(state: _kgState, onRetry: _saveKg),
      ]),
    );
  }
}

/// Quiet autosave status under a card (D-097): nothing, "Saving…", "Saved" or an error with Retry.
class _SaveNote extends StatelessWidget {
  const _SaveNote({required this.state, required this.onRetry});
  final _Save state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final Widget child = switch (state) {
      _Save.idle => const SizedBox.shrink(key: ValueKey('idle')),
      _Save.saving => Text('Saving…', key: const ValueKey('saving'), style: text.bodySmall?.copyWith(color: Q.textSecondary)),
      _Save.saved => Row(key: const ValueKey('saved'), children: [
          const Icon(Icons.check_rounded, size: 16, color: Q.lavender),
          const SizedBox(width: 4),
          Text('Saved', style: text.bodySmall?.copyWith(color: Q.lavender)),
        ]),
      _Save.failed => _RetryLine(key: const ValueKey('failed'), message: "Couldn't save. Check your connection.", onRetry: onRetry),
    };
    return AnimatedSize(
      duration: reducedMotion(context) ? Duration.zero : const Duration(milliseconds: 200),
      alignment: Alignment.topLeft,
      child: Padding(
        padding: EdgeInsets.only(top: state == _Save.idle ? 0 : 10),
        child: AnimatedSwitcher(
          duration: reducedMotion(context) ? Duration.zero : const Duration(milliseconds: 200),
          transitionBuilder: blurSwitch,
          layoutBuilder: (current, previous) => Stack(alignment: Alignment.centerLeft, children: [...previous, ?current]),
          child: child,
        ),
      ),
    );
  }
}

class _RetryLine extends StatelessWidget {
  const _RetryLine({super.key, required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: Semantics(liveRegion: true, child: Text(message, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Q.error)))),
        GlassChip(label: 'Retry', icon: Icons.refresh, onTap: onRetry),
      ]);
}

class _TimeField extends StatelessWidget {
  const _TimeField({required this.label, required this.value, required this.onPick});
  final String label;
  final (int, int)? value;
  final ValueChanged<(int, int)> onPick;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final shown = value == null ? 'Set' : _clock(value!);
    return Semantics(
      button: true,
      label: '$label time, ${value == null ? 'not set' : shown}. Tap to change.',
      excludeSemantics: true,
      child: PressScale(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () async {
            final t = await showGlassSheet<(int, int)>(context, builder: (_) => _TimeSheet(title: '$label time', initial: value ?? (label == 'Bed' ? (23, 0) : (7, 0))));
            if (t != null && t != value) onPick(t); // Done on an unchanged time is not an edit
          },
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: Q.white6,
              borderRadius: BorderRadius.circular(Q.radiusSmall),
              border: Border.all(color: Q.white12),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(label, style: text.labelMedium?.copyWith(color: Q.textSecondary)),
              Text(shown, style: text.titleMedium),
            ]),
          ),
        ),
      ),
    );
  }
}

String _clock((int, int) t) {
  final h = t.$1 % 12 == 0 ? 12 : t.$1 % 12;
  return '$h:${t.$2.toString().padLeft(2, '0')} ${t.$1 < 12 ? 'am' : 'pm'}';
}

/// Hour and minute steppers in a glass sheet (5-minute steps; both wrap around).
class _TimeSheet extends StatefulWidget {
  const _TimeSheet({required this.title, required this.initial});
  final String title;
  final (int, int) initial;

  @override
  State<_TimeSheet> createState() => _TimeSheetState();
}

class _TimeSheetState extends State<_TimeSheet> {
  late int _h = widget.initial.$1, _m = widget.initial.$2 - widget.initial.$2 % 5;

  /// One tap to any value (Fitts/Hick): a 4-column grid instead of many stepper taps.
  Future<void> _pick(String title, List<(int, String)> options, int current, void Function(int) apply) async {
    final v = await showGlassSheet<int>(
      context,
      builder: (c) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: Theme.of(c).textTheme.titleLarge),
          const SizedBox(height: 16),
          GridView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            // Fixed 48 dp rows: the chip's full touch target (40 + padding).
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, mainAxisExtent: 48, mainAxisSpacing: 4, crossAxisSpacing: 8),
            children: [
              for (final (value, label) in options)
                GlassChip(label: label, selected: value == current, onTap: () => Navigator.pop(c, value)),
            ],
          ),
        ]),
      ),
    );
    if (v != null && mounted) setState(() => apply(v));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final h12 = _h % 12 == 0 ? 12 : _h % 12;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(widget.title, style: text.titleLarge),
        const SizedBox(height: 16),
        GlassStepper(
          value: '$h12 ${_h < 12 ? 'am' : 'pm'}', unit: 'hour', what: 'hour',
          onMinus: () => setState(() => _h = (_h + 23) % 24), onPlus: () => setState(() => _h = (_h + 1) % 24),
          onTap: () => _pick('Hour', [for (var h = 0; h < 24; h++) (h, '${h % 12 == 0 ? 12 : h % 12} ${h < 12 ? 'am' : 'pm'}')], _h, (v) => _h = v),
        ),
        const SizedBox(height: 10),
        GlassStepper(
          value: _m.toString().padLeft(2, '0'), unit: 'minutes', what: 'minutes',
          onMinus: () => setState(() => _m = (_m + 55) % 60), onPlus: () => setState(() => _m = (_m + 5) % 60),
          onTap: () => _pick('Minutes', [for (var m = 0; m < 60; m += 5) (m, m.toString().padLeft(2, '0'))], _m, (v) => _m = v),
        ),
        const SizedBox(height: 20),
        GlossyButton(label: 'Done', onPressed: () => Navigator.pop(context, (_h, _m))),
      ]),
    );
  }
}

/// One number typed in a glass sheet, checked against [min]..[max].
class _NumberSheet extends StatefulWidget {
  const _NumberSheet({required this.title, required this.unit, required this.min, required this.max, required this.decimals, this.initial});
  final String title, unit;
  final double min, max;
  final bool decimals;
  final double? initial;

  @override
  State<_NumberSheet> createState() => _NumberSheetState();
}

class _NumberSheetState extends State<_NumberSheet> {
  late final _c = TextEditingController(text: widget.initial == null ? '' : widget.initial!.toStringAsFixed(widget.decimals ? 1 : 0));

  double? get _value {
    final v = double.tryParse(_c.text.trim().replaceAll(',', '.'));
    return v == null || v < widget.min || v > widget.max ? null : v;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    String n(double v) => v.toStringAsFixed(0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(widget.title, style: text.titleLarge),
        const SizedBox(height: 16),
        TextField(
          controller: _c,
          autofocus: true,
          keyboardType: TextInputType.numberWithOptions(decimal: widget.decimals),
          decoration: InputDecoration(suffixText: widget.unit, helperText: '${n(widget.min)}-${n(widget.max)} ${widget.unit}'),
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) {
            if (_value != null) Navigator.pop(context, _value);
          },
        ),
        const SizedBox(height: 20),
        GlossyButton(label: 'Done', onPressed: _value == null ? null : () => Navigator.pop(context, _value)),
      ]),
    );
  }
}

class _RestedDot extends StatelessWidget {
  const _RestedDot({required this.n, required this.selected, required this.onTap});
  final int n;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: 'Rested $n of 5${n == 1 ? ', tired' : n == 5 ? ', fully rested' : ''}',
        excludeSemantics: true,
        child: PressScale(
          child: GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            child: AnimatedContainer(
              duration: reducedMotion(context) ? Duration.zero : const Duration(milliseconds: 180),
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? Q.lavender : Q.white8,
              ),
              child: AnimatedSwitcher(
                duration: reducedMotion(context) ? Duration.zero : const Duration(milliseconds: 180),
                transitionBuilder: blurSwitch,
                child: Text(
                  '$n',
                  key: ValueKey(selected),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(color: selected ? Q.bg : Q.textSecondary),
                ),
              ),
            ),
          ),
        ),
      );
}

class _WeightBars extends StatelessWidget {
  const _WeightBars({required this.bars});
  final List<double?> bars;

  @override
  Widget build(BuildContext context) {
    final vals = bars.whereType<double>();
    final lo = vals.isEmpty ? 0.0 : vals.reduce((a, b) => a < b ? a : b);
    final hi = vals.isEmpty ? 0.0 : vals.reduce((a, b) => a > b ? a : b);
    // At least a 4 kg span, centred on the data: 0.3 kg must look like 0.3 kg, not a jump.
    final span = hi - lo > 4 ? hi - lo : 4.0, base = (lo + hi) / 2 - span / 2;
    double h(double v) => 10 + 38 * (v - base) / span;
    return Semantics(
      label: 'Weekly weight, oldest first: ${bars.map((b) => b == null ? 'no entry' : '${b.toStringAsFixed(1)} kg').join(', ')}',
      excludeSemantics: true,
      child: SizedBox(
        height: 56,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var i = 0; i < bars.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: bars[i] == null
                  ? Container(height: 3, decoration: BoxDecoration(color: Q.track, borderRadius: BorderRadius.circular(2)))
                  : TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: h(bars[i]!)),
                      duration: reducedMotion(context) ? Duration.zero : const Duration(milliseconds: 500),
                      curve: motionCurve,
                      builder: (_, v, _) => Container(
                        height: v,
                        decoration: BoxDecoration(
                          color: i == bars.length - 1 ? Q.lavender : Q.placeholder, // >= 3:1 on the card
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
            ),
          ],
        ]),
      ),
    );
  }
}

/// Health Connect: today's steps, active kcal and sessions (D-089, D-090), or how to connect.
class _ActivityCard extends ConsumerWidget {
  const _ActivityCard({required this.uid});
  final String uid;

  Future<void> _connect(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final svc = ref.read(healthServiceProvider);
    final ok = await svc.connect(uid);
    ref.invalidate(healthStateProvider);
    if (!ok) {
      showGlassToast(messenger, 'Nothing was shared. Allow QuestFit in Health Connect settings.', icon: Icons.info_outline);
      return;
    }
    final zone = ref.read(profileProvider).value?.timezone;
    if (zone != null) {
      try {
        await svc.sync(uid, zone, ref.read(bodyRepositoryProvider));
      } catch (_) {}
    }
    ref
      ..invalidate(todayActivityProvider)
      ..invalidate(healthSessionsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final state = ref.watch(healthStateProvider);
    final s = state.value;
    if (s == null) return state.isLoading ? const Skeleton(height: 120, radius: Q.radius) : const SizedBox.shrink();
    if (s.status == HcStatus.unsupported) return const SizedBox.shrink(); // Android 8: no Health Connect
    Widget body;
    switch (s.status) {
      case HcStatus.needsInstall:
        body = Column(key: const ValueKey('install'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Health Connect needs to be installed or updated to share steps, sleep and workouts.', style: text.bodyLarge?.copyWith(color: Q.textSecondary)),
          const SizedBox(height: 12),
          GlassButton(label: 'Get Health Connect', icon: Icons.download_outlined, onPressed: () => ref.read(healthServiceProvider).install()),
        ]);
      case HcStatus.notConnected:
        body = Column(key: const ValueKey('connect'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(
            'See steps, active calories, sleep and workouts from your watch or other apps. QuestFit only reads them, '
            'never changes your calorie target, and saves daily step and calorie totals to your account.',
            style: text.bodyLarge?.copyWith(color: Q.textSecondary),
          ),
          const SizedBox(height: 12),
          GlassButton(label: 'Connect Health Connect', icon: Icons.favorite_border, onPressed: () => _connect(context, ref)),
        ]);
      default:
        body = _Connected(key: const ValueKey('on'), state: s, onAllowMore: () => _connect(context, ref));
    }
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Activity', style: text.titleMedium),
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: reducedMotion(context) ? Duration.zero : const Duration(milliseconds: 260),
          transitionBuilder: blurSwitch,
          child: body,
        ),
      ]),
    );
  }
}

class _Connected extends ConsumerWidget {
  const _Connected({super.key, required this.state, required this.onAllowMore});
  final HcState state;
  final VoidCallback onAllowMore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final actAsync = ref.watch(todayActivityProvider);
    final act = actAsync.value;
    final sessions = ref.watch(healthSessionsProvider);
    final partial = state.granted.length < HealthService.types.length;
    // '—' = no access or still loading; once read, nothing recorded today is a real 0.
    String n(HealthDataType t, int? v) => !state.has(t) || !actAsync.hasValue
        ? '—'
        : (v ?? 0).toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        // MiniTile expands itself inside a Row.
        MiniTile(icon: Icons.directions_walk, label: 'Steps', value: n(HealthDataType.STEPS, act?.steps)),
        const SizedBox(width: 10),
        MiniTile(icon: Icons.local_fire_department_outlined, label: 'Active kcal', value: n(HealthDataType.ACTIVE_ENERGY_BURNED, act?.kcal)),
      ]),
      if (!partial && actAsync.hasValue && act?.steps == null && act?.kcal == null) ...[
        const SizedBox(height: 8),
        Text('Nothing recorded today yet. Your phone or watch adds steps through Health Connect.',
            style: text.bodySmall?.copyWith(color: Q.textSecondary)),
      ],
      if (partial) ...[
        const SizedBox(height: 10),
        Align(alignment: Alignment.centerLeft, child: GlassChip(label: 'Allow more access', icon: Icons.lock_open_outlined, onTap: onAllowMore)),
      ],
      if (sessions.hasValue && sessions.value!.isNotEmpty) ...[
        const SizedBox(height: 14),
        Text("Today's sessions", style: text.bodyLarge?.copyWith(color: Q.textSecondary)),
        const SizedBox(height: 6),
        _Sessions(sessions: sessions.value!),
      ],
    ]);
  }
}

class _Sessions extends ConsumerStatefulWidget {
  const _Sessions({required this.sessions});
  final List<HcSession> sessions;

  @override
  ConsumerState<_Sessions> createState() => _SessionsState();
}

class _SessionsState extends ConsumerState<_Sessions> {
  Set<String> _added = {};

  @override
  void initState() {
    super.initState();
    _loadAdded();
  }

  Future<void> _loadAdded() async {
    final uid = ref.read(authSessionProvider).value?.user.id;
    if (uid == null) return;
    try {
      final s = await ref.read(workoutRepositoryProvider).addedSources(uid, [for (final x in widget.sessions) x.id]);
      if (mounted) setState(() => _added = s);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(children: [
      for (final s in widget.sessions) _row(context, text, s),
    ]);
  }

  Widget _row(BuildContext context, TextTheme text, HcSession s) {
    final name = sessionExercise(s.type);
    final km = metresToKm(s.metres);
    final secs = s.end.difference(s.start).inSeconds.clamp(1, 172800);
    final label = [
      name == null ? _title(s.type) : _title(name),
      if (km != null) '$km km',
      '${(secs / 60).round()} min',
    ].join(' · ');
    final added = _added.contains(s.id);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        ExerciseIcon(name ?? 'run', cardio: true, size: 28),
        const SizedBox(width: 12),
        Expanded(child: Text(label, style: text.bodyLarge)),
        if (name != null)
          AnimatedSwitcher(
            duration: reducedMotion(context) ? Duration.zero : const Duration(milliseconds: 220),
            transitionBuilder: blurSwitch,
            child: added
                ? Padding(
                    key: const ValueKey('added'),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.check_rounded, size: 18, color: Q.lavender),
                      const SizedBox(width: 4),
                      Text('Added', style: text.labelLarge?.copyWith(color: Q.lavender)),
                    ]),
                  )
                : GlassChip(
                    key: const ValueKey('add'),
                    label: 'Add as workout',
                    semanticLabel: 'Add $label as a workout',
                    onTap: () async {
                      final prefill = (
                        entry: WorkoutEntry(kind: 'cardio', exercise: name, distanceKm: km, durationS: secs),
                        performedAt: s.start,
                        sourceId: s.id,
                      );
                      await context.push('/log-workout', extra: prefill);
                      _loadAdded();
                    },
                  ),
          ),
      ]),
    );
  }

  static String _title(String s) {
    final t = s.replaceAll('_', ' ').toLowerCase();
    return t.isEmpty ? t : t[0].toUpperCase() + t.substring(1);
  }
}
