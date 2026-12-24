import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/data/auth_repository.dart';

part 'pro_repository.g.dart';

/// One Play subscription with four base plans (D-116).
const proProductId = 'questfit_pro';
const proPlans = ['monthly', 'quarterly', 'halfyear', 'yearly'];
const proPlanMonths = {'monthly': 1, 'quarterly': 3, 'halfyear': 6, 'yearly': 12};

/// The user's own entitlement rows (D-117): a Play subscription and/or a developer grant.
class ProStatus {
  const ProStatus({this.until, this.play = false, this.autoRenewing = false});
  final DateTime? until; // latest end of any active entitlement
  final bool play; // has a Play subscription row (active or not): show "Manage subscription"
  final bool autoRenewing;
  bool get active => until != null;
}

@riverpod
Future<ProStatus> proStatus(Ref ref) async {
  final uid = ref.watch(authSessionProvider).value?.user.id;
  if (uid == null) return const ProStatus();
  final rows = await ref.watch(supabaseProvider).from('entitlements').select('source, expires_at, auto_renewing').eq('user_id', uid);
  return statusFrom(rows, DateTime.now());
}

@visibleForTesting
ProStatus statusFrom(List<Map<String, dynamic>> rows, DateTime now) {
  DateTime? until;
  var play = false, renewing = false;
  for (final r in rows) {
    final end = DateTime.parse(r['expires_at'] as String);
    final live = end.isAfter(now);
    if (r['source'] == 'play') {
      play = true;
      renewing = live && r['auto_renewing'] == true;
    }
    if (live && (until == null || end.isAfter(until))) until = end;
  }
  return ProStatus(until: until, play: play, autoRenewing: renewing);
}

/// Plans with Play's own localized prices, in [proPlans] order. Empty when Play has none (not on a
/// testing track yet, no Play Store, offline).
@riverpod
Future<List<GooglePlayProductDetails>> proProducts(Ref ref) async {
  final iap = InAppPurchase.instance;
  if (!await iap.isAvailable()) return [];
  final res = await iap.queryProductDetails({proProductId});
  final byPlan = <String, GooglePlayProductDetails>{};
  for (final p in res.productDetails.whereType<GooglePlayProductDetails>()) {
    final offers = p.productDetails.subscriptionOfferDetails;
    final i = p.subscriptionIndex;
    if (offers == null || i == null || i >= offers.length || offers[i].offerId != null) continue; // base plans only
    byPlan[offers[i].basePlanId] = p;
  }
  return [for (final id in proPlans) ?byPlan[id]];
}

String planOf(GooglePlayProductDetails p) => p.productDetails.subscriptionOfferDetails![p.subscriptionIndex!].basePlanId;

enum PurchaseUi { idle, pending, verifying, done, error }

/// Listens to Play purchases for the whole session (started by the app shell), verifies each with
/// the server before completing it (D-117), and exposes what the paywall should show.
@Riverpod(keepAlive: true)
class ProPurchase extends _$ProPurchase {
  StreamSubscription<List<PurchaseDetails>>? _sub;
  String? message; // last error, safe to show

  @override
  PurchaseUi build() {
    _sub = InAppPurchase.instance.purchaseStream.listen(_onUpdates, onError: (_) {});
    ref.onDispose(() => _sub?.cancel());
    // Android re-sends an unconfirmed purchase only when asked: ask on every sign-in and launch, or a
    // purchase the server missed (offline, app killed, UPI finishing later) is refunded after 3 days.
    String? restoredFor; // the session also changes on every token refresh: once per user is enough
    ref.listen(authSessionProvider, (_, s) {
      final uid = s.value?.user.id;
      if (uid != null && uid != restoredFor) restore().catchError((_) {});
      restoredFor = uid;
    }, fireImmediately: true);
    return PurchaseUi.idle;
  }

  Future<void> _onUpdates(List<PurchaseDetails> list) async {
    for (final p in list) {
      if (p.productID != proProductId) continue;
      switch (p.status) {
        case PurchaseStatus.pending:
          state = PurchaseUi.pending; // UPI or cash: nothing unlocks until Play confirms
        case PurchaseStatus.error:
          message = "The purchase didn't go through. You weren't charged.";
          state = PurchaseUi.error;
        case PurchaseStatus.canceled:
          state = PurchaseUi.idle;
        case PurchaseStatus.purchased || PurchaseStatus.restored:
          await _verify(p);
      }
    }
  }

  Future<void> _verify(PurchaseDetails p) async {
    if (ref.read(authSessionProvider).value == null) return; // signed out: verified after sign-in
    state = PurchaseUi.verifying;
    try {
      await ref.read(supabaseProvider).functions.invoke(
        'verify-purchase',
        body: {'purchase_token': p.verificationData.serverVerificationData},
      );
      // Completed only after the server saved it; an unverified one comes back with restore() next launch.
      if (p.pendingCompletePurchase) await InAppPurchase.instance.completePurchase(p);
      ref.invalidate(proStatusProvider);
      state = PurchaseUi.done;
    } on FunctionException catch (e) {
      final d = e.details;
      message = (d is Map && d['error'] is Map ? (d['error'] as Map)['message'] as String? : null) ??
          "We couldn't confirm your purchase yet. It's safe; we'll try again.";
      state = PurchaseUi.error;
    } catch (_) {
      message = "We couldn't confirm your purchase yet. It's safe; we'll try again.";
      state = PurchaseUi.error;
    }
  }

  Future<void> buy(GooglePlayProductDetails plan) async {
    final uid = ref.read(authSessionProvider).value?.user.id;
    if (uid == null) return;
    message = null;
    state = PurchaseUi.idle;
    // applicationUserName becomes Play's obfuscatedAccountId: the server checks it is this user.
    final ok = await InAppPurchase.instance.buyNonConsumable(
      purchaseParam: GooglePlayPurchaseParam(productDetails: plan, applicationUserName: uid),
    ).catchError((_) => false);
    if (!ok) {
      message = "Google Play couldn't start the purchase. Try again.";
      state = PurchaseUi.error;
    }
  }

  /// Re-sends this Play account's active subscription to the server (new phone, bought in the
  /// Play Store). Results arrive on the purchase stream.
  Future<void> restore() => InAppPurchase.instance.restorePurchases(applicationUserName: ref.read(authSessionProvider).value?.user.id);
}
