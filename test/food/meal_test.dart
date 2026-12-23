import 'package:flutter_test/flutter_test.dart';
import 'package:questfit/features/food/domain/meal.dart';

void main() {
  const roti = FoodItem(name: 'Roti', grams: 100, kcal: 300, proteinG: 10, carbsG: 50, fatG: 6);

  test('grams rescale every nutrient proportionally', () {
    final r = roti.withGrams(50);
    expect([r.grams, r.kcal, r.proteinG, r.carbsG, r.fatG], [50, 150, 5, 25, 3]);
  });

  test('hand-edited and manual items do not rescale', () {
    expect(roti.copyWith(edited: true).withGrams(200).kcal, 300);
  });

  test('zero grams keeps the old numbers', () {
    final r = roti.withGrams(0);
    expect(r.grams, 0);
    expect(r.kcal, 300);
  });

  test('totals add up and uuid looks like a v4', () {
    final t = totalsOf([roti, roti.withGrams(50)]);
    expect([t.kcal, t.proteinG], [450, 15]);
    expect(newUuid(), matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
  });
}
