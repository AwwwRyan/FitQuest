import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/glass_kit.dart';
import '../../../core/widgets/widgets.dart';
import '../../settings/presentation/settings_screen.dart' show privacyUrl, termsUrl;
import '../data/pro_repository.dart';

const manageUrl =
    'https://play.google.com/store/account/subscriptions?sku=$proProductId&package=dev.aryansrivastava.questfit';

const _planName = {'monthly': '1 month', 'quarterly': '3 months', 'halfyear': '6 months', 'yearly': '12 months'};
const _every = {
  'monthly': 'every month',
  'quarterly': 'every 3 months',
  'halfyear': 'every 6 months',
  'yearly': 'every year',
};

const _features = [
  (Icons.photo_camera_outlined, 'Meals from a photo or a sentence', 'Nutrition estimated for you, ready to check.'),
  (Icons.mic_none, 'Workouts from a sentence', 'Say or type it; sets and reps fill in.'),
  (Icons.auto_awesome, 'AI summaries', 'Three plain lines about your week, month or year.'),
  (Icons.flag_outlined, 'Quests picked for you', 'With a reason based on last week.'),
];

Future<void> openManage(BuildContext context) async {
  final ok = await launchUrl(Uri.parse(manageUrl), mode: LaunchMode.externalApplication).catchError((_) => false);
  if (!ok && context.mounted) {
    showGlassToast(ScaffoldMessenger.of(context), "Couldn't open Google Play.", icon: Icons.error_outline);
  }
}

/// Shown when an AI call answers 402 pro_required: never blocks logging by hand.
/// [onManual] switches the caller to manual entry; without it (the summary) the second button just closes.
Future<void> showProSheet(BuildContext context, {VoidCallback? onManual}) => showGlassSheet<void>(
  context,
  builder: (c) {
    final text = Theme.of(c).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text("You've used this week's free AI tries", style: text.titleLarge)),
          const SizedBox(height: 8),
          Text(
            'Each try comes back 7 days after you used it. QuestFit Pro gives you AI for every meal, workout and summary.',
            style: text.bodyMedium?.copyWith(color: Q.textSecondary),
          ),
          const SizedBox(height: 18),
          GlossyButton(
            label: 'See QuestFit Pro',
            onPressed: () {
              Navigator.pop(c);
              context.push('/pro');
            },
          ),
          const SizedBox(height: 10),
          GlassButton(
            label: onManual == null ? 'Not now' : 'Log it by hand',
            onPressed: () {
              Navigator.pop(c);
              if (context.mounted) onManual?.call();
            },
          ),
        ],
      ),
    );
  },
);

/// Paywall (D-116, D-117): what Pro unlocks, what stays free, the 4 plans at Play's prices, and the
/// renewal terms for the chosen plan before Subscribe.
class ProScreen extends ConsumerStatefulWidget {
  const ProScreen({super.key});

  @override
  ConsumerState<ProScreen> createState() => _ProScreenState();
}

class _ProScreenState extends ConsumerState<ProScreen> {
  String? _plan;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final status = ref.watch(proStatusProvider).value;
    final products = ref.watch(proProductsProvider);
    final ui = ref.watch(proPurchaseProvider);
    final purchase = ref.read(proPurchaseProvider.notifier);
    ref.listen(proPurchaseProvider, (_, s) {
      if (s == PurchaseUi.done) {
        showGlassToast(ScaffoldMessenger.of(context), 'Welcome to QuestFit Pro.', icon: Icons.auto_awesome);
      }
    });

    final plans = products.value ?? const <GooglePlayProductDetails>[];
    final chosen =
        plans.where((p) => planOf(p) == _plan).firstOrNull ?? plans.where((p) => planOf(p) == 'monthly').firstOrNull;

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          PhotoHeader(
            asset: 'hero_sprint',
            height: 300,
            // The runner's head sits behind the back button.
            alignment: const Alignment(-0.81, -0.66),
            zoom: 1.2,
            leading: GlassIconButton(icon: Icons.arrow_back, tooltip: 'Back', onPressed: () => context.pop()),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(header: true, child: Text('QuestFit Pro', style: text.headlineLarge)),
                const SizedBox(height: 6),
                Text(
                  'Let AI do the typing. Everything else stays free.',
                  style: text.bodyLarge?.copyWith(color: Q.textSecondary),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 20),
                GlassCard(
                  child: Column(
                    children: [
                      for (final (icon, title, sub) in _features)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(icon, color: Q.lavender),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(title, style: text.titleSmall),
                                    Text(sub, style: text.bodySmall?.copyWith(color: Q.textSecondary)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Free: logging by hand, streaks, quests, badges and Progress, plus 3 AI meals, 3 AI workouts and 1 AI summary a week.',
                  style: text.bodySmall?.copyWith(color: Q.textSecondary),
                ),
                const SizedBox(height: 22),
                if (status?.active ?? false) ...[
                  GlassCard(
                    highlight: true,
                    child: Text(
                      "You're on Pro until ${DateFormat('d MMM yyyy').format(status!.until!.toLocal())}."
                      '${status.play && !status.autoRenewing ? " It won't renew." : ''}',
                      style: text.bodyLarge,
                    ),
                  ),
                  if (status.play) ...[
                    const SizedBox(height: 12),
                    GlassButton(label: 'Manage subscription', onPressed: () => openManage(context)),
                  ],
                ] else ...[
                  if (status?.play ?? false) ...[
                    GlassCard(
                      child: Text(
                        'Your Google Play subscription has ended or is on hold. Check it in Google Play.',
                        style: text.bodyMedium,
                      ),
                    ),
                    const SizedBox(height: 12),
                    GlassButton(label: 'Manage subscription', onPressed: () => openManage(context)),
                    const SizedBox(height: 22),
                  ],
                  if (products.isLoading)
                    const Center(
                      child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()),
                    )
                  else if (plans.isEmpty)
                    Text(
                      "Plans aren't available right now. Check your connection and that Google Play is up to date.",
                      style: text.bodyMedium?.copyWith(color: Q.textSecondary),
                    )
                  else ...[
                    for (final p in plans)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: GlassRadioTile(
                          title: '${_planName[planOf(p)]} · ${p.price}',
                          description: proPlanMonths[planOf(p)] == 1
                              ? 'Billed every month'
                              : '${perMonth(p.rawPrice / proPlanMonths[planOf(p)]!, p.currencyCode)} a month',
                          selected: p == chosen,
                          onTap: () => setState(() => _plan = planOf(p)),
                        ),
                      ),
                    const SizedBox(height: 6),
                    if (chosen != null)
                      Text(
                        '${chosen.price} ${_every[planOf(chosen)]}. Renews automatically until you cancel in Google Play. '
                        'Cancel any time; you keep Pro until the end of the paid period.',
                        style: text.bodySmall?.copyWith(color: Q.textSecondary),
                      ),
                    const SizedBox(height: 16),
                    if (ui == PurchaseUi.pending)
                      _Note('Payment pending. Pro unlocks when Google Play confirms it.')
                    else if (ui == PurchaseUi.error && purchase.message != null)
                      _Note(purchase.message!, error: true),
                    GlossyButton(
                      label: 'Subscribe',
                      busy: ui == PurchaseUi.verifying,
                      busyLabel: 'Confirming your purchase',
                      onPressed: chosen == null || ui == PurchaseUi.pending ? null : () => purchase.buy(chosen),
                    ),
                  ],
                  const SizedBox(height: 10),
                  GlassButton(label: 'Restore purchases', onPressed: purchase.restore),
                ],
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TextButton(
                      style: TextButton.styleFrom(foregroundColor: Q.lavender, minimumSize: const Size(48, 48)),
                      onPressed: () => launchUrl(Uri.parse(termsUrl), mode: LaunchMode.externalApplication),
                      child: const Text('Terms of use'),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(foregroundColor: Q.lavender, minimumSize: const Size(48, 48)),
                      onPressed: () => launchUrl(Uri.parse(privacyUrl), mode: LaunchMode.externalApplication),
                      child: const Text('Privacy policy'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "₹266" rather than "₹266.33"; small amounts keep cents ("\$4.33").
@visibleForTesting
String perMonth(double amount, String currency) =>
    NumberFormat.simpleCurrency(name: currency, decimalDigits: amount >= 100 ? 0 : 2).format(amount);

class _Note extends StatelessWidget {
  const _Note(this.text, {this.error = false});
  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Semantics(
      liveRegion: true,
      child: Text(text, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: error ? Q.error : Q.lavender)),
    ),
  );
}
