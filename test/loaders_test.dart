import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:questfit/core/widgets/glass.dart';
import 'package:questfit/core/widgets/loaders.dart';

Widget _app(Widget child, {bool still = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: still),
    child: Scaffold(body: child),
  ),
);

const _steps = ['Send', 'Analyse', 'Ready'];

void main() {
  testWidgets('progress eases within the active step and never fakes done', (t) async {
    await t.pumpWidget(_app(const StepLoader(title: 'Analysing', steps: _steps, step: 1, phrases: ['a…', 'b…'])));
    expect(find.text('33%'), findsOneWidget); // starts at step/n
    await t.pump(const Duration(seconds: 30));
    // eases toward the step's end (66 %) but stops short of it
    final bar = t.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator));
    expect(bar.value, greaterThan(0.6));
    expect(bar.value, lessThan(2 / 3));
    expect(find.byIcon(Icons.check), findsOneWidget); // step 0 is done

    await t.pumpWidget(_app(const StepLoader(title: 'Analysing', steps: _steps, step: 3)));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('100%'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsNWidgets(3));
  });

  testWidgets('phrases rotate, but not under reduced motion', (t) async {
    const w = StepLoader(title: 'T', steps: _steps, step: 0, phrases: ['first…', 'second…']);
    await t.pumpWidget(_app(w));
    expect(find.text('first…'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 2100));
    expect(find.text('second…'), findsOneWidget);

    await t.pumpWidget(_app(w, still: true));
    await t.pump(const Duration(seconds: 5));
    expect(find.text('first…'), findsOneWidget);
    expect(find.text('0%'), findsOneWidget); // no easing either
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('announces title, percent and active step', (t) async {
    final h = t.ensureSemantics();
    await t.pumpWidget(_app(const StepLoader(title: 'Analysing your meal', steps: _steps, step: 0), still: true));
    expect(find.bySemanticsLabel('Analysing your meal, 0%. Send'), findsOneWidget);
    h.dispose();
  });

  testWidgets('skeleton list is one labelled node and settles under reduced motion', (t) async {
    final h = t.ensureSemantics();
    await t.pumpWidget(_app(const SkeletonList(label: 'Loading your recent logs'), still: true));
    await t.pumpAndSettle(); // would time out if the shimmer kept looping
    expect(find.bySemanticsLabel('Loading your recent logs'), findsOneWidget);
    expect(find.byType(SkeletonRow), findsNWidgets(3));
    h.dispose();
  });

  testWidgets('a busy button says what it is doing, ignores taps, and is still under reduced motion', (t) async {
    final h = t.ensureSemantics();
    var taps = 0;
    await t.pumpWidget(
      _app(
        GlossyButton(label: 'Save meal', busyLabel: 'Saving meal', busy: true, onPressed: () => taps++),
        still: true,
      ),
    );
    await t.pumpAndSettle(); // would time out if the dots kept animating
    expect(find.bySemanticsLabel('Saving meal'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await t.tap(find.text('Saving meal'));
    expect(taps, 0);
    h.dispose();
  });
}
