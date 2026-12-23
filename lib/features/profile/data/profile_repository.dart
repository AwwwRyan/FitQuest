import 'package:flutter/foundation.dart' show Uint8List;
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/time.dart';
import '../../auth/data/auth_repository.dart';
import '../domain/profile.dart';
import '../domain/targets.dart';

part 'profile_repository.g.dart';

class ProfileRepository {
  ProfileRepository(this._c);
  final SupabaseClient _c;

  Future<Profile?> fetchProfile(String uid) async {
    final row = await _c.from('profiles').select().eq('id', uid).maybeSingle();
    return row == null ? null : Profile.fromJson(row);
  }

  Future<void> saveProfile(Profile p) => _c.from('profiles').upsert({
    ...p.toJson(),
    'updated_at': DateTime.now().toUtc().toIso8601String(),
  });

  /// Latest entry = highest measured_at, ties by created_at (D-026).
  Future<double?> latestWeightKg(String uid) async {
    final row = await _c
        .from('weight_entries')
        .select('weight_kg')
        .eq('user_id', uid)
        .order('measured_at', ascending: false)
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
    return (row?['weight_kg'] as num?)?.toDouble();
  }

  // ------------------------------------------------------------ avatar (D-086)
  static const _bucket = 'avatars';
  static String _path(String uid) => '$uid/avatar.jpg';

  /// Upload first, then mark the profile; a failed mark leaves an unused file the next upload replaces.
  Future<void> uploadAvatar(String uid, Uint8List jpeg) async {
    await _c.storage.from(_bucket).uploadBinary(_path(uid), jpeg,
        fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true));
    await _c.from('profiles').update({'avatar_updated_at': DateTime.now().toUtc().toIso8601String()}).eq('id', uid);
  }

  /// Delete the file first, then clear the mark, so a failure never shows a photo that is gone.
  Future<void> removeAvatar(String uid) async {
    await _c.storage.from(_bucket).remove([_path(uid)]);
    await _c.from('profiles').update({'avatar_updated_at': null}).eq('id', uid);
  }

  Future<Uint8List> avatarBytes(String uid) => _c.storage.from(_bucket).download(_path(uid));

  Future<void> addWeight(String uid, double kg) =>
      _c.from('weight_entries').insert({'user_id': uid, 'weight_kg': kg});
}

@Riverpod(keepAlive: true)
ProfileRepository profileRepository(Ref ref) =>
    ProfileRepository(ref.watch(supabaseProvider));

String? _uid(Ref ref) => ref.watch(authSessionProvider).value?.user.id;

@Riverpod(keepAlive: true)
Future<Profile?> profile(Ref ref) async {
  final uid = _uid(ref);
  return uid == null
      ? null
      : ref.watch(profileRepositoryProvider).fetchProfile(uid);
}

@Riverpod(keepAlive: true)
Future<double?> latestWeight(Ref ref) async {
  final uid = _uid(ref);
  return uid == null
      ? null
      : ref.watch(profileRepositoryProvider).latestWeightKg(uid);
}

/// Derived on read, never stored (D-037).
@Riverpod(keepAlive: true)
Targets? targets(Ref ref) {
  final p = ref.watch(profileProvider).value;
  final w = ref.watch(latestWeightProvider).value;
  if (p == null || w == null) return null;
  try {
    return calculateTargets(
      sex: p.sex,
      dateOfBirth: p.dateOfBirth,
      today: todayIn(p.timezone),
      heightCm: p.heightCm,
      weightKg: w,
      activity: p.activityLevel,
      goal: p.goal,
    );
  } on InvalidTargetInput {
    return null;
  }
}

/// The avatar photo, downloaded once per `avatar_updated_at` (null = no photo, the initial shows).
@Riverpod(keepAlive: true)
Future<Uint8List?> avatarImage(Ref ref) async {
  final p = ref.watch(profileProvider).value;
  final version = p?.avatarUpdatedAt;
  if (p == null || version == null) return null;
  return ref.watch(profileRepositoryProvider).avatarBytes(p.id);
}

