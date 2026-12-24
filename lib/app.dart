import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/env.dart';
import 'core/router.dart';
import 'core/theme/theme.dart';
import 'core/theme/tokens.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/reminders/data/reminder_service.dart';
import 'features/widgets/data/widget_sync.dart';

class QuestFitApp extends ConsumerWidget {
  const QuestFitApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!Env.isConfigured) {
      return MaterialApp(
        title: 'QuestFit',
        theme: buildTheme(),
        debugShowCheckedModeBanner: false,
        home: const _SetupNeeded(),
      );
    }
    // Listened here, not in the tab shell: Riverpod pauses listeners on hidden routes, and the
    // shell is hidden under Settings, where reminders change. Both do nothing while signed out.
    ref.listen(reminderSyncProvider, (_, _) {});
    ref.listen(widgetSyncProvider, (_, _) {});
    // Signed out, deleted or session lost: nothing of the last account stays on the phone (D-115).
    ref.listen(authSessionProvider, (_, s) {
      if (s.hasValue && s.value == null) {
        cancelAllReminders();
        clearWidgets();
      }
    });
    return MaterialApp.router(
      title: 'QuestFit',
      theme: buildTheme(),
      debugShowCheckedModeBanner: false,
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) => Stack(children: [child!, const _StatusBarFade()]),
    );
  }
}

/// Navy fade behind the transparent status bar, over every screen, so scrolled content
/// never sits under the clock and icons. Draw-only: taps pass through.
class _StatusBarFade extends StatelessWidget {
  const _StatusBarFade();

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    if (top == 0) return const SizedBox.shrink();
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: top + 16,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Q.bg.withValues(alpha: 0.96), Q.bg.withValues(alpha: 0.9), Q.bg.withValues(alpha: 0)],
              stops: [0, top / (top + 16), 1],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown only in a build made without --dart-define values (developer error).
class _SetupNeeded extends StatelessWidget {
  const _SetupNeeded();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Setup needed', style: text.headlineMedium),
              const SizedBox(height: 12),
              Text(
                'This build has no Supabase or Google settings. Run it with --dart-define for SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY and GOOGLE_WEB_CLIENT_ID. See docs/SETUP.md.',
                style: text.bodyLarge?.copyWith(color: Q.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
