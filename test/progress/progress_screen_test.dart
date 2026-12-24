import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:questfit/core/theme/theme.dart';
import 'package:questfit/core/theme/tokens.dart';
import 'package:questfit/features/auth/data/auth_repository.dart';
import 'package:questfit/features/progress/data/progress_repository.dart';
import 'package:questfit/features/progress/domain/progress.dart';
import 'package:questfit/features/progress/presentation/progress_screen.dart';
import 'package:questfit/features/quests/domain/gamification.dart';

import '../a11y_test.dart' as a11y show sampleProgress, samplePrs;

ProgressData _withPrevious(ProgressData d, List<DayTotal> prev, {List<DayTotal>? current}) => ProgressData(
  range: d.range,
  today: d.today,
  period: d.period,
  comparison: d.comparison,
  current: current ?? d.current,
  previous: prev,
  grid: d.grid,
  weights: d.weights,
);

Future<void> _pump(WidgetTester t, ProgressData Function(ProgressRange) data) async {
  t.view.physicalSize = const Size(1080, 6400);
  t.view.devicePixelRatio = 2.75;
  addTearDown(t.view.reset);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const Scaffold(body: ProgressScreen()),
      ),
      GoRoute(path: '/progress/food', builder: (_, _) => const Text('food screen')),
    ],
  );
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        authSessionProvider.overrideWith((ref) => Stream.value(null)),
        progressProvider.overrideWith((ref, r) async => data(r)),
        personalRecordsProvider.overrideWith((ref) async => a11y.samplePrs),
        progressSummaryProvider.overrideWith((ref, r) async => null),
      ],
      child: MaterialApp.router(theme: buildTheme(), routerConfig: router),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('change lines show against a logged previous period', (t) async {
    await _pump(t, a11y.sampleProgress);
    expect(find.text('Changes vs last week'), findsOneWidget);
  });

  testWidgets('change lines hide when the previous period has nothing logged', (t) async {
    await _pump(t, (r) {
      final d = a11y.sampleProgress(r);
      return _withPrevious(d, [for (final x in d.previous) DayTotal(day: x.day)]);
    });
    expect(find.textContaining('days ·'), findsNothing); // protein: count only, no change
    expect(find.textContaining('nights ·'), findsNothing); // sleep: count only, no change
  });

  testWidgets('AI button is disabled with a hint when nothing is logged', (t) async {
    await _pump(t, (r) {
      final d = a11y.sampleProgress(r);
      return _withPrevious(d, d.previous, current: [for (final x in d.current) DayTotal(day: x.day)]);
    });
    expect(find.text('Log something first.'), findsOneWidget);
    expect(find.text('Nothing logged this week yet.'), findsOneWidget);
    final btn = t.widget<Semantics>(
      find.ancestor(of: find.text('Summarise this week with AI'), matching: find.byType(Semantics)).first,
    );
    expect(btn.properties.enabled, isFalse);
  });

  testWidgets('the food row opens Food over time; the AI note names what is sent', (t) async {
    await _pump(t, a11y.sampleProgress);
    expect(find.text('Uses your food, workouts, water, weight and sleep. Never steps.'), findsOneWidget);
    await t.tap(find.text('Food over time'));
    await t.pumpAndSettle();
    expect(find.text('food screen'), findsOneWidget);
  });

  testWidgets('switching range keeps the last range on screen while the new one loads', (t) async {
    final month = Completer<ProgressData>();
    await _pump(t, a11y.sampleProgress);
    final container = ProviderScope.containerOf(t.element(find.byType(ProgressScreen)));
    container.updateOverrides([
      authSessionProvider.overrideWith((ref) => Stream.value(null)),
      progressProvider.overrideWith(
        (ref, r) => r == ProgressRange.month ? month.future : Future.value(a11y.sampleProgress(r)),
      ),
      personalRecordsProvider.overrideWith((ref) async => a11y.samplePrs),
      progressSummaryProvider.overrideWith((ref, r) async => null),
    ]);
    await t.tap(find.text('Month'));
    await t.pump();
    expect(find.text('Workouts per day'), findsOneWidget); // Week stays, no skeleton
    expect(find.bySemanticsLabel('Loading your progress'), findsNothing);
    month.complete(a11y.sampleProgress(ProgressRange.month));
    await t.pumpAndSettle();
    expect(find.text('Workouts per week'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Workout days this month: \\d+ of 23 days so far')), findsOneWidget);
  });

  testWidgets('Week has no workout days card; the header strip covers it', (t) async {
    await _pump(t, a11y.sampleProgress);
    expect(find.text('Workout days'), findsNothing);
    expect(find.text('Workouts per day'), findsOneWidget);
  });

  testWidgets('a value just under the target line is written inside its bar, others above', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Bars(labels: ['A', 'B'], values: [100, 40], target: 105, semantics: 'x'),
        ),
      ),
    );
    Color? colour(String s) => t.widget<Text>(find.text(s)).style?.color;
    expect(colour('100'), Q.bg); // inside the bar: the line would cross it above
    expect(colour('40'), isNot(Q.bg));
  });

  testWidgets('protein caption counts days with meals out of the finished days', (t) async {
    await _pump(t, a11y.sampleProgress); // Week: Mon 21 (no meals), Tue 22 (meals); today Wed 23 is not finished
    expect(find.textContaining('1 of 2 days'), findsOneWidget);
  });

  testWidgets('weight says its base date; screen readers hear what each change compares with', (t) async {
    await _pump(t, a11y.sampleProgress);
    expect(find.text('−0.2 kg since 10 Dec'), findsOneWidget);
    Finder label(bool Function(String) test) =>
        find.byWidgetPredicate((w) => w is Semantics && test(w.properties.label ?? ''));
    expect(label((l) => l == 'Running 5.2 km +5.2 km vs last week'), findsOneWidget);
    expect(label((l) => l.startsWith('Weight') && l.contains(' vs ')), findsNothing);
  });

  testWidgets('no comparison note when the previous period has nothing logged', (t) async {
    await _pump(t, (r) {
      final d = a11y.sampleProgress(r);
      return _withPrevious(d, [for (final x in d.previous) DayTotal(day: x.day)]);
    });
    expect(find.textContaining('Changes vs'), findsNothing);
    expect(find.textContaining('since 10 Dec'), findsOneWidget); // weight still explains itself
  });
}
