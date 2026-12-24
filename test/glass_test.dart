import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:questfit/core/theme/theme.dart';
import 'package:questfit/core/widgets/glass.dart';

Widget _host(Widget child, {bool reduced = false}) => MaterialApp(
  theme: buildTheme(),
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduced),
    child: Scaffold(
      body: Center(child: SizedBox(width: 300, child: child)),
    ),
  ),
);

class _Seg extends StatefulWidget {
  const _Seg();
  @override
  State<_Seg> createState() => _SegState();
}

class _SegState extends State<_Seg> {
  int v = 0;
  @override
  Widget build(BuildContext context) => GlassSegmentedControl<int>(
    semanticLabel: 'Range',
    options: const [GlassOption(0, 'Week'), GlassOption(1, 'Month'), GlassOption(2, 'Year')],
    selected: v,
    onChanged: (x) => setState(() => v = x),
  );
}

double _pillLeft(WidgetTester t) {
  final p = t.widget<AnimatedPositioned>(find.byType(AnimatedPositioned).first);
  return p.left!;
}

void main() {
  testWidgets('segmented control: tapping selects and slides the pill with the spring curve', (t) async {
    await t.pumpWidget(_host(const _Seg()));
    final start = _pillLeft(t);
    await t.tap(find.text('Year'));
    await t.pump();
    final p = t.widget<AnimatedPositioned>(find.byType(AnimatedPositioned).first);
    expect(p.left, greaterThan(start));
    expect(p.duration, pillDuration);
    expect(p.curve, pillCurve);
    await t.pumpAndSettle();
    final sem = t.getSemantics(find.bySemanticsLabel('Year'));
    expect(sem.flagsCollection.isSelected, isNotNull);
  });

  testWidgets('segmented control: reduced motion makes the slide instant', (t) async {
    await t.pumpWidget(_host(const _Seg(), reduced: true));
    await t.tap(find.text('Month'));
    await t.pump();
    final p = t.widget<AnimatedPositioned>(find.byType(AnimatedPositioned).first);
    expect(p.duration, Duration.zero);
  });

  testWidgets('nav bar: tab tap reports its index; icon scales up; reduced motion is instant', (t) async {
    var index = 0;
    late StateSetter set;
    Widget build(bool reduced) => _host(
      StatefulBuilder(
        builder: (context, s) {
          set = s;
          return GlassNavBar(
            items: const [
              GlassNavItem('Home', Icons.home),
              GlassNavItem('Body', Icons.favorite),
              GlassNavItem('Quests', Icons.flag),
              GlassNavItem('Progress', Icons.show_chart),
            ],
            index: index,
            onTap: (i) => set(() => index = i),
          );
        },
      ),
      reduced: reduced,
    );
    await t.pumpWidget(build(false));
    await t.tap(find.text('Quests'));
    await t.pumpAndSettle();
    expect(index, 2);
    final scales = t.widgetList<AnimatedScale>(find.byType(AnimatedScale)).map((s) => s.scale).toList();
    expect(scales.where((s) => s == 1.08).length, 1); // only the active icon grows

    await t.pumpWidget(build(true));
    final pos = t.widget<AnimatedPositioned>(find.byType(AnimatedPositioned).first);
    expect(pos.duration, Duration.zero);
  });

  testWidgets('glass radio tile: tap selects', (t) async {
    var on = false;
    await t.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (c, s) => GlassRadioTile(
            title: 'Light',
            description: 'Training 1–3 days a week',
            selected: on,
            onTap: () => s(() => on = true),
          ),
        ),
      ),
    );
    await t.tap(find.text('Light'));
    await t.pumpAndSettle();
    expect(on, isTrue);
  });
}
