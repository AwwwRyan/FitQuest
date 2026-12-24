import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/glass_kit.dart';
import '../../auth/data/auth_repository.dart';
import '../data/pro_repository.dart';

// Gentle Pro promotion for free users (D-118): factual, dismissible, never blocking a screen.

/// True only for a signed-in user whose entitlement check has loaded and says free; unknown (loading,
/// offline, signed out) shows nothing.
bool isFreeUser(WidgetRef ref) =>
    ref.watch(authSessionProvider).value != null && ref.watch(proStatusProvider).value?.active == false;

/// The monthly plan at Play's local price ("₹300"), for "From ₹300 a month". Null until Play has the plans.
String? proMonthlyPrice(WidgetRef ref) =>
    ref.watch(proProductsProvider).value?.where((p) => planOf(p) == 'monthly').firstOrNull?.price;

/// After a free AI log: how many free tries of this kind are left, with a way to Pro. No-op for Pro ([left] null).
void showFreeLeftToast(BuildContext context, int? left, String what, {String? before}) {
  if (left == null) return;
  final rest = left == 0
      ? 'That was your last free $what this week.'
      : '$left free $what${left == 1 ? '' : 's'} left this week.';
  showGlassToast(
    ScaffoldMessenger.of(context),
    before == null ? rest : '$before $rest',
    icon: Icons.auto_awesome,
    action: 'See Pro',
    onAction: () => context.push('/pro'),
  );
}

/// The note under an AI action: free users see the weekly allowance and a link to Pro; Pro users [proText].
class AiUseNote extends ConsumerWidget {
  const AiUseNote({super.key, required this.free, this.proText});
  final String free; // e.g. 'Uses 1 of your 3 free AI meals a week.'
  final String? proText;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final small = Theme.of(context).textTheme.bodySmall?.copyWith(color: Q.textSecondary);
    if (!isFreeUser(ref)) {
      return proText == null ? const SizedBox.shrink() : Text(proText!, textAlign: TextAlign.center, style: small);
    }
    final price = proMonthlyPrice(ref);
    return Column(
      children: [
        Text(
          '$free${price == null ? '' : ' QuestFit Pro: from $price a month.'}',
          textAlign: TextAlign.center,
          style: small,
        ),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: Q.lavender, minimumSize: const Size(48, 48)),
          onPressed: () => context.push('/pro'),
          child: const Text('See QuestFit Pro'),
        ),
      ],
    );
  }
}

const _hiddenKey = 'pro_promo_hidden_until';

/// Home card for free users. "Hide for a week" stores the time on the device.
class ProPromoCard extends ConsumerStatefulWidget {
  const ProPromoCard({super.key});

  @override
  ConsumerState<ProPromoCard> createState() => _ProPromoCardState();
}

class _ProPromoCardState extends ConsumerState<ProPromoCard> {
  bool? _hidden; // read from the device once the user is known to be free

  void _load() {
    _hidden = true;
    SharedPreferencesAsync().getInt(_hiddenKey).then((until) {
      if (mounted) setState(() => _hidden = until != null && DateTime.now().millisecondsSinceEpoch < until);
    });
  }

  void _hide() {
    setState(() => _hidden = true);
    SharedPreferencesAsync().setInt(_hiddenKey, DateTime.now().add(const Duration(days: 7)).millisecondsSinceEpoch);
  }

  @override
  Widget build(BuildContext context) {
    if (!isFreeUser(ref)) return const SizedBox.shrink();
    if (_hidden == null) _load();
    if (_hidden!) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    final price = proMonthlyPrice(ref);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: GlassCard(
        padding: const EdgeInsets.fromLTRB(16, 8, 4, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.auto_awesome, color: Q.lavender, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Semantics(header: true, child: Text('QuestFit Pro', style: text.titleMedium)),
                ),
                IconButton(
                  tooltip: 'Hide for a week',
                  onPressed: _hide,
                  icon: const Icon(Icons.close, color: Q.textSecondary, size: 20),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Log meals from a photo, workouts from a sentence, and get AI summaries of your week.',
                    style: text.bodyMedium?.copyWith(color: Q.textSecondary),
                  ),
                  if (price != null) ...[
                    const SizedBox(height: 6),
                    Text('From $price a month', style: text.titleSmall?.copyWith(color: Q.lavender)),
                  ],
                  const SizedBox(height: 14),
                  GlassButton(label: 'See QuestFit Pro', onPressed: () => context.push('/pro')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Progress summary slot once the free summary is used: a blurred example and the way to Pro.
class ProSummaryTeaser extends ConsumerWidget {
  const ProSummaryTeaser({super.key, required this.rangeLabel});
  final String rangeLabel;

  static const _example = [
    'You logged food on 6 of 7 days and hit your protein target on 4.',
    'Three workouts this week, one more than last week.',
    'Sleep averaged 7h 10m, up 25 minutes.',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final price = proMonthlyPrice(ref);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(header: true, child: Text('AI summary · $rangeLabel', style: text.titleMedium)),
              const SizedBox(height: 10),
              ExcludeSemantics(
                child: ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final line in _example)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(line, style: text.bodyMedium),
                        ),
                    ],
                  ),
                ),
              ),
              Text(
                "You've used this week's free summary. It comes back 7 days after you used it.",
                style: text.bodySmall?.copyWith(color: Q.textSecondary),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        GlossyButton(label: 'Unlock with Pro', onPressed: () => context.push('/pro')),
        if (price != null) ...[
          const SizedBox(height: 6),
          Text(
            'From $price a month',
            textAlign: TextAlign.center,
            style: text.bodySmall?.copyWith(color: Q.textTertiary),
          ),
        ],
      ],
    );
  }
}
