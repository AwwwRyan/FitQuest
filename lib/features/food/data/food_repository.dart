import 'dart:convert';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/time.dart';
import '../../auth/data/auth_repository.dart';
import '../../profile/data/profile_repository.dart';
import '../domain/meal.dart';

part 'food_repository.g.dart';

/// A failure with a message that is safe to show the user.
class FoodError implements Exception {
  const FoodError(this.message);
  final String message;
  @override
  String toString() => message;
}

const _bucket = 'meal-photos';

class FoodRepository {
  FoodRepository(this._c);
  final SupabaseClient _c;

  /// Photo + note go through the Edge Function (D-018); the photo must be uploaded first.
  Future<AiMeal> analyze({String? photoPath, String? note}) async {
    try {
      final r = await _c.functions.invoke('analyze-meal', body: {
        'photo_path': ?photoPath,
        if (note?.trim() case final n? when n.isNotEmpty) 'note': n,
      });
      final d = r.data as Map<String, dynamic>;
      final ai = d['ai'] as Map<String, dynamic>;
      return AiMeal(
        items: (d['items'] as List).cast<Map<String, dynamic>>().map(FoodItem.fromAi).toList(),
        assumptions: (d['assumptions'] as List).cast<String>(),
        provider: ai['provider'] as String,
        model: ai['model'] as String,
        raw: ai['raw'] as String,
      );
    } on FunctionException catch (e) {
      final d = e.details;
      final msg = d is Map && d['error'] is Map ? (d['error'] as Map)['message'] as String? : null;
      throw FoodError(msg ?? "We couldn't analyse that meal. Try again or enter it by hand.");
    } catch (_) {
      throw const FoodError("We couldn't reach the server. Check your connection and try again.");
    }
  }

  Future<void> uploadPhoto(String path, Uint8List bytes) => _c.storage
      .from(_bucket)
      .uploadBinary(path, bytes, fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true));

  Future<void> deletePhoto(String path) => _c.storage.from(_bucket).remove([path]);

  // shortcut: not one transaction; upsert + replace items makes a retry after a half-failed save safe. Move to an RPC if it ever matters.
  Future<void> saveMeal(String userId, Meal m, AiMeal? ai) async {
    await _c.from('meals').upsert({
      'id': m.id,
      'user_id': userId,
      'eaten_at': m.eatenAt.toUtc().toIso8601String(),
      'note': (m.note ?? '').trim().isEmpty ? null : m.note!.trim(),
      'photo_path': m.photoPath,
      'ai_provider': ai?.provider,
      'ai_model': ai?.model,
      'ai_raw': ai == null ? null : _rawJson(ai.raw),
    });
    try {
      await _c.from('meal_items').delete().eq('meal_id', m.id);
      await _c.from('meal_items').insert([
        for (var i = 0; i < m.items.length; i++) m.items[i].toRow(m.id, userId, i),
      ]);
    } catch (_) {
      try {
        await _c.from('meals').delete().eq('id', m.id);
      } catch (_) {} // a retry upserts the same id, so a leftover row is repaired
      rethrow;
    }
  }

  Future<List<Meal>> mealsBetween(String userId, DateTime from, DateTime to) async {
    final rows = await _c
        .from('meals')
        .select('*, meal_items(*)')
        .eq('user_id', userId)
        .gte('eaten_at', from.toUtc().toIso8601String())
        .lt('eaten_at', to.toUtc().toIso8601String())
        .order('eaten_at');
    return rows.map(Meal.fromRow).toList();
  }

  Future<List<Meal>> recent(String userId, {int limit = 5}) async {
    final rows = await _c
        .from('meals')
        .select('*, meal_items(*)')
        .eq('user_id', userId)
        .order('eaten_at', ascending: false)
        .limit(limit);
    return rows.map(Meal.fromRow).toList();
  }

  /// Q-007: the photo goes with the meal. Row first, so a failed photo delete can't hide a meal.
  Future<void> deleteMeal(Meal m) async {
    await _c.from('meals').delete().eq('id', m.id);
    if (m.photoPath != null) {
      try {
        await deletePhoto(m.photoPath!);
      } catch (_) {}
    }
  }
}

Object? _rawJson(String raw) {
  try {
    return jsonDecode(raw);
  } catch (_) {
    return {'text': raw};
  }
}

/// Camera or gallery, resized to a 1280 px long edge and always re-encoded as JPEG q80 (D-012).
/// Replaceable in tests.
typedef PhotoPicker = Future<Uint8List?> Function({required bool camera});

Future<Uint8List?> _pickAndCompress({required bool camera}) async {
  final f = await ImagePicker().pickImage(
    source: camera ? ImageSource.camera : ImageSource.gallery,
    maxWidth: 1280,
    maxHeight: 1280,
    imageQuality: 80,
  );
  if (f == null) return null;
  // image_picker keeps PNG as PNG; the bucket and function only take JPEG.
  return FlutterImageCompress.compressWithFile(
    f.path,
    minWidth: 1280,
    minHeight: 1280,
    quality: 80,
    format: CompressFormat.jpeg,
  );
}

@Riverpod(keepAlive: true)
PhotoPicker photoPicker(Ref ref) => _pickAndCompress;

@Riverpod(keepAlive: true)
FoodRepository foodRepository(Ref ref) => FoodRepository(ref.watch(supabaseProvider));

String? _uid(Ref ref) => ref.watch(authSessionProvider).value?.user.id;

@Riverpod(keepAlive: true)
Future<List<Meal>> todayMeals(Ref ref) async {
  final uid = _uid(ref);
  final p = ref.watch(profileProvider).value;
  if (uid == null || p == null) return [];
  final (from, to) = dayRangeUtc(p.timezone, todayIn(p.timezone));
  return ref.watch(foodRepositoryProvider).mealsBetween(uid, from, to);
}

@Riverpod(keepAlive: true)
Future<List<Meal>> recentMeals(Ref ref) async {
  final uid = _uid(ref);
  return uid == null ? [] : ref.watch(foodRepositoryProvider).recent(uid);
}
