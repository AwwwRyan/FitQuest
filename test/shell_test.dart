import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:questfit/core/shell/app_shell.dart';
import 'package:questfit/core/theme/theme.dart';
import 'package:questfit/features/body/presentation/body_screen.dart';
import 'package:questfit/features/home/presentation/home_screen.dart';
import 'package:questfit/core/widgets/glass.dart';
import 'package:questfit/features/profile/data/profile_repository.dart';
import 'package:questfit/features/profile/domain/profile.dart';
import 'package:questfit/features/profile/domain/targets.dart';
import 'package:questfit/features/profile/presentation/profile_form_screen.dart';
import 'package:questfit/features/profile/presentation/profile_screen.dart';
import 'package:questfit/features/progress/presentation/progress_screen.dart';
import 'package:questfit/features/quests/presentation/quests_screen.dart';
import 'package:questfit/features/settings/presentation/settings_screen.dart';
import 'package:questfit/features/auth/data/auth_repository.dart';
import 'package:questfit/core/time.dart';

final _profile = Profile(
  id: 'u1',
  displayName: 'Aryan',
  sex: Sex.male,
  dateOfBirth: DateTime(1995, 6, 15),
  heightCm: 175,
  activityLevel: ActivityLevel.moderate,
  goal: Goal.maintain,
  timezone: 'Asia/Kolkata',
);

Targets _targets() => calculateTargets(
  sex: Sex.male,
  dateOfBirth: DateTime(1995, 6, 15),
  today: todayIn('Asia/Kolkata'),
  heightCm: 175,
  weightKg: 75,
  activity: ActivityLevel.moderate,
  goal: Goal.maintain,
);

final _overrides = [
  authSessionProvider.overrideWith((ref) => Stream.value(null)),
  profileProvider.overrideWith((ref) async => _profile),
  latestWeightProvider.overrideWith((ref) async => 75.0),
];

/// Providers are loaded first, as the router guarantees in the real app.
Future<Widget> _app(Widget home) async {
  final c = ProviderContainer(overrides: _overrides);
  addTearDown(c.dispose);
  await c.read(profileProvider.future);
  await c.read(latestWeightProvider.future);
  return UncontrolledProviderScope(
    container: c,
    child: MaterialApp(theme: buildTheme(), home: home),
  );
}

Widget _shellApp() {
  final router = GoRouter(
    initialLocation: '/home',
    routes: [
      GoRoute(
        path: '/log-workout',
        builder: (_, _) => const Scaffold(body: Text('workout screen')),
      ),
      GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
      GoRoute(
        path: '/log-food',
        builder: (_, _) => const Scaffold(body: Text('food screen')),
      ),
      StatefulShellRoute(
        builder: (_, _, shell) => AppShell(shell: shell),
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
  return ProviderScope(
    overrides: _overrides,
    child: MaterialApp.router(theme: buildTheme(), routerConfig: router),
  );
}

void main() {
  testWidgets('Home shows the calorie target from the profile', (t) async {
    await t.pumpWidget(_shellApp());
    await t.pumpAndSettle();
    expect(find.text('Hi, Aryan'), findsOneWidget);
    expect(find.text('${_targets().kcal}'), findsOneWidget);
    expect(find.text('Log workout'), findsWidgets);
  });

  testWidgets('bottom bar switches tabs and the + fans out Workout and Food', (t) async {
    await t.pumpWidget(_shellApp());
    await t.pumpAndSettle();

    await t.tap(find.bySemanticsLabel('Quests'));
    await t.pumpAndSettle();
    expect(find.text('— / 3'), findsOneWidget); // signed out: no game state

    await t.tap(find.bySemanticsLabel('Progress'));
    await t.pumpAndSettle();
    expect(find.text('Personal records'), findsOneWidget);

    await t.tap(find.bySemanticsLabel('Body'));
    await t.pumpAndSettle();
    expect(find.text('Water, sleep and weight in one place'), findsOneWidget);

    await t.tap(find.bySemanticsLabel('Quick add'));
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel('Close quick add'), findsOneWidget);
    await t.tap(find.byIcon(Icons.restaurant));
    await t.pumpAndSettle();
    expect(find.text('food screen'), findsOneWidget);
  });

  testWidgets('back goes to Home, then needs a second press to close the app', (t) async {
    final calls = <String>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (m) async {
      calls.add(m.method == 'SystemNavigator.setFrameworkHandlesBack' ? 'handlesBack:${m.arguments}' : m.method);
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpWidget(_shellApp());
    await t.pumpAndSettle();

    await t.tap(find.bySemanticsLabel('Body'));
    await t.pumpAndSettle();
    // Android (predictive back) sends Back to Flutter only while the last report says it handles it.
    expect(calls.lastWhere((c) => c.startsWith('handlesBack')), 'handlesBack:true');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Hi, Aryan'), findsOneWidget);
    expect(calls, isNot(contains('SystemNavigator.pop')));

    await t.binding.handlePopRoute();
    await t.pump();
    expect(find.text('Press back again to close the app'), findsOneWidget);
    expect(calls, isNot(contains('SystemNavigator.pop')));

    await t.binding.handlePopRoute();
    await t.pump();
    expect(calls, contains('SystemNavigator.pop'));
  });

  testWidgets('shell meets tap-target and label guidelines', (t) async {
    final handle = t.ensureSemantics();
    await t.pumpWidget(_shellApp());
    await t.pumpAndSettle();
    await expectLater(t, meetsGuideline(androidTapTargetGuideline));
    await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('profile form previews the same targets as the calculator', (t) async {
    await t.pumpWidget(await _app(const ProfileFormScreen(editing: true)));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Your daily targets'), 300, scrollable: find.byType(Scrollable).first);
    final k = _targets();
    expect(find.text('${k.kcal}'), findsOneWidget);
    expect(find.text('${k.proteinG} g'), findsOneWidget);
    expect(find.text(litres(k.waterMl)), findsOneWidget);
    expect(find.textContaining('not medical advice'), findsOneWidget);
  });

  testWidgets('profile screen shows the saved profile and targets', (t) async {
    await t.pumpWidget(await _app(const ProfileScreen()));
    await t.pumpAndSettle();
    final k = _targets();
    expect(find.text('Aryan'), findsOneWidget);
    expect(find.text('175 cm'), findsOneWidget);
    expect(find.text('75 kg'), findsOneWidget);
    expect(find.text('${k.proteinG} g'), findsOneWidget);
    expect(find.text(litres(k.waterMl)), findsOneWidget);
    expect(find.bySemanticsLabel('Settings'), findsOneWidget);
  });

  testWidgets('settings: delete account asks first; time zone shown', (t) async {
    await t.pumpWidget(await _app(const SettingsScreen()));
    await t.pumpAndSettle();
    expect(find.text('Asia/Kolkata'), findsWidgets);
    await t.scrollUntilVisible(find.text('Delete account and data'), 300, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.tap(find.text('Delete account and data'));
    await t.pumpAndSettle();
    expect(find.text('Delete your account?'), findsOneWidget);
    await t.tap(find.text('Keep my account'));
    await t.pumpAndSettle();
    expect(find.text('Delete your account?'), findsNothing);
  });

  testWidgets('settings screen meets tap-target and label guidelines', (t) async {
    final handle = t.ensureSemantics();
    await t.pumpWidget(await _app(const SettingsScreen()));
    await t.pumpAndSettle();
    await expectLater(t, meetsGuideline(androidTapTargetGuideline));
    await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('profile screen meets tap-target and label guidelines', (t) async {
    final handle = t.ensureSemantics();
    await t.pumpWidget(await _app(const ProfileScreen()));
    await t.pumpAndSettle();
    await expectLater(t, meetsGuideline(androidTapTargetGuideline));
    await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('Home avatar opens the profile', (t) async {
    await t.pumpWidget(_shellApp());
    await t.pumpAndSettle();
    await t.tap(find.byType(Avatar));
    await t.pumpAndSettle();
    expect(find.text('Goals and targets'), findsOneWidget);
  });

  testWidgets('profile form rejects an out-of-range height', (t) async {
    await t.pumpWidget(await _app(const ProfileFormScreen(editing: true)));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField).at(1), '20');
    await t.pumpAndSettle();
    expect(find.text('Between 100 and 250 cm'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Your daily targets'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Fill in the details above to see them.'), findsOneWidget);
  });

  test('quest reset countdown counts days to Monday', () {
    expect(resetCountdown('Asia/Kolkata'), matches(RegExp(r'^new set in (\d+d \d+h|\d+h \d+m|\d+m)$')));
  });
}
