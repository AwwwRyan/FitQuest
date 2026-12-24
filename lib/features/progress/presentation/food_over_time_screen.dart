import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/glass_kit.dart';
import '../../../core/widgets/loaders.dart';
import '../../../core/widgets/widgets.dart';
import '../../profile/data/profile_repository.dart';
import '../data/progress_repository.dart';
import '../domain/progress.dart';
import 'progress_screen.dart' show Bars;

/// Calories, protein and meals per bucket (DESIGN.md "Food over time screen"). Neutral colours only.
class FoodOverTimeScreen extends ConsumerStatefulWidget {
  const FoodOverTimeScreen({super.key});

  @override
  ConsumerState<FoodOverTimeScreen> createState() => _FoodOverTimeScreenState();
}

class _FoodOverTimeScreenState extends ConsumerState<FoodOverTimeScreen> {
  ProgressData? _last; // shown while another range loads

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final range = ref.watch(progressRangeSettingProvider);
    final async = ref.watch(progressProvider(range));
    final targets = ref.watch(targetsProvider);
    final d = async.value ?? (async.isLoading ? _last : null);
    if (async.value != null) _last = async.value;

    final List<Widget> body;
    if (async.hasError && d == null) {
      body = [
        Text(
          "Couldn't load your food history. Check your connection.",
          style: text.bodyMedium?.copyWith(color: Q.error),
        ),
        const SizedBox(height: 12),
        GlassButton(label: 'Retry', icon: Icons.refresh, onPressed: () => ref.invalidate(progressDaysProvider)),
      ];
    } else if (d == null) {
      body = [const SkeletonList(count: 3, label: 'Loading your food history')];
    } else {
      final bs = bucketsFor(d.range, d.period);
      final food = foodBars(bs, d.current, d.today);
      final labels = [for (final b in bs) b.label];
      final kcal = [for (final f in food) f.kcal.value];
      final protein = [for (final f in food) f.protein.value];
      final meals = [for (final f in food) f.meals];
      String none(num? v, String unit) => v == null ? 'nothing logged' : '${v.round()} $unit';
      body = [
        Text(
          'Averages leave out today and days with nothing logged.',
          style: text.bodyMedium?.copyWith(color: Q.textSecondary),
        ),
        SectionTitle('Calories per ${d.range.unit}'),
        GlassCard(
          child: Bars(
            labels: labels,
            values: kcal,
            target: targets?.kcal.toDouble(),
            semantics:
                'Average calories per ${d.range.unit}: '
                '${[for (var i = 0; i < bs.length; i++) '${labels[i]} ${none(kcal[i], 'kcal')}'].join(', ')}'
                '${targets == null ? '' : '. Target ${targets.kcal} kcal'}',
          ),
        ),
        SectionTitle('Protein per ${d.range.unit}'),
        GlassCard(
          child: Bars(
            labels: labels,
            values: protein,
            target: targets?.proteinG.toDouble(),
            semantics:
                'Average protein per ${d.range.unit}: '
                '${[for (var i = 0; i < bs.length; i++) '${labels[i]} ${none(protein[i], 'g')}'].join(', ')}'
                '${targets == null ? '' : '. Target ${targets.proteinG} g'}',
          ),
        ),
        SectionTitle('Meals per ${d.range.unit}'),
        GlassCard(
          child: Bars(
            labels: labels,
            values: [for (var i = 0; i < bs.length; i++) bs[i].start.isAfter(d.today) ? null : meals[i].toDouble()],
            semantics: barsLabel('Meals per ${d.range.unit}', bs, meals, (n) => '$n'),
          ),
        ),
      ];
    }

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          PhotoHeader(
            asset: 'food_berries_wide',
            height: 200,
            leading: GlassIconButton(icon: Icons.arrow_back, tooltip: 'Back', onPressed: () => context.pop()),
            child: Semantics(header: true, child: Text('Food over time', style: text.headlineLarge)),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 8, 20, 32 + MediaQuery.paddingOf(context).bottom),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GlassSegmentedControl<ProgressRange>(
                  semanticLabel: 'Range',
                  options: [for (final r in ProgressRange.values) GlassOption(r, r.short)],
                  selected: range,
                  onChanged: ref.read(progressRangeSettingProvider.notifier).set,
                ),
                const SizedBox(height: 16),
                ...body,
              ],
            ),
          ),
        ],
      ),
    );
  }
}
