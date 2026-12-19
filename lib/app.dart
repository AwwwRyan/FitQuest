import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/env.dart';
import 'core/router.dart';
import 'core/theme/theme.dart';
import 'core/theme/tokens.dart';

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
    return MaterialApp.router(
      title: 'QuestFit',
      theme: buildTheme(),
      debugShowCheckedModeBanner: false,
      routerConfig: ref.watch(routerProvider),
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
