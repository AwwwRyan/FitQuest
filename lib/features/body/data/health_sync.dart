import 'package:flutter/foundation.dart';
import 'package:health/health.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/time.dart';
import '../../auth/data/auth_repository.dart';
import '../../profile/data/profile_repository.dart';
import '../domain/body.dart';
import 'body_repository.dart';

part 'health_sync.g.dart';

enum HcStatus { unsupported, needsInstall, notConnected, connected }

/// What the Activity card and the Profile row show.
class HcState {
  const HcState(this.status, [this.granted = const {}]);
  final HcStatus status;
  final Set<HealthDataType> granted; // read permissions this app holds
  bool has(HealthDataType t) => granted.contains(t);
}

class HcSession {
  const HcSession({required this.id, required this.type, required this.start, required this.end, this.metres});
  final String id; // Health Connect record id, saved as workouts.source_id (D-090)
  final String type; // plugin enum name, e.g. RUNNING
  final DateTime start, end;
  final int? metres;
}

/// Health Connect, read only (D-015). Bound to the account that tapped Connect (D-092), so a
/// second account on the same phone never receives the first person's data.
class HealthService {
  final _h = Health();
  final _prefs = SharedPreferencesAsync();
  bool _configured = false;
  Future<void>? _syncing;

  static const _key = healthConnectUidKey;
  static const types = [
    HealthDataType.STEPS,
    HealthDataType.ACTIVE_ENERGY_BURNED,
    HealthDataType.SLEEP_SESSION,
    HealthDataType.WORKOUT,
    HealthDataType.DISTANCE_DELTA,
  ];

  Future<void> _ready() async {
    if (_configured) return;
    await _h.configure();
    _configured = true;
  }

  Future<HcState> state(String uid) async {
    if (defaultTargetPlatform != TargetPlatform.android) return const HcState(HcStatus.unsupported);
    await _ready();
    final sdk = await _h.getHealthConnectSdkStatus();
    if (sdk == HealthConnectSdkStatus.sdkUnavailableProviderUpdateRequired) return const HcState(HcStatus.needsInstall);
    if (sdk != HealthConnectSdkStatus.sdkAvailable) return const HcState(HcStatus.unsupported); // Android 8 or no provider
    if (await _prefs.getString(_key) != uid) return const HcState(HcStatus.notConnected);
    final granted = <HealthDataType>{
      for (final t in types)
        if (await _h.hasPermissions([t]) == true) t,
    };
    return granted.isEmpty ? const HcState(HcStatus.notConnected) : HcState(HcStatus.connected, granted);
  }

  Future<void> install() => _h.installHealthConnect();

  /// Shows Health Connect's dialog. False when nothing was granted (or the dialog no longer
  /// shows after repeated denials).
  Future<bool> connect(String uid) async {
    await _ready();
    final ok = await _h.requestAuthorization(types);
    if (ok) await _prefs.setString(_key, uid);
    return ok;
  }

  /// Re-reads the last 30 days of steps and active kcal (D-091). One at a time; a second call
  /// while one runs waits for it.
  Future<void> sync(String uid, String zone, BodyRepository repo) =>
      _syncing ??= _sync(uid, zone, repo).whenComplete(() => _syncing = null);

  Future<void> _sync(String uid, String zone, BodyRepository repo) async {
    final s = await state(uid);
    if (s.status != HcStatus.connected) return;
    final want = [HealthDataType.STEPS, HealthDataType.ACTIVE_ENERGY_BURNED].where(s.has).toList();
    if (want.isEmpty) return;
    final out = <({DateTime day, int? steps, int? kcal})>[];
    for (final day in syncDays(todayIn(zone))) {
      final (from, to) = dayRangeUtc(zone, day);
      final v = <HealthDataType, int>{};
      for (final t in want) {
        try {
          final pts = await _h.getHealthIntervalDataFromTypes(
            startDate: from, endDate: to, types: [t], interval: to.difference(from).inSeconds);
          final sum = pts.fold<num>(0, (a, p) => a + (p.value as NumericHealthValue).numericValue);
          final n = sum.round();
          if (n > 0) v[t] = n.clamp(0, t == HealthDataType.STEPS ? 200000 : 20000);
        } on HealthException catch (_) {
          // A permission removed since state(): skip this type, never write a null over history.
        }
      }
      out.add((day: day, steps: v[HealthDataType.STEPS], kcal: v[HealthDataType.ACTIVE_ENERGY_BURNED]));
    }
    await repo.saveActivity(uid, out);
  }

  /// Sleep prefill (D-091): the longest 3-16 h session ending today, read from yesterday noon.
  Future<({DateTime start, DateTime end})?> lastNight(String uid, String zone) async {
    final s = await state(uid);
    if (!s.has(HealthDataType.SLEEP_SESSION)) return null;
    final today = todayIn(zone);
    final from = instantIn(zone, DateTime(today.year, today.month, today.day - 1), 12, 0);
    final pts = await _h.getHealthDataFromTypes(types: [HealthDataType.SLEEP_SESSION], startTime: from, endTime: DateTime.now());
    return pickNight([for (final p in pts) (start: p.dateFrom.toUtc(), end: p.dateTo.toUtc())], zone, today);
  }

  /// Today's exercise sessions, read live (not stored).
  Future<List<HcSession>> todaySessions(String uid, String zone) async {
    final s = await state(uid);
    if (!s.has(HealthDataType.WORKOUT)) return [];
    final (from, to) = dayRangeUtc(zone, todayIn(zone));
    final pts = await _h.getHealthDataFromTypes(types: [HealthDataType.WORKOUT], startTime: from, endTime: to);
    return [
      for (final p in pts)
        if (p.value is WorkoutHealthValue)
          HcSession(
            id: p.uuid,
            type: (p.value as WorkoutHealthValue).workoutActivityType.name,
            start: p.dateFrom.toUtc(),
            end: p.dateTo.toUtc(),
            metres: (p.value as WorkoutHealthValue).totalDistance,
          ),
    ]..sort((a, b) => a.start.compareTo(b.start));
  }
}

@Riverpod(keepAlive: true)
HealthService healthService(Ref ref) => HealthService();

@riverpod
Future<HcState> healthState(Ref ref) async {
  final uid = ref.watch(authSessionProvider).value?.user.id;
  if (uid == null) return const HcState(HcStatus.unsupported);
  return ref.watch(healthServiceProvider).state(uid);
}

@riverpod
Future<List<HcSession>> healthSessions(Ref ref) async {
  final uid = ref.watch(authSessionProvider).value?.user.id;
  final zone = ref.watch(profileProvider).value?.timezone;
  if (uid == null || zone == null) return [];
  return ref.watch(healthServiceProvider).todaySessions(uid, zone);
}

/// Syncs once per app process after sign-in and profile load (watched by the shell). Silent on failure.
@Riverpod(keepAlive: true)
Future<void> healthAutoSync(Ref ref) async {
  final uid = ref.watch(authSessionProvider).value?.user.id;
  // Only the zone matters: a photo or profile save must not rerun the 30-day sync.
  final zone = ref.watch(profileProvider.select((p) => p.value?.timezone));
  if (uid == null || zone == null) return;
  try {
    await ref.read(healthServiceProvider).sync(uid, zone, ref.read(bodyRepositoryProvider));
    ref.invalidate(todayActivityProvider);
  } catch (e) {
    debugPrint('Health Connect sync failed: $e');
  }
}
