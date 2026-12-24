import 'package:flutter/cupertino.dart' show CupertinoDatePicker, CupertinoDatePickerMode, CupertinoTheme, CupertinoThemeData, CupertinoTextThemeData;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException;
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/time.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/glass_kit.dart';
import '../../auth/data/auth_repository.dart';
import '../../body/data/health_sync.dart';
import '../../pro/data/pro_repository.dart';
import '../../pro/presentation/pro_screen.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/presentation/info_rows.dart';
import '../../reminders/data/reminder_service.dart';
import '../../reminders/domain/reminders.dart';

const privacyUrl = 'https://questfit.aryansrivastava.dev/privacy'; // D-035
const termsUrl = 'https://questfit.aryansrivastava.dev/terms';
const supportEmail = 'aryansrivastava.work@gmail.com'; // D-119

String _hcText(HcState s) => switch (s.status) {
  HcStatus.connected => s.granted.length < HealthService.types.length ? 'Connected · some access' : 'Connected',
  HcStatus.needsInstall => 'Needs install',
  _ => 'Not connected',
};

/// How the app behaves (D-114); who you are stays on Profile.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  String? _deviceZone;
  String? _version;
  String? _working; // 'out' or 'delete' while that runs: both buttons wait

  @override
  void initState() {
    super.initState();
    deviceTimezone().then((z) => mounted ? setState(() => _deviceZone = z) : null);
    PackageInfo.fromPlatform().then(
      (i) => mounted ? setState(() => _version = '${i.version} (${i.buildNumber})') : null,
      onError: (_) {},
    );
  }

  void _toast(String m) => showGlassToast(ScaffoldMessenger.of(context), m, icon: Icons.error_outline);

  Future<void> _open(String url) async {
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication).catchError((_) => false);
    if (!ok && mounted) _toast("Couldn't open the page. Check your connection.");
  }

  Future<void> _feedback() async {
    final uri = Uri(scheme: 'mailto', path: supportEmail, query: 'subject=QuestFit feedback (${_version ?? ''})');
    final ok = await launchUrl(uri).catchError((_) => false);
    if (!ok && mounted) _toast('No email app found. Write to $supportEmail.');
  }

  Future<void> _busy(String what, Future<void> Function() run) async {
    setState(() => _working = what);
    try {
      await run();
    } finally {
      if (mounted) setState(() => _working = null);
    }
  }

  Future<void> _toggleReminder(ReminderKind k, bool on, ReminderSettings s) async {
    if (on) {
      final allowed = await askNotificationPermission(); // Android 13+ asks once; later it answers at once
      ref.invalidate(notificationsAllowedProvider);
      if (!allowed) {
        if (mounted) _toast('Notifications are off for QuestFit. Turn them on in Android settings.');
        return;
      }
    }
    await ref.read(remindersProvider.notifier).save(s.copyWith(k, enabled: on));
  }

  /// A wheel in the app's glass sheet, not the Material clock dial (user, 2026-12-24).
  Future<void> _pickTime(ReminderKind k, ReminderSettings s) async {
    final m = s.at(k);
    var picked = m;
    final save = await showGlassSheet<bool>(
      context,
      builder: (c) {
        final text = Theme.of(c).textTheme;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(header: true, child: Text('${k.label} reminder', style: text.titleLarge)),
              const SizedBox(height: 8),
              SizedBox(
                height: 200,
                child: CupertinoTheme(
                  data: CupertinoThemeData(
                    brightness: Brightness.dark,
                    textTheme: CupertinoTextThemeData(
                      dateTimePickerTextStyle: text.headlineSmall?.copyWith(color: Q.text),
                    ),
                  ),
                  child: CupertinoDatePicker(
                    mode: CupertinoDatePickerMode.time,
                    use24hFormat: MediaQuery.alwaysUse24HourFormatOf(c),
                    minuteInterval: 5,
                    initialDateTime: DateTime(2000, 1, 1, m ~/ 60, m % 60 - m % 5),
                    onDateTimeChanged: (t) => picked = t.hour * 60 + t.minute,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              GlossyButton(label: 'Save', onPressed: () => Navigator.pop(c, true)),
              const SizedBox(height: 8),
              GlassButton(label: 'Cancel', onPressed: () => Navigator.pop(c, false)),
            ],
          ),
        );
      },
    );
    if (save ?? false) await ref.read(remindersProvider.notifier).save(s.copyWith(k, at: picked));
  }

  Future<void> _signOut() async {
    try {
      await ref.read(authRepositoryProvider).signOut();
      if (mounted) context.go('/sign-in');
    } catch (_) {
      _toast("Couldn't sign out. Check your connection and try again.");
    }
  }

  Future<void> _useDeviceZone(String zone) async {
    final p = ref.read(profileProvider).value;
    if (p == null) return;
    try {
      await ref.read(profileRepositoryProvider).saveProfile(p.copyWith(timezone: zone));
      ref.invalidate(profileProvider);
    } catch (_) {
      _toast("Couldn't change the time zone. Check your connection and try again.");
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final p = ref.watch(profileProvider).value;
    final hc = ref.watch(healthStateProvider).value;
    final pro = ref.watch(proStatusProvider).value;
    final reminders = ref.watch(remindersProvider).value;
    final allowed = ref.watch(notificationsAllowedProvider).value ?? true;
    final top = MediaQuery.paddingOf(context).top;
    final zone = p?.timezone ?? '—';
    final device = _deviceZone;
    final zoneDiffers = p != null && device != null && device != zone;

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.fromLTRB(20, top + 12, 20, 40),
        children: [
          Row(
            children: [
              GlassIconButton(icon: Icons.arrow_back, tooltip: 'Back', onPressed: () => context.pop()),
              const SizedBox(width: 14),
              Semantics(header: true, child: Text('Settings', style: text.headlineMedium)),
            ],
          ),
          InfoSection('QuestFit Pro', [
            InfoItem(
              'Plan',
              pro == null ? '—' : pro.active ? 'Pro until ${DateFormat('d MMM').format(pro.until!.toLocal())}' : 'Free',
              highlight: pro?.active ?? false,
              onTap: () => context.push('/pro'),
            ),
            if (pro?.play ?? false) InfoItem('Manage subscription', 'Google Play', onTap: () => openManage(context)),
          ]),
          if (reminders != null)
            InfoSection(
              'Reminders',
              [
                for (final k in ReminderKind.values)
                  InfoItem(
                    k.label,
                    '${k == ReminderKind.quests ? 'Mon ' : ''}${TimeOfDay(hour: reminders.at(k) ~/ 60, minute: reminders.at(k) % 60).format(context)}',
                    onTap: () => _pickTime(k, reminders),
                    action: 'Change time',
                    toggle: allowed && reminders.on.contains(k),
                    onToggle: (v) => _toggleReminder(k, v, reminders),
                  ),
                if (!allowed && reminders.on.isNotEmpty)
                  InfoItem('Notifications are off', 'Android settings', highlight: true, onTap: openNotificationSettings),
              ],
              note: allowed || reminders.on.isEmpty // not asked yet is not blocked
                  ? "Skipped on days you've already logged it. Workout reminders follow your plan days."
                  : 'Turn on in Android settings to get reminders.',
            ),
          if (hc != null && hc.status != HcStatus.unsupported)
            InfoSection(
              'Connected apps',
              [InfoItem('Health Connect', _hcText(hc), onTap: () => context.go('/body'))],
              note: 'Watches and other fitness apps sync through Health Connect.',
            ),
          InfoSection(
            'General',
            [
              InfoItem('Time zone', zone),
              if (zoneDiffers)
                InfoItem('Use phone time zone', device, highlight: true, onTap: () => _useDeviceZone(device), action: 'Change'),
            ],
            note: 'Days, streaks and the Monday quest reset follow this time zone.',
          ),
          InfoSection('Privacy', [
            InfoItem('What the AI sees', '', onTap: () => _aiSheet(context)),
            InfoItem('Privacy policy', '', onTap: () => _open(privacyUrl)),
            InfoItem('Terms of use', '', onTap: () => _open(termsUrl)),
          ]),
          InfoSection(
            'About',
            [
              InfoItem('Version', _version ?? '—'),
              InfoItem('Send feedback', '', onTap: _feedback),
              InfoItem('Licences', '', onTap: () => showLicensePage(context: context, applicationName: 'QuestFit', applicationVersion: _version)),
            ],
            note: 'Estimates, not medical advice.',
          ),
          const SizedBox(height: 22),
          GlassButton(
            label: _working == 'out' ? 'Signing out…' : 'Sign out',
            onPressed: _working != null ? null : () => _busy('out', _signOut),
          ),
          const SizedBox(height: 10),
          Semantics(
            liveRegion: _working == 'delete',
            child: GlassButton(
              label: _working == 'delete' ? 'Deleting your account…' : 'Delete account and data',
              danger: true,
              onPressed: _working != null ? null : () => _confirmDelete(context, ref, (run) => _busy('delete', run)),
            ),
          ),
        ],
      ),
    );
  }
}

void _aiSheet(BuildContext context) => showGlassSheet<void>(
  context,
  builder: (c) {
    final text = Theme.of(c).textTheme;
    Widget line(String s) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(s, style: text.bodyMedium?.copyWith(color: Q.textSecondary)),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(header: true, child: Text('What the AI sees', style: text.titleLarge)),
          const SizedBox(height: 12),
          line('Meal photos and the text you type for a meal, to estimate its nutrition.'),
          line('The workout text you type or speak, to turn it into sets.'),
          line('For quests and summaries: numbers only, from your food, workouts, water, weight and sleep (sleep from Health Connect included).'),
          line('Never your steps or active calories, your name or your email.'),
          line('Requests go through our server to the AI provider (Groq or Google Gemini). Nothing goes from your phone to the AI directly.'),
          const SizedBox(height: 8),
          GlassButton(label: 'Close', onPressed: () => Navigator.pop(c)),
        ],
      ),
    );
  },
);

/// [busy] wraps the network part, after the user confirmed, so the button shows progress.
Future<void> _confirmDelete(BuildContext context, WidgetRef ref, Future<void> Function(Future<void> Function()) busy) async {
  final renewing = ref.read(proStatusProvider).value?.autoRenewing ?? false;
  final ok = await showGlassConfirm(
    context,
    title: 'Delete your account?',
    message: "This permanently removes your profile, logs and photos. It can't be undone."
        '${renewing ? ' Your QuestFit Pro renewal in Google Play is cancelled too.' : ''}',
    confirmLabel: 'Delete everything',
    cancelLabel: 'Keep my account',
    icon: Icons.warning_amber_rounded,
    danger: true,
  );
  if (!ok || !context.mounted) return;
  await busy(() => _delete(context, ref));
}

Future<void> _delete(BuildContext context, WidgetRef ref) async {
  try {
    await ref.read(authRepositoryProvider).deleteAccount();
    if (context.mounted) context.go('/sign-in');
  } on FunctionException catch (e) {
    final d = e.details;
    final msg = d is Map && d['error'] is Map ? (d['error'] as Map)['message'] as String? : null;
    if (context.mounted) {
      showGlassToast(
        ScaffoldMessenger.of(context),
        msg ?? "We couldn't delete your account. Check your connection and try again.",
        icon: Icons.error_outline,
        action: e.status == 409 ? 'Google Play' : null,
        onAction: () => openManage(context),
      );
    }
  } catch (_) {
    if (context.mounted) {
      showGlassToast(ScaffoldMessenger.of(context), "We couldn't delete your account. Check your connection and try again.", icon: Icons.error_outline);
    }
  }
}
