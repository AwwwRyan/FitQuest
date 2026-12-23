import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/glass.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/widgets.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/domain/targets.dart';

/// Layout placeholder: real water, sleep and weight logging arrive with the Body feature.
class BodyScreen extends ConsumerWidget {
  const BodyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final water = ref.watch(targetsProvider)?.waterMl;
    final text = Theme.of(context).textTheme;
    final bottomInset = Q.navClearance + MediaQuery.paddingOf(context).bottom;
    return ListView(
      padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 12, 20, bottomInset),
      children: staggered([
        Semantics(header: true, child: Text('Body', style: text.headlineMedium)),
        const SizedBox(height: 16),
        GradientCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Water', style: text.titleMedium?.copyWith(color: Q.textTertiary)),
              const SizedBox(height: 4),
              Text('0 of ${water == null ? '—' : litres(water)}', style: text.headlineMedium),
              const SizedBox(height: 14),
              const SegmentBar(total: 12, filled: 0, height: 14, gap: 3),
              const SizedBox(height: 16),
              Row(children: [
                const Expanded(child: GlassButton(label: '+250 ml', onPressed: null)),
                const SizedBox(width: 10),
                const Expanded(child: GlassButton(label: '+500 ml', onPressed: null)),
                const SizedBox(width: 10),
                const Expanded(child: GlassButton(label: 'Custom', onPressed: null)),
              ]),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const EmptyNote(
          icon: Icons.bedtime_outlined,
          title: 'Sleep',
          body: 'Add last night\'s bed and wake time, and how rested you feel.',
        ),
        const SizedBox(height: 16),
        const EmptyNote(
          icon: Icons.monitor_weight_outlined,
          title: 'Weight',
          body: 'Log your weight whenever you like. Your 6-week trend shows here.',
        ),
        const SizedBox(height: 20),
        const GlossyButton(label: 'Save check-in', onPressed: null),
      ]),
    );
  }
}
