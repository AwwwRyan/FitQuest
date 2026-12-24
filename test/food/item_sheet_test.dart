import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:questfit/core/theme/theme.dart';
import 'package:questfit/features/food/domain/meal.dart';
import 'package:questfit/features/food/presentation/log_food_screen.dart';

Future<void> _open(WidgetTester t, FoodItem item) => t.pumpWidget(
  MaterialApp(
    theme: buildTheme(),
    home: Scaffold(body: ItemSheet(item: item, isNew: false)),
  ),
);

/// Types into the grams field one keystroke at a time, as a person does.
Future<void> _typeGrams(WidgetTester t, String value) async {
  final grams = find.widgetWithText(TextField, 'Grams');
  await t.enterText(grams, '');
  for (var i = 1; i <= value.length; i++) {
    await t.enterText(grams, value.substring(0, i));
  }
  await t.pump();
}

String _field(WidgetTester t, String label) =>
    t.widget<TextField>(find.widgetWithText(TextField, label)).controller!.text;

void main() {
  const chicken = FoodItem(name: 'Chicken', grams: 100, kcal: 165, proteinG: 31, carbsG: 0, fatG: 3.6);

  testWidgets('grams typed digit by digit scale from the original item, not from "1" and "15"', (t) async {
    await _open(t, chicken);
    await _typeGrams(t, '150');
    expect(_field(t, 'kcal'), '247.5');
    expect(_field(t, 'Protein g'), '46.5');
    expect(_field(t, 'Fat g'), '5.4'); // 3.6 x 1.5; was 0 when each keystroke rescaled the last
  });

  testWidgets('clearing grams brings the old numbers back', (t) async {
    await _open(t, chicken);
    await _typeGrams(t, '15');
    await t.enterText(find.widgetWithText(TextField, 'Grams'), '');
    await t.pump();
    expect(_field(t, 'kcal'), '165');
    expect(find.text('Enter grams above 0'), findsOneWidget);
  });

  testWidgets('an item that came back at 0 g never rescales', (t) async {
    await _open(t, const FoodItem(name: 'Sauce', grams: 0, kcal: 300, proteinG: 2, carbsG: 20, fatG: 25));
    await _typeGrams(t, '150');
    expect(_field(t, 'kcal'), '300');
  });

  testWidgets('values past the table limits show an error and block Done', (t) async {
    await _open(t, const FoodItem(name: 'Oil', grams: 100, kcal: 400, proteinG: 0, carbsG: 0, fatG: 45));
    await _typeGrams(t, '1500'); // 6000 kcal
    expect(find.text('Max 5000'), findsOneWidget);
    final done = find.ancestor(of: find.text('Done'), matching: find.byType(Semantics)).first;
    expect(t.widget<Semantics>(done).properties.enabled, isFalse);
  });
}
