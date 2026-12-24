import 'dart:math';

double _r1(double v) => (v * 10).round() / 10;
double _n(Object? v) => (v as num?)?.toDouble() ?? 0;

/// A random v4 UUID. The meal id is needed before saving because the photo path contains it.
String newUuid() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

class FoodItem {
  const FoodItem({
    required this.name,
    this.quantity = '',
    required this.grams,
    required this.kcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    this.fiberG = 0,
    this.confidence,
    this.edited = false,
  });

  final String name;
  final String quantity;
  final double grams, kcal, proteinG, carbsG, fatG, fiberG;
  final String? confidence;

  /// True once a nutrition value was typed by hand, or the item was added by hand (no baseline):
  /// grams edits then stop rescaling (D-012, Q-009).
  final bool edited;

  FoodItem copyWith({
    String? name,
    String? quantity,
    double? grams,
    double? kcal,
    double? proteinG,
    double? carbsG,
    double? fatG,
    double? fiberG,
    bool? edited,
  }) => FoodItem(
    name: name ?? this.name,
    quantity: quantity ?? this.quantity,
    grams: grams ?? this.grams,
    kcal: kcal ?? this.kcal,
    proteinG: proteinG ?? this.proteinG,
    carbsG: carbsG ?? this.carbsG,
    fatG: fatG ?? this.fatG,
    fiberG: fiberG ?? this.fiberG,
    confidence: confidence,
    edited: edited ?? this.edited,
  );

  /// New grams: every nutrient scales by new/old, unless it was hand-edited or either gram value
  /// is 0 (then only the grams change; the form flags a 0 and blocks saving).
  FoodItem withGrams(double g) {
    if (edited || grams <= 0 || g <= 0) return copyWith(grams: g);
    final f = g / grams;
    return copyWith(
      grams: g,
      kcal: _r1(kcal * f),
      proteinG: _r1(proteinG * f),
      carbsG: _r1(carbsG * f),
      fatG: _r1(fatG * f),
      fiberG: _r1(fiberG * f),
    );
  }

  factory FoodItem.fromAi(Map<String, dynamic> j) => FoodItem(
    name: j['name'] as String,
    quantity: (j['quantity_description'] as String?) ?? '',
    grams: _n(j['grams']),
    kcal: _n(j['kcal']),
    proteinG: _n(j['protein_g']),
    carbsG: _n(j['carbs_g']),
    fatG: _n(j['fat_g']),
    fiberG: _n(j['fiber_g']),
    confidence: j['confidence'] as String?,
  );

  factory FoodItem.fromRow(Map<String, dynamic> j) => FoodItem(
    name: j['name'] as String,
    quantity: (j['quantity_description'] as String?) ?? '',
    grams: _n(j['grams']),
    kcal: _n(j['kcal']),
    proteinG: _n(j['protein_g']),
    carbsG: _n(j['carbs_g']),
    fatG: _n(j['fat_g']),
    fiberG: _n(j['fiber_g']),
    confidence: j['confidence'] as String?,
    edited: j['edited'] == true,
  );

  Map<String, dynamic> toRow(String mealId, String userId, int position) => {
    'meal_id': mealId,
    'user_id': userId,
    'position': position,
    'name': name.trim(),
    'quantity_description': quantity.trim().isEmpty ? null : quantity.trim(),
    'grams': grams,
    'kcal': kcal,
    'protein_g': proteinG,
    'carbs_g': carbsG,
    'fat_g': fatG,
    'fiber_g': fiberG,
    'confidence': confidence,
    'edited': edited,
  };
}

class Totals {
  const Totals(this.kcal, this.proteinG, this.carbsG, this.fatG);
  final double kcal, proteinG, carbsG, fatG;
}

Totals totalsOf(Iterable<FoodItem> items) => Totals(
  items.fold(0.0, (a, i) => a + i.kcal),
  items.fold(0.0, (a, i) => a + i.proteinG),
  items.fold(0.0, (a, i) => a + i.carbsG),
  items.fold(0.0, (a, i) => a + i.fatG),
);

class Meal {
  const Meal({
    required this.id,
    required this.eatenAt,
    required this.items,
    this.note,
    this.photoPath,
    this.aiProvider,
    this.aiModel,
    this.aiRaw,
  });
  final String id;
  final DateTime eatenAt;
  final List<FoodItem> items;
  final String? note, photoPath, aiProvider, aiModel, aiRaw;

  Totals get totals => totalsOf(items);

  factory Meal.fromRow(Map<String, dynamic> j) {
    final items = ((j['meal_items'] as List?) ?? [])
        .cast<Map<String, dynamic>>()
        .toList()
      ..sort((a, b) => (a['position'] as int).compareTo(b['position'] as int));
    return Meal(
      id: j['id'] as String,
      eatenAt: DateTime.parse(j['eaten_at'] as String),
      note: j['note'] as String?,
      photoPath: j['photo_path'] as String?,
      items: items.map(FoodItem.fromRow).toList(),
    );
  }
}

/// What `analyze-meal` returns, ready for the review screen.
class AiMeal {
  const AiMeal({
    required this.items,
    required this.assumptions,
    required this.provider,
    required this.model,
    required this.raw,
    this.freeLeft,
  });
  final List<FoodItem> items;
  final List<String> assumptions;
  final String provider, model, raw;

  /// Free AI meals left this week; null for Pro (D-118).
  final int? freeLeft;
}
