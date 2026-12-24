import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Session, User;
import 'package:questfit/core/theme/theme.dart';
import 'package:questfit/features/auth/data/auth_repository.dart';
import 'package:questfit/features/pro/data/pro_repository.dart';
import 'package:questfit/features/pro/presentation/pro_promo.dart';

final _session = Session(
  accessToken: 't',
  tokenType: 'bearer',
  user: const User(id: 'u1', appMetadata: {}, userMetadata: {}, aud: '', createdAt: ''),
);
const _free = 'Uses 1 of your 3 free AI meals a week.';
const _pro = 'Uses 1 of your daily AI reads.';

Future<void> _pump(WidgetTester t, Future<ProStatus> Function() status, Widget child) => t.pumpWidget(
  ProviderScope(
    overrides: [
      authSessionProvider.overrideWith((_) => Stream.value(_session)),
      proStatusProvider.overrideWith((_) => status()),
      proProductsProvider.overrideWith((_) async => []),
    ],
    child: MaterialApp(
      theme: buildTheme(),
      home: Scaffold(body: child),
    ),
  ),
);

void main() {
  testWidgets('AI note: free users see the weekly allowance and a link to Pro', (t) async {
    await _pump(t, () async => const ProStatus(), const AiUseNote(free: _free, proText: _pro));
    await t.pump();
    await t.pump(); // session stream, then the status
    expect(find.text(_free), findsOneWidget);
    expect(find.text('See QuestFit Pro'), findsOneWidget);
  });

  testWidgets('AI note: Pro users see the plain note, no promotion', (t) async {
    final pro = ProStatus(until: DateTime.now().add(const Duration(days: 9)));
    await _pump(t, () async => pro, const AiUseNote(free: _free, proText: _pro));
    await t.pump();
    expect(find.text(_pro), findsOneWidget);
    expect(find.text('See QuestFit Pro'), findsNothing);
  });

  testWidgets('nothing is promoted while the status is unknown (loading or offline)', (t) async {
    final never = Completer<ProStatus>();
    await _pump(t, () => never.future, const AiUseNote(free: _free, proText: _pro));
    await t.pump();
    expect(find.text(_pro), findsOneWidget);
    expect(find.text('See QuestFit Pro'), findsNothing);
  });

  testWidgets('summary teaser hides the example from screen readers and offers Pro', (t) async {
    await _pump(t, () async => const ProStatus(), const ProSummaryTeaser(rangeLabel: 'this week'));
    await t.pump();
    expect(find.text('AI summary · this week'), findsOneWidget);
    expect(find.text('Unlock with Pro'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('6 of 7 days')), findsNothing);
  });

  testWidgets('free-left toast counts down and is silent for Pro', (t) async {
    late BuildContext ctx;
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: Builder(
            builder: (c) {
              ctx = c;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    showFreeLeftToast(ctx, 2, 'AI meal');
    await t.pump();
    expect(find.text('2 free AI meals left this week.'), findsOneWidget);
    showFreeLeftToast(ctx, 1, 'AI workout', before: 'Added 3 rows. Check the numbers.');
    await t.pump();
    expect(find.text('Added 3 rows. Check the numbers. 1 free AI workout left this week.'), findsOneWidget);
    showFreeLeftToast(ctx, 0, 'AI meal');
    await t.pump();
    expect(find.text('That was your last free AI meal this week.'), findsOneWidget);
    showFreeLeftToast(ctx, null, 'AI meal');
    await t.pump();
    expect(find.text('That was your last free AI meal this week.'), findsOneWidget);
  });
}
