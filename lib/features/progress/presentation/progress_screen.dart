import 'package:flutter/material.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/widgets.dart';

const _ranges = ['Week', 'Month', '3M', '6M', 'Year'];

/// Layout placeholder: charts, PRs and the AI summary arrive with the Progress feature.
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  int _range = 0;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final bottomInset = Q.navClearance + MediaQuery.paddingOf(context).bottom;
    return ListView(
      padding: EdgeInsets.only(bottom: bottomInset),
      children: staggered([
        PhotoHeader(
          asset: 'hero_overhead_press',
          height: 240,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('0', style: text.displayMedium),
              Text('workouts this ${_ranges[_range].toLowerCase()}',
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
              GlassSegmentedControl<int>(
                semanticLabel: 'Range',
                options: [for (var i = 0; i < _ranges.length; i++) GlassOption(i, _ranges[i])],
                selected: _range,
                onChanged: (v) => setState(() => _range = v),
              ),
              const SizedBox(height: 16),
              const Row(children: [
                MiniTile(icon: Icons.directions_run, label: 'Running', value: '0 km'),
                SizedBox(width: 10),
                MiniTile(icon: Icons.egg_alt_outlined, label: 'Avg protein', value: '—'),
              ]),
              const SizedBox(height: 10),
              const Row(children: [
                MiniTile(icon: Icons.bedtime_outlined, label: 'Avg sleep', value: '—'),
                SizedBox(width: 10),
                MiniTile(icon: Icons.monitor_weight_outlined, label: 'Weight change', value: '—'),
              ]),
              const SectionTitle('Workouts'),
              const EmptyNote(
                icon: Icons.bar_chart,
                title: 'No workouts yet',
                body: 'Once you log some, your workouts per period show here.',
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: null, child: Text('Summarise this ${_ranges[_range].toLowerCase()} with AI')),
              ),
              const SizedBox(height: 16),
              const PhotoCard(asset: 'food_berries_wide', title: 'Food over time', subtitle: 'Calories and protein trends', height: 140),
              const SectionTitle('Personal records'),
              const EmptyNote(
                icon: Icons.emoji_events_outlined,
                title: 'Lifts and runs',
                body: 'Your best lifts, 5K, 10K and longest run are tracked automatically.',
              ),
            ],
          ),
        ),
      ]),
    );
  }
}
