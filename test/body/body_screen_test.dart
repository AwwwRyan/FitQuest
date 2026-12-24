import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health/health.dart' show HealthDataType;
import 'package:questfit/core/theme/theme.dart';
import 'package:questfit/features/auth/data/auth_repository.dart';
import 'package:questfit/features/body/data/body_repository.dart';
import 'package:questfit/features/body/data/health_sync.dart';
import 'package:questfit/features/body/presentation/body_screen.dart';
import 'package:questfit/features/profile/data/profile_repository.dart';
import 'package:questfit/features/profile/domain/profile.dart';
import 'package:questfit/features/profile/domain/targets.dart';

class _FakeBody implements BodyRepository {
  _FakeBody({this.fail = false});
  final bool fail;
  final added = <int>[];
  final deleted = <String>[];

  @override
  Future<String> addWater(String uid, int ml) async {
    if (fail) throw Exception('offline');
    added.add(ml);
    return 'w${added.length}';
  }

  @override
  Future<void> deleteWater(String id) async => deleted.add(id);

  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('${i.memberName}');
}

class _FakeProfiles implements ProfileRepository {
  final weights = <double>[];

  @override
  Future<void> addWeight(String uid, double kg) async => weights.add(kg);

  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('${i.memberName}');
}

final _profile = Profile(
  id: 'u',
  displayName: 'Aryan',
  sex: Sex.male,
  dateOfBirth: DateTime(1995, 6, 15),
  heightCm: 175,
  activityLevel: ActivityLevel.moderate,
  goal: Goal.maintain,
  timezone: 'Asia/Kolkata',
);

Future<void> _pump(
  WidgetTester t, {
  required HcState hc,
  _FakeBody? body,
  _FakeProfiles? profiles,
  ({int? steps, int? kcal})? act,
}) async {
  t.view.physicalSize = const Size(1080, 4000);
  t.view.devicePixelRatio = 2.75;
  addTearDown(t.view.reset);
  final c = ProviderContainer(
    overrides: [
      authSessionProvider.overrideWith((ref) => Stream.value(null)),
      profileProvider.overrideWith((ref) async => _profile),
      latestWeightProvider.overrideWith((ref) async => 75.0),
      bodyRepositoryProvider.overrideWithValue(body ?? _FakeBody()),
      profileRepositoryProvider.overrideWithValue(profiles ?? _FakeProfiles()),
      todayWaterProvider.overrideWith((ref) async => const []),
      lastNightProvider.overrideWith((ref) async => null),
      weightTrendProvider.overrideWith((ref) async => List.filled(6, null)),
      todayActivityProvider.overrideWith((ref) async => act),
      healthStateProvider.overrideWith((ref) async => hc),
      healthSessionsProvider.overrideWith((ref) async => const []),
    ],
  );
  addTearDown(c.dispose);
  await c.read(profileProvider.future);
  await t.pumpWidget(
    UncontrolledProviderScope(
      container: c,
      child: MaterialApp(
        theme: buildTheme(),
        home: const Scaffold(body: BodyScreen()),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('not connected offers Connect', (t) async {
    await _pump(t, hc: const HcState(HcStatus.notConnected));
    expect(find.text('Connect Health Connect'), findsOneWidget);
  });

  testWidgets('needs install offers the store', (t) async {
    await _pump(t, hc: const HcState(HcStatus.needsInstall));
    expect(find.text('Get Health Connect'), findsOneWidget);
  });

  testWidgets('unsupported phones show no Activity card', (t) async {
    await _pump(t, hc: const HcState(HcStatus.unsupported));
    expect(find.text('Activity'), findsNothing);
  });

  testWidgets('partial access shows a dash for the missing metric and Allow more access', (t) async {
    await _pump(t, hc: const HcState(HcStatus.connected, {HealthDataType.STEPS}), act: (steps: 8421, kcal: 300));
    expect(find.text('8,421'), findsOneWidget);
    expect(find.text('300'), findsNothing); // no calorie permission: not shown even if stored
    expect(find.text('Allow more access'), findsOneWidget);
  });

  testWidgets('full access with nothing recorded today shows 0, not a dash, and says why', (t) async {
    await _pump(t, hc: HcState(HcStatus.connected, HealthService.types.toSet()), act: null);
    expect(find.text('0'), findsNWidgets(2));
    expect(find.textContaining('Nothing recorded today yet'), findsOneWidget);
  });

  testWidgets('weight saves on its own once, 2 s after the last tap (D-097)', (t) async {
    final profiles = _FakeProfiles();
    await _pump(t, hc: const HcState(HcStatus.unsupported), profiles: profiles);
    final plus = find.bySemanticsLabel(RegExp('Increase weight today'));
    await t.tap(plus);
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(plus);
    await t.pump(const Duration(seconds: 1));
    expect(profiles.weights, isEmpty); // still settling
    await t.pump(const Duration(seconds: 2));
    expect(profiles.weights, [75.2]);
    await t.pumpAndSettle();
    expect(find.text('Saved'), findsOneWidget);
  });

  testWidgets('leaving the screen saves a pending weight at once (D-097)', (t) async {
    final profiles = _FakeProfiles();
    await _pump(t, hc: const HcState(HcStatus.unsupported), profiles: profiles);
    await t.tap(find.bySemanticsLabel(RegExp('Increase weight today')));
    await t.pump();
    await t.pumpWidget(const SizedBox());
    await t.pump();
    expect(profiles.weights, [75.1]);
  });

  testWidgets('water saves at once and Undo deletes that entry (D-087)', (t) async {
    final body = _FakeBody();
    await _pump(t, hc: const HcState(HcStatus.unsupported), body: body);
    await t.tap(find.text('+250 ml'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(body.added, [250]);
    await t.tap(find.text('Undo'));
    await t.pumpAndSettle();
    expect(body.deleted, ['w1']);
  });

  testWidgets('a failed water save says so', (t) async {
    await _pump(t, hc: const HcState(HcStatus.unsupported), body: _FakeBody(fail: true));
    await t.tap(find.text('+500 ml'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text("Couldn't save water. Check your connection."), findsOneWidget);
  });
}
