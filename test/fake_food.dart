import 'package:questfit/features/food/data/food_repository.dart';

/// Stands in for the Supabase-backed repository in screen tests that never save.
class FakeFoodRepository implements FoodRepository {
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('${i.memberName}');
}
