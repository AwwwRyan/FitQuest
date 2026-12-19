import 'package:flutter_test/flutter_test.dart';
import 'package:questfit/features/profile/domain/targets.dart';

Targets calc({
  Sex sex = Sex.male,
  DateTime? dob,
  DateTime? today,
  double height = 175,
  double weight = 75,
  ActivityLevel activity = ActivityLevel.moderate,
  Goal goal = Goal.maintain,
}) =>
    calculateTargets(
      sex: sex,
      dateOfBirth: dob ?? DateTime(1995, 6, 15),
      today: today ?? DateTime(2025, 6, 15), // exactly 30 on this date
      heightCm: height,
      weightKg: weight,
      activity: activity,
      goal: goal,
    );

void main() {
  test('water is 35 ml per kg to the nearest 250 ml, whatever the goal', () {
    expect(calc(weight: 75).waterMl, 2750); // 2625 -> 2750
    expect(calc(weight: 72).waterMl, 2500); // 2520 -> 2500
    expect(calc(weight: 75, goal: Goal.gain).waterMl, 2750);
    expect(litres(2500), '2.5 L');
    expect(litres(3000), '3 L');
  });

  test('male maintain reference case', () {
    final t = calc();
    expect(t.bmr, closeTo(1698.75, 1e-9));
    expect(t.tdee, closeTo(2633.0625, 1e-9));
    expect(t.kcal, 2630);
    expect(t.proteinG, 135);
    expect(t.floorApplied, false);
    expect(t.adjustmentOverridden, false);
  });

  test('female lose hits floor', () {
    final t = calc(
      sex: Sex.female,
      dob: DateTime(2000, 1, 1),
      today: DateTime(2025, 6, 1),
      height: 160,
      weight: 50,
      activity: ActivityLevel.sedentary,
      goal: Goal.lose,
    );
    expect(t.bmr, closeTo(1214, 1e-9));
    expect(t.tdee, closeTo(1456.8, 1e-9));
    expect(t.kcal, 1200);
    expect(t.floorApplied, true);
    expect(t.proteinG, 90);
    expect(t.adjustmentOverridden, false); // BMI 19.5
  });

  test('gain adds 250', () {
    expect(calc(goal: Goal.gain).kcal, 2880); // 2883.06 -> 2880
  });

  test('male floor is 1500', () {
    final t = calc(
      weight: 60,
      height: 160,
      dob: DateTime(1950, 1, 1),
      today: DateTime(2025, 6, 1),
      activity: ActivityLevel.sedentary,
      goal: Goal.lose,
    );
    expect(t.floorApplied, true);
    expect(t.kcal, 1500);
  });

  test('floorApplied is true only when the unfloored target is below the floor', () {
    final t = calc(
      sex: Sex.female,
      dob: DateTime(1990, 1, 1),
      today: DateTime(2025, 6, 1),
      height: 150,
      weight: 45,
      activity: ActivityLevel.sedentary,
    );
    expect(t.floorApplied, t.tdee < 1200);
    expect(calc().floorApplied, false);
  });

  test('age on birthday boundary', () {
    final dob = DateTime(1995, 6, 15);
    expect(ageOn(dob, DateTime(2025, 6, 14)), 29);
    expect(ageOn(dob, DateTime(2025, 6, 15)), 30);
  });

  test('Feb 29 birthday counts on Mar 1 in non-leap years', () {
    final dob = DateTime(2000, 2, 29);
    expect(ageOn(dob, DateTime(2025, 2, 28)), 24);
    expect(ageOn(dob, DateTime(2025, 3, 1)), 25);
    expect(ageOn(dob, DateTime(2024, 2, 29)), 24);
  });

  test('time of day and UTC offsets are ignored', () {
    final dob = DateTime.utc(1995, 6, 15, 23, 59);
    expect(ageOn(dob, DateTime(2025, 6, 15, 0, 1)), 30);
  });

  test('rounding ties go up, near-ties do not', () {
    // protein = 1.8 * weight. 73.6 kg -> 132.48 -> 130; 73.75 -> 132.75 -> 135.
    expect(calc(weight: 73.6).proteinG, 130);
    expect(calc(weight: 73.75).proteinG, 135);
    // 132.5 exactly (weight 73.6111...) is a tie -> 135.
    expect(calc(weight: 132.5 / 1.8).proteinG, 135);
  });

  test('protein is capped at 250 g', () {
    expect(calc(weight: 300).proteinG, 250);
  });

  test('BMI under 18.5 turns lose into maintain', () {
    final t = calc(height: 180, weight: 55, goal: Goal.lose); // BMI 17.0
    final m = calc(height: 180, weight: 55, goal: Goal.maintain);
    expect(t.adjustmentOverridden, true);
    expect(t.kcal, m.kcal);
  });

  group('validation', () {
    void rejects(void Function() f, String field) => expect(
        f, throwsA(isA<InvalidTargetInput>().having((e) => e.field, 'field', field)));

    test('height bounds are inclusive', () {
      expect(calc(height: minHeightCm).kcal, greaterThan(0));
      expect(calc(height: maxHeightCm).kcal, greaterThan(0));
      rejects(() => calc(height: 99.9), 'heightCm');
      rejects(() => calc(height: 250.1), 'heightCm');
    });
    test('weight bounds are inclusive', () {
      expect(calc(weight: minWeightKg).kcal, greaterThan(0));
      expect(calc(weight: maxWeightKg).kcal, greaterThan(0));
      rejects(() => calc(weight: 29.9), 'weightKg');
      rejects(() => calc(weight: 300.1), 'weightKg');
    });
    test('NaN and infinity rejected', () {
      rejects(() => calc(weight: double.nan), 'weightKg');
      rejects(() => calc(height: double.infinity), 'heightCm');
    });
    test('age bounds use the constants', () {
      final today = DateTime(2025, 6, 15);
      DateTime dobFor(int age) => DateTime(today.year - age, today.month, today.day);
      expect(calc(dob: dobFor(minAge), today: today).kcal, greaterThan(0));
      rejects(() => calc(dob: dobFor(minAge - 1), today: today), 'dateOfBirth');
      rejects(() => calc(dob: dobFor(maxAge + 1), today: today), 'dateOfBirth');
    });
    test('future birth date rejected', () {
      rejects(() => calc(dob: DateTime(2030, 1, 1)), 'dateOfBirth');
    });
  });
}
