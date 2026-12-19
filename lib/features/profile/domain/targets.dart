// Pure target calculator. Rules and reasons: docs/CALCULATIONS.md.
import 'package:json_annotation/json_annotation.dart';

enum Sex { male, female }

@JsonEnum(fieldRename: FieldRename.snake) // DB values: very_active
enum ActivityLevel {
  sedentary(1.2),
  light(1.375),
  moderate(1.55),
  active(1.725),
  veryActive(1.9);

  const ActivityLevel(this.multiplier);
  final double multiplier;
}

enum Goal {
  lose(-500),
  maintain(0),
  gain(250);

  const Goal(this.adjustmentKcal);
  final int adjustmentKcal;
}

/// Bounds shared with the profile form. Inclusive.
const minHeightCm = 100.0, maxHeightCm = 250.0;
const minWeightKg = 30.0, maxWeightKg = 300.0;
const minAge = 18, maxAge = 100; // confirmed: D-045
const _bmiGuard = 18.5; // confirmed: D-045
const _maxProteinG = 250.0;

class InvalidTargetInput implements Exception {
  const InvalidTargetInput(this.field);
  final String field;
  @override
  String toString() => 'InvalidTargetInput($field)';
}

class Targets {
  const Targets({
    required this.kcal,
    required this.proteinG,
    required this.waterMl,
    required this.bmr,
    required this.tdee,
    required this.floorApplied,
    required this.adjustmentOverridden,
  });
  final int kcal;
  final int proteinG;
  final int waterMl;
  final double bmr;
  final double tdee;
  final bool floorApplied;
  final bool adjustmentOverridden;
}

/// Whole years between [dob] and [today]; only y/m/d are read.
/// A Feb 29 birthday is reached on Mar 1 in non-leap years.
int ageOn(DateTime dob, DateTime today) {
  final birthdayPassed =
      today.month > dob.month ||
      (today.month == dob.month && today.day >= dob.day);
  return today.year - dob.year - (birthdayPassed ? 0 : 1);
}

int _roundHalfUp(double x, int step) =>
    ((x / step + 0.5 + 1e-9).floor()) * step;

Targets calculateTargets({
  required Sex sex,
  required DateTime dateOfBirth,
  required DateTime today,
  required double heightCm,
  required double weightKg,
  required ActivityLevel activity,
  required Goal goal,
}) {
  if (!(heightCm >= minHeightCm && heightCm <= maxHeightCm)) {
    throw const InvalidTargetInput('heightCm');
  }
  if (!(weightKg >= minWeightKg && weightKg <= maxWeightKg)) {
    throw const InvalidTargetInput('weightKg');
  }
  final age = ageOn(dateOfBirth, today);
  if (age < minAge || age > maxAge) throw const InvalidTargetInput('dateOfBirth');

  final bmr =
      10 * weightKg + 6.25 * heightCm - 5 * age + (sex == Sex.male ? 5 : -161);
  final tdee = bmr * activity.multiplier;

  final heightM = heightCm / 100;
  final tooLean = weightKg / (heightM * heightM) < _bmiGuard;
  final overridden = goal == Goal.lose && tooLean;
  final adjustment = overridden ? 0 : goal.adjustmentKcal;

  final raw = tdee + adjustment;
  final floor = sex == Sex.male ? 1500 : 1200;
  final floorApplied = raw < floor;

  return Targets(
    kcal: _roundHalfUp(floorApplied ? floor.toDouble() : raw, 10),
    proteinG: _roundHalfUp(1.8 * weightKg, 5).clamp(0, _maxProteinG.toInt()),
    // 35 ml per kg, nearest 250 ml; independent of goal and calories (D-057).
    waterMl: _roundHalfUp(35 * weightKg, 250),
    bmr: bmr,
    tdee: tdee,
    floorApplied: floorApplied,
    adjustmentOverridden: overridden,
  );
}

/// 2500 -> "2.5 L", 3000 -> "3 L".
String litres(int ml) => '${(ml / 1000).toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')} L';
