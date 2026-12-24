import 'package:flutter_test/flutter_test.dart';
import 'package:questfit/features/food/domain/meal.dart';
import 'package:questfit/features/quests/data/quest_repository.dart';
import 'package:questfit/features/quests/domain/gamification.dart';
import 'package:questfit/features/widgets/data/widget_sync.dart';

void main() {
  test('widget data: today, targets, streak, meals and trained days; never weight or calories', () {
    final week = DateTime(2026, 12, 21);
    Quest q(int slot) => Quest(
      weekStart: week, slot: slot, kind: QuestKind.protein, target: 4, last: 0, why: '', freeze: false, createdDay: week,
    );
    final g = Gamification(
      streak: const StreakResult(current: 5, best: 9, held: 0, frozenDays: []),
      week: week,
      quests: [q(0), q(1)],
      progress: {
        0: QuestProgress(label: '4 / 4', fraction: 1, completedOn: week),
        1: const QuestProgress(label: '1 / 4', fraction: 0.25),
      },
      badges: const {},
      today: DayTotal(day: week, logged: true, meals: 2, kcal: 1500, proteinG: 61.6, waterMl: 1200),
      trainedDays: {DateTime(2026, 11, 30), DateTime.now().copyWith(day: 2), DateTime.now().copyWith(day: 1)},
    );
    Meal meal(int h, String name) => Meal(id: '$h', eatenAt: DateTime(2026, 12, 21, h), items: [FoodItem(name: name, grams: 100, kcal: 100, proteinG: 1, carbsG: 1, fatG: 1)]);
    final d = widgetData(g, 'Asia/Kolkata', 120, 2500, [meal(8, 'Oats'), meal(13, 'Dal\nrice')]);
    expect(d['protein'], 62);
    expect(d['water_ml'], 1200);
    expect(d['streak'], 5);
    expect((d['meals'] as String).split('\n').map((l) => l.split('|')[1]), ['Dal rice', 'Oats']); // newest first
    expect((d['trained'] as String).split(',').toSet(), {'1', '2'}); // this month only
    expect(d.keys.where((k) => k.contains('kcal') || k.contains('weight') || k.contains('calor')), isEmpty);
    expect(d['day'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
  });
}
