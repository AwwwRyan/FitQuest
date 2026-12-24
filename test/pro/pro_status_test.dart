import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:questfit/core/theme/theme.dart';
import 'package:questfit/features/pro/data/pro_repository.dart';
import 'package:questfit/features/pro/presentation/pro_screen.dart';

void main() {
  final now = DateTime.utc(2026, 12, 24, 12);
  String at(Duration d) => now.add(d).toIso8601String();

  test('no rows is free; a live grant is Pro without a Play subscription', () {
    expect(statusFrom([], now).active, false);
    final s = statusFrom([
      {'source': 'grant', 'expires_at': at(const Duration(days: 3)), 'auto_renewing': false},
    ], now);
    expect([s.active, s.play], [true, false]);
  });

  test('a lapsed Play row is not Pro but still offers Manage; the later end wins', () {
    final lapsed = statusFrom([
      {'source': 'play', 'expires_at': at(const Duration(days: -1)), 'auto_renewing': true},
    ], now);
    expect([lapsed.active, lapsed.play, lapsed.autoRenewing], [false, true, false]);

    final both = statusFrom([
      {'source': 'play', 'expires_at': at(const Duration(days: 30)), 'auto_renewing': true},
      {'source': 'grant', 'expires_at': at(const Duration(days: 5)), 'auto_renewing': false},
    ], now);
    expect(both.until, now.add(const Duration(days: 30)));
    expect(both.autoRenewing, true);
  });

  Future<void> openSheet(WidgetTester t, {VoidCallback? onManual}) async {
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Builder(
          builder: (c) => Scaffold(
            body: TextButton(
              onPressed: () => showProSheet(c, onManual: onManual),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('go'));
    await t.pumpAndSettle();
    expect(find.text("You've used this week's free AI tries"), findsOneWidget);
  }

  testWidgets('the free-tries sheet: Log it by hand closes it and switches to manual entry', (t) async {
    var manual = false;
    await openSheet(t, onManual: () => manual = true);
    await t.tap(find.text('Log it by hand'));
    await t.pumpAndSettle();
    expect(find.text("You've used this week's free AI tries"), findsNothing);
    expect(manual, true);
  });

  testWidgets('the free-tries sheet without manual entry (summary) says Not now', (t) async {
    await openSheet(t);
    expect(find.text('Log it by hand'), findsNothing);
    await t.tap(find.text('Not now'));
    await t.pumpAndSettle();
    expect(find.text("You've used this week's free AI tries"), findsNothing);
  });

  test('per-month plan price: whole rupees, cents for small amounts', () {
    expect(perMonth(799 / 3, 'INR'), '₹266');
    expect(perMonth(12.99 / 3, 'USD'), r'$4.33');
  });
}
