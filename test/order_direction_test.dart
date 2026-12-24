import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// postgrest-dart's order() is newest-first unless told otherwise (supabase-js is the opposite),
// which once made "oldest first" lists come back reversed. Every call must say which way.
void main() {
  test('every .order() call states ascending:', () {
    final bad = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart') || f.path.endsWith('.g.dart')) continue;
      final src = f.readAsStringSync();
      for (final m in RegExp(r'''\.order\(\s*['"][^'"]*['"]\s*\)''').allMatches(src)) {
        bad.add('${f.path}: ${m[0]}');
      }
    }
    expect(bad, isEmpty);
  });
}
