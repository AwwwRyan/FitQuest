import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../pro/presentation/pro_promo.dart';
import '../../pro/presentation/pro_screen.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/time.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/glass_kit.dart';
import '../../../core/widgets/loaders.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/widgets.dart';
import '../../profile/data/profile_repository.dart';
import '../../quests/domain/gamification.dart';
import '../../workout/domain/exercises.dart';
import '../../workout/domain/workout.dart';
import '../data/progress_repository.dart';
import '../domain/progress.dart';

/// Progress (DESIGN.md "Progress", CALCULATIONS.md "Progress").
class ProgressScreen extends ConsumerStatefulWidget {
  const ProgressScreen({super.key});

  @override
  ConsumerState<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends ConsumerState<ProgressScreen> {
  ProgressData? _last; // shown while another range loads, so a switch doesn't collapse the page

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final range = ref.watch(progressRangeSettingProvider);
    final async = ref.watch(progressProvider(range));
    final d = async.value ?? (async.isLoading ? _last : null);
    if (async.value != null) _last = async.value;
    final bottomInset = Q.navClearance + MediaQuery.paddingOf(context).bottom;
    final workouts = d == null ? null : workoutCount(d.current);

    return ListView(
      padding: EdgeInsets.only(bottom: bottomInset),
      children: [
        PhotoHeader(
          asset: 'hero_overhead_press',
          height: 250,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text('Progress', style: text.titleMedium?.copyWith(color: Q.textTertiary)),
              ),
              Semantics(
                label: workouts == null ? 'Workouts ${range.label}' : '$workouts workouts ${d!.range.label}',
                excludeSemantics: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(workouts?.toString() ?? '—', style: text.displayMedium),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        'workouts · ${(d?.range ?? range).label}',
                        style: text.titleMedium?.copyWith(color: Q.textTertiary),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (d != null) WeekStrip(grid: d.grid, today: d.today),
            ],
          ),
        ),
        Padding(
          padding: pagePadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 12),
              GlassSegmentedControl<ProgressRange>(
                semanticLabel: 'Range',
                options: [for (final r in ProgressRange.values) GlassOption(r, r.short)],
                selected: range,
                onChanged: ref.read(progressRangeSettingProvider.notifier).set,
              ),
              const SizedBox(height: 16),
              if (async.hasError && d == null)
                _LoadError(onRetry: () => ref.invalidate(progressDaysProvider))
              else if (d == null && async.isLoading)
                const SkeletonList(count: 4, label: 'Loading your progress')
              else if (d == null) ...[
                // Signed out or no profile yet: nothing to add up.
                const SectionTitle('Personal records'),
                const _Records(),
              ] else
                ...staggered(once: 'progress', [
                  _Tiles(d),
                  if (!anyLogged(d.current))
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        'Nothing logged ${d.range.label} yet.',
                        style: text.bodyMedium?.copyWith(color: Q.textSecondary),
                      ),
                    ),
                  const SizedBox(height: 16),
                  // Week has no grid: the header strip already shows this week's days (D-106).
                  if (d.range != ProgressRange.week) WorkoutDaysCard(data: d),
                  SectionTitle('Workouts per ${d.range.unit}'),
                  _WorkoutBars(d),
                  const SizedBox(height: 20),
                  _AiSummary(d),
                  const SizedBox(height: 16),
                  _FoodRow(onTap: () => context.push('/progress/food')),
                  const SectionTitle('Personal records'),
                  const _Records(),
                ]),
            ],
          ),
        ),
      ],
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        "Couldn't load your progress. Check your connection.",
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Q.error),
      ),
      const SizedBox(height: 12),
      GlassButton(label: 'Retry', icon: Icons.refresh, onPressed: onRetry),
    ],
  );
}

// ---------------------------------------------------------------- tiles

class _Tiles extends StatelessWidget {
  const _Tiles(this.d);
  final ProgressData d;

  @override
  Widget build(BuildContext context) {
    final cur = d.current, prev = d.previous;
    final compare = anyLogged(prev); // no change line against an empty period
    // Short changes; one note under the tiles names the comparison period (D-108).
    String? change(double? a, double? b, String Function(double) f) =>
        compare && a != null && b != null ? f(a - b) : null;

    final km = runKm(cur), kmPrev = runKm(prev);
    final protein = avgProtein(cur, d.today), proteinPrev = avgProtein(prev, d.today);
    final sleep = avgSleep(cur), sleepPrev = avgSleep(prev);
    final w = weightTile(d.weights, d.period);
    final finished = daysBetween(d.period.start, d.today); // days before today in the period (D-099)

    final kmChange = change(km, kmPrev, (v) => signed(v, 'km'));
    final proteinChange = change(
      protein.value,
      proteinPrev.value,
      (v) => v.abs() < 0.5 ? '±0 g' : signed(v, 'g', digits: 0),
    );
    final sleepChange = change(
      sleep.value,
      sleepPrev.value,
      (v) => v.abs() < 1 ? '±0 min' : '${v > 0 ? '+' : '−'}${v.abs().round()} min',
    );
    final proteinSub = protein.value == null
        ? null
        : ['${protein.count} of $finished ${finished == 1 ? 'day' : 'days'}', ?proteinChange].join(' · ');
    final sleepSub = sleep.value == null
        ? null
        : ['${sleep.count} ${sleep.count == 1 ? 'night' : 'nights'}', ?sleepChange].join(' · ');
    // The note below names the comparison once; screen readers get it on each tile that has a change.
    String? spoken(String? sub, String? ch) => ch == null ? null : '$sub vs ${d.range.previous}';

    return Column(
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MiniTile(
                icon: Icons.directions_run,
                label: 'Running',
                value: '${km.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '')} km',
                sub: kmChange,
                spokenSub: spoken(kmChange, kmChange),
              ),
              const SizedBox(width: 10),
              MiniTile(
                icon: Icons.egg_alt_outlined,
                label: 'Avg protein',
                value: protein.value == null ? '—' : '${protein.value!.round()} g',
                sub: proteinSub,
                spokenSub: spoken(proteinSub, proteinChange),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MiniTile(
                icon: Icons.bedtime_outlined,
                label: 'Avg sleep',
                value: sleep.value == null ? '—' : hm(sleep.value!),
                sub: sleepSub,
                spokenSub: spoken(sleepSub, sleepChange),
              ),
              const SizedBox(width: 10),
              MiniTile(
                icon: Icons.monitor_weight_outlined,
                label: 'Weight',
                value: w.latest == null ? '—' : '${w.latest!.toStringAsFixed(1)} kg',
                sub: w.change == null ? null : '${signed(w.change!, 'kg')} since ${_date(w.since!)}',
              ),
            ],
          ),
        ),
        if (compare) // weight says its own base date
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Changes vs ${d.range.previous}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Q.textTertiary),
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------- workout grid (D-095, D-104)

const _dot = Q.lavender; // filled: 6.7:1 against the empty track fill
const _empty = Q.track;

class _Dot extends StatelessWidget {
  const _Dot({required this.size, required this.filled, this.today = false, this.future = false});
  final double size;
  final bool filled, today, future;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: filled ? _dot : _empty.withValues(alpha: future ? 0.4 : 1),
      border: today
          ? Border.all(color: filled ? Q.text : Q.lavender, width: size < 16 ? 1.5 : 2)
          : null, // stays visible on a filled dot
    ),
  );
}

bool _trained(Map<DateTime, DayTotal> g, DateTime d) => g[d]?.trained ?? false;

/// This week, Mon-Sun, in the header.
class WeekStrip extends StatelessWidget {
  const WeekStrip({super.key, required this.grid, required this.today});
  final Map<DateTime, DayTotal> grid;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final days = [for (var i = 0; i < 7; i++) addDays(mondayOf(today), i)];
    final n = days.where((d) => _trained(grid, d)).length;
    return Semantics(
      label: 'Workout days this week: $n',
      excludeSemantics: true,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (final d in days)
            Column(
              children: [
                _Dot(size: 22, filled: _trained(grid, d), today: d == today, future: d.isAfter(today)),
                const SizedBox(height: 4),
                Text(
                  'MTWTFSS'[d.weekday - 1],
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Q.textTertiary),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// The card's view follows the range; Share sends it as an image.
class WorkoutDaysCard extends ConsumerWidget {
  const WorkoutDaysCard({super.key, required this.data});
  final ProgressData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final view = _GridView(data);
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(header: true, child: Text('Workout days', style: text.titleMedium)),
              ),
              Text(
                '${view.count} ${view.count == 1 ? 'day' : 'days'}',
                style: text.titleMedium?.copyWith(color: Q.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(view.caption, style: text.bodySmall?.copyWith(color: Q.textTertiary)),
          const SizedBox(height: 14),
          Semantics(label: view.semantics, excludeSemantics: true, child: view),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerLeft,
            child: GlassButton(label: 'Share', icon: Icons.share, onPressed: () => _share(context, ref, data)),
          ),
        ],
      ),
    );
  }
}

/// Month: one large calendar. 3M, 6M and Year: small calendars, three to a row (D-107).
class _GridView extends StatelessWidget {
  const _GridView(this.data);
  final ProgressData data;

  List<DateTime> get _months => gridMonths(data.range, data.today);
  Iterable<DateTime> get _soFar => [
    for (final m in _months) ...monthGrid(m).expand((r) => r).whereType<DateTime>(),
  ].where((d) => !d.isAfter(data.today));
  int get count => _soFar.where((d) => _trained(data.grid, d)).length;
  String get caption => switch (data.range) {
    ProgressRange.m3 => 'Last 3 months',
    ProgressRange.m6 => 'Last 6 months',
    ProgressRange.year => 'This year',
    _ => 'This month',
  };
  String get semantics => 'Workout days ${caption.toLowerCase()}: $count of ${_soFar.length} days so far';

  @override
  Widget build(BuildContext context) {
    final g = data.grid, today = data.today;
    final small = Theme.of(context).textTheme.bodySmall?.copyWith(color: Q.textTertiary);
    Widget dot(DateTime? d, double s) => d == null
        ? SizedBox(width: s, height: s)
        : _Dot(size: s, filled: _trained(g, d), today: d == today, future: d.isAfter(today));

    if (_months.length == 1) {
      return Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final l in 'MTWTFSS'.split(''))
                SizedBox(
                  width: 28,
                  child: Text(l, style: small, textAlign: TextAlign.center),
                ),
            ],
          ),
          for (final row in monthGrid(today))
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [for (final d in row) SizedBox(width: 28, child: Center(child: dot(d, 24)))],
              ),
            ),
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, c) {
        const gap = 14.0;
        final w = (c.maxWidth - 2 * gap) / 3, cell = w / 7;
        return Wrap(
          spacing: gap,
          runSpacing: 16,
          children: [
            for (final m in _months)
              SizedBox(
                width: w,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_monthNames[m.month - 1], style: small),
                    const SizedBox(height: 6),
                    for (final row in monthGrid(m))
                      Row(
                        children: [
                          for (final d in row)
                            SizedBox(
                              width: cell,
                              height: cell,
                              child: Center(child: dot(d, cell * 0.72)),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Paints the share card off-screen (an Offstage never paints), turns it into a PNG and opens the share sheet.
Future<void> _share(BuildContext context, WidgetRef ref, ProgressData d) async {
  final messenger = ScaffoldMessenger.of(context);
  final name = ref.read(profileProvider).value?.displayName ?? '';
  final key = GlobalKey();
  const width = 360.0;
  final entry = OverlayEntry(
    builder: (_) => Positioned(
      left: -width * 3, // outside the screen, still laid out and painted
      top: 0,
      width: width,
      child: RepaintBoundary(
        key: key,
        child: _ShareCard(data: d, name: name),
      ),
    ),
  );
  Overlay.of(context, rootOverlay: true).insert(entry);
  try {
    await WidgetsBinding.instance.endOfFrame;
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1080 / width);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(png!.buffer.asUint8List(), mimeType: 'image/png')],
        fileNameOverrides: const ['questfit-workout-days.png'],
      ),
    );
  } catch (e) {
    showGlassToast(messenger, "Couldn't share right now. Try again.", icon: Icons.error_outline);
  } finally {
    entry.remove();
  }
}

class _ShareCard extends StatelessWidget {
  const _ShareCard({required this.data, required this.name});
  final ProgressData data;
  final String name;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final view = _GridView(data);
    return Material(
      color: Q.bg,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('${view.count} workout ${view.count == 1 ? 'day' : 'days'}', style: text.headlineSmall),
            Text(view.caption, style: text.bodyMedium?.copyWith(color: Q.textSecondary)),
            const SizedBox(height: 18),
            view,
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: Text(name, style: text.bodyMedium?.copyWith(color: Q.textTertiary)),
                ),
                Text('QuestFit', style: text.titleMedium?.copyWith(color: Q.lavender)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- bars

/// Lavender bars with labels under and the value on top (plain widgets; no chart dependency).
class Bars extends StatelessWidget {
  const Bars({
    super.key,
    required this.labels,
    required this.values,
    required this.semantics,
    this.format,
    this.target,
  });
  final List<String> labels;
  final List<double?> values; // null = no data (no bar)
  final String semantics;
  final String Function(double)? format;
  final double? target; // dashed line, neutral colour

  @override
  Widget build(BuildContext context) {
    final small = Theme.of(context).textTheme.bodySmall?.copyWith(color: Q.textTertiary);
    const h = 120.0;
    final top = [...values.whereType<double>(), ?target, 1.0].reduce((a, b) => a > b ? a : b);
    final f = format ?? (v) => v.round().toString();
    final many = values.length > 7;
    return Semantics(
      label: semantics,
      excludeSemantics: true,
      child: Column(
        children: [
          // Fixed-height plot (value text + bar), so the target line sits at its exact height.
          SizedBox(
            height: h + 24,
            child: Stack(
              children: [
                if (target != null) Positioned(left: 0, right: 0, bottom: h * target! / top, child: const _Dashed()),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < values.length; i++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: () {
                            final v = values[i];
                            final bar = v == null ? 2.0 : (h * v / top).clamp(2.0, h);
                            final line = target == null ? null : h * target! / top;
                            // A value just under the target line would be crossed by it: write it inside the bar.
                            final inside =
                                v != null && !many && line != null && line >= bar && line <= bar + 24 && bar >= 22;
                            return Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                if (v != null && !many && !inside)
                                  SizedBox(
                                    height: 20,
                                    child: FittedBox(child: Text(f(v), style: small)),
                                  ),
                                const SizedBox(height: 4),
                                Container(
                                  height: bar,
                                  alignment: inside ? Alignment.topCenter : null,
                                  padding: inside ? const EdgeInsets.only(top: 3) : null,
                                  decoration: BoxDecoration(
                                    color: v == null ? Q.track : Q.lavender,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: inside
                                      ? SizedBox(
                                          height: 16,
                                          child: FittedBox(
                                            child: Text(f(v), style: small?.copyWith(color: Q.bg)),
                                          ),
                                        )
                                      : null,
                                ),
                              ],
                            );
                          }(),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final l in labels)
                Expanded(
                  child: Text(many ? l[0] : l, style: small, maxLines: 1, textAlign: TextAlign.center),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Dashed extends StatelessWidget {
  const _Dashed();
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, c) => Row(
      children: [
        for (var i = 0; i < c.maxWidth ~/ 8; i++)
          Container(width: 4, height: 1.5, margin: const EdgeInsets.only(right: 4), color: Q.textSecondary),
      ],
    ),
  );
}

class _WorkoutBars extends StatelessWidget {
  const _WorkoutBars(this.d);
  final ProgressData d;

  @override
  Widget build(BuildContext context) {
    final bs = bucketsFor(d.range, d.period);
    final v = workoutBars(bs, d.current);
    return GlassCard(
      child: Bars(
        labels: [for (final b in bs) b.label],
        values: [for (var i = 0; i < bs.length; i++) bs[i].start.isAfter(d.today) ? null : v[i].toDouble()],
        semantics: barsLabel('Workouts per ${d.range.unit}', bs, v, (n) => '$n'),
      ),
    );
  }
}

// ---------------------------------------------------------------- AI summary

class _AiSummary extends ConsumerStatefulWidget {
  const _AiSummary(this.d);
  final ProgressData d;
  @override
  ConsumerState<_AiSummary> createState() => _AiSummaryState();
}

class _AiSummaryState extends ConsumerState<_AiSummary> {
  int? _step; // null = idle
  Timer? _timer;
  bool _locked = false; // free summary used this week (402): the slot shows the Pro teaser (D-118)

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _run() async {
    final range = widget.d.range;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _step = 0);
    _timer = Timer(const Duration(milliseconds: 700), () {
      if (mounted && _step == 0) setState(() => _step = 1);
    });
    try {
      await ref.read(progressRepositoryProvider).summarise(range, ref.read(targetsProvider));
      if (!mounted) return; // gone mid-call: the summary is saved and is read again next time
      ref.invalidate(progressSummaryProvider(range));
    } on ProgressError catch (e) {
      if (e.proRequired && mounted) {
        // No summary yet: the slot becomes the teaser. One showing: keep it, explain in the sheet.
        ref.read(progressSummaryProvider(range)).value == null ? setState(() => _locked = true) : showProSheet(context);
      } else {
        showGlassToast(messenger, e.message, icon: Icons.error_outline);
      }
    } finally {
      _timer?.cancel();
      if (mounted) setState(() => _step = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final range = widget.d.range;
    final summary = ref.watch(progressSummaryProvider(range)).value;
    final canAsk = anyLogged(widget.d.current);
    final zone = ref.watch(profileProvider.select((p) => p.value?.timezone));
    final small = text.bodySmall?.copyWith(color: Q.textTertiary);

    // isFreeUser: someone who subscribes from the teaser and comes back gets the button again.
    if (_locked && summary == null && isFreeUser(ref)) return ProSummaryTeaser(rangeLabel: range.label);
    if (_step != null) {
      return StepLoader(
        title: 'Summarising ${range.label}',
        steps: ['Adding up ${range.label}', 'Writing your summary'],
        step: _step!,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (summary != null) ...[
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(header: true, child: Text('AI summary · ${range.label}', style: text.titleMedium)),
                const SizedBox(height: 10),
                for (final line in summary.insights)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(line, style: text.bodyMedium),
                  ),
                Text(
                  'Written ${_date(zone == null ? summary.createdAt.toLocal() : localDateOf(zone, summary.createdAt))}. Written by AI from your numbers. Not medical advice.',
                  style: small,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        GlossyButton(
          label: summary != null ? 'Update summary' : 'Summarise ${range.label} with AI',
          onPressed: canAsk ? _run : null,
        ),
        const SizedBox(height: 6),
        Text(
          canAsk ? 'Uses your food, workouts, water, weight and sleep. Never steps.' : 'Log something first.',
          style: small,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

const _monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
String _date(DateTime d) => '${d.day} ${_monthNames[d.month - 1]}';

// ---------------------------------------------------------------- food row and records

class _FoodRow extends StatelessWidget {
  const _FoodRow({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      label: 'Food over time. Calories, protein and meals by period',
      excludeSemantics: true,
      child: PressScale(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: GlassCard(
            child: Row(
              children: [
                const Icon(Icons.restaurant_outlined, color: Q.lavender),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Food over time', style: text.titleMedium),
                      Text(
                        'Calories, protein and meals by period',
                        style: text.bodySmall?.copyWith(color: Q.textTertiary),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Q.textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Records extends ConsumerWidget {
  const _Records();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final async = ref.watch(personalRecordsProvider);
    final pr = async.value;
    if (pr == null && async.hasError) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text("Couldn't load your records. Check your connection.", style: text.bodyMedium?.copyWith(color: Q.error)),
          const SizedBox(height: 12),
          GlassButton(label: 'Retry', icon: Icons.refresh, onPressed: () => ref.invalidate(personalRecordsProvider)),
        ],
      );
    }
    if (pr == null && async.isLoading) return const SkeletonList(count: 2, label: 'Loading your records');
    final pr0 = pr ?? const PrStats();
    final lifts = pr0.lifts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final runs = [
      if (pr0.runs.longestKm != null) ('Longest run', '${fmtKm(pr0.runs.longestKm!)} km'),
      if (pr0.runs.best5kS != null) ('Best 5K', fmtClock(pr0.runs.best5kS!.round())),
      if (pr0.runs.best10kS != null) ('Best 10K', fmtClock(pr0.runs.best10kS!.round())),
    ];
    if (lifts.isEmpty && runs.isEmpty) {
      return const EmptyNote(
        icon: Icons.emoji_events_outlined,
        title: 'No records yet',
        body: 'Your PRs show up here after a few workouts.',
      );
    }
    Widget row(String name, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(name, style: text.bodyLarge)),
          Text(value, style: text.bodyLarge?.copyWith(color: Q.lavender)),
        ],
      ),
    );
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (lifts.isNotEmpty) ...[
            Text('Lifts', style: text.titleSmall?.copyWith(color: Q.textSecondary)),
            for (final l in lifts) row(displayName(l.key), '${fmtKm(l.value)} kg'),
          ],
          if (lifts.isNotEmpty && runs.isNotEmpty) const SizedBox(height: 10),
          if (runs.isNotEmpty) ...[
            Text('Runs', style: text.titleSmall?.copyWith(color: Q.textSecondary)),
            for (final (n, v) in runs) row(n, v),
          ],
        ],
      ),
    );
  }
}
