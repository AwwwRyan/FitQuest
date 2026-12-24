import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/env.dart';
import 'features/reminders/data/reminder_service.dart';
import 'features/widgets/data/widget_sync.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // MIT notice for the bundled UIX exercise icons (D-075).
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['UIX Icons'], await rootBundle.loadString('assets/icons/exercises/LICENSE'));
  });
  if (Env.isConfigured) {
    await Supabase.initialize(url: Env.supabaseUrl, publishableKey: Env.supabasePublishableKey);
  }
  await initNotifications();
  listenWidgetLaunches();
  runApp(const ProviderScope(child: QuestFitApp()));
}
