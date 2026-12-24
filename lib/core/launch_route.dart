import 'package:flutter/foundation.dart';

/// Screens a notification or widget tap may open (D-115). Anything else is ignored, and no route
/// ever writes data.
const launchRoutes = {'/log-food', '/log-workout', '/body', '/quests', '/progress', '/home'};

/// A route asked for by a notification or widget tap. It waits here through splash, sign-in and
/// onboarding; the signed-in shell opens it over Home and clears it.
final pendingRoute = ValueNotifier<String?>(null);

void offerRoute(String? route) {
  if (launchRoutes.contains(route)) pendingRoute.value = route;
}
