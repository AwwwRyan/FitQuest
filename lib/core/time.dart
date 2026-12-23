import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

bool _tzReady = false;

void _ensureTz() {
  if (_tzReady) return;
  tzdata.initializeTimeZones();
  _tzReady = true;
}

/// latest_all (not latest_10y) because Android reports legacy names like Asia/Calcutta, which only it knows.
/// Device IANA timezone, e.g. "Asia/Kolkata". Falls back to UTC.
Future<String> deviceTimezone() async {
  try {
    final name = (await FlutterTimezone.getLocalTimezone()).identifier;
    _ensureTz();
    tz.getLocation(name); // throws if unknown
    return name;
  } catch (_) {
    return 'UTC';
  }
}

/// The user's local calendar date (date-only DateTime) in IANA zone [zone].
DateTime todayIn(String zone) {
  _ensureTz();
  final now = tz.TZDateTime.now(_location(zone));
  return DateTime(now.year, now.month, now.day);
}

tz.Location _location(String zone) {
  try {
    return tz.getLocation(zone);
  } catch (_) {
    return tz.UTC;
  }
}

/// The UTC instants that bound local calendar [date] in IANA zone [zone] (end is exclusive).
(DateTime, DateTime) dayRangeUtc(String zone, DateTime date) {
  _ensureTz();
  final loc = _location(zone);
  final start = tz.TZDateTime(loc, date.year, date.month, date.day);
  final end = tz.TZDateTime(loc, date.year, date.month, date.day + 1);
  return (start.toUtc(), end.toUtc());
}
