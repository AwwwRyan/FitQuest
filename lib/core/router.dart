import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../features/quests/presentation/game_listener.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/auth/presentation/sign_in_screen.dart';
import '../features/body/presentation/body_screen.dart';
import '../features/food/presentation/log_food_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/profile/data/profile_repository.dart';
import '../features/profile/presentation/profile_form_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/progress/presentation/food_over_time_screen.dart';
import '../features/progress/presentation/progress_screen.dart';
import '../features/quests/presentation/quests_screen.dart';
import '../features/workout/domain/workout.dart' show WorkoutPrefill;
import '../features/workout/presentation/log_workout_screen.dart';
import '../features/workout/presentation/plan_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/pro/data/pro_repository.dart';
import '../features/pro/presentation/pro_screen.dart';
import 'shell/app_shell.dart';
import 'widgets/logo.dart';
import 'widgets/motion.dart';
import 'theme/tokens.dart';

part 'router.g.dart';

/// Screens opened from the + rise from the bottom and fade in, like the fan-out they come from.
CustomTransitionPage<void> _rise(GoRouterState state, Widget child) => CustomTransitionPage<void>(
  key: state.pageKey,
  child: child,
  transitionDuration: const Duration(milliseconds: 380),
  reverseTransitionDuration: const Duration(milliseconds: 280),
  transitionsBuilder: (context, animation, _, child) {
    if (reducedMotion(context)) return child;
    final t = CurvedAnimation(parent: animation, curve: motionCurve, reverseCurve: Curves.easeInCubic);
    return FadeTransition(
      opacity: t,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.06), end: Offset.zero).animate(t),
        child: child,
      ),
    );
  },
);

/// Shown until the session, profile and weight have loaded, so Home never opens empty.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Q.bg,
    body: Center(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: reducedMotion(context) ? 1 : 0, end: 1),
        duration: const Duration(milliseconds: 600),
        curve: motionCurve,
        builder: (_, v, child) => Opacity(
          opacity: v,
          child: Transform.scale(scale: 0.92 + 0.08 * v, child: child),
        ),
        child: const LogoLockup(),
      ),
    ),
  );
}

@Riverpod(keepAlive: true)
GoRouter router(Ref ref) {
  // Re-run redirects whenever auth or profile state changes.
  final refresh = ValueNotifier(0);
  ref.listen(authSessionProvider, (_, _) => refresh.value++);
  ref.listen(profileProvider, (_, _) => refresh.value++);
  ref.listen(latestWeightProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      // First load only: a refresh keeps its value, so saving a profile never bounces to splash.
      bool first(AsyncValue v) => !v.hasValue && !v.hasError;
      final session = ref.read(authSessionProvider);
      if (first(session)) return loc == '/splash' ? null : '/splash';
      if (session.value == null) return loc == '/sign-in' ? null : '/sign-in';

      // Stay on splash until the profile and weight (needed for today's targets) are in.
      final profile = ref.read(profileProvider);
      if (first(profile) || first(ref.read(latestWeightProvider))) {
        return loc == '/splash' ? null : '/splash';
      }
      if (profile.value == null) return loc == '/onboarding' ? null : '/onboarding';
      if (loc == '/sign-in' || loc == '/onboarding' || loc == '/splash') return '/home';
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/sign-in', builder: (_, _) => const SignInScreen()),
      GoRoute(path: '/onboarding', builder: (_, _) => const ProfileFormScreen()),
      GoRoute(
        path: '/profile',
        pageBuilder: (_, s) => _rise(s, const ProfileScreen()),
        routes: [GoRoute(path: 'edit', pageBuilder: (_, s) => _rise(s, const ProfileFormScreen(editing: true)))],
      ),
      GoRoute(
        path: '/log-workout',
        pageBuilder: (_, s) => _rise(s, LogWorkoutScreen(prefill: s.extra as WorkoutPrefill?)),
      ),
      GoRoute(path: '/plan', pageBuilder: (_, s) => _rise(s, const PlanScreen())),
      GoRoute(path: '/settings', pageBuilder: (_, s) => _rise(s, const SettingsScreen())),
      GoRoute(path: '/pro', pageBuilder: (_, s) => _rise(s, const ProScreen())),
      GoRoute(path: '/progress/food', pageBuilder: (_, s) => _rise(s, const FoodOverTimeScreen())),
      GoRoute(path: '/log-food', pageBuilder: (_, s) => _rise(s, const LogFoodScreen())),
      StatefulShellRoute(
        // The Play purchase listener lives as long as the signed-in shell (D-117).
        builder: (_, _, shell) => Consumer(
          builder: (_, ref, child) {
            ref.watch(proPurchaseProvider);
            return child!;
          },
          child: GameListener(child: AppShell(shell: shell)),
        ),
        navigatorContainerBuilder: tabContainer,
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: '/home', builder: (_, _) => const HomeScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/body', builder: (_, _) => const BodyScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/quests', builder: (_, _) => const QuestsScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/progress', builder: (_, _) => const ProgressScreen())],
          ),
        ],
      ),
    ],
  );
}
