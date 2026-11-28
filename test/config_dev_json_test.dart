import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `config/dev.json` is passed to every build (`--dart-define-from-file`), so
/// each value in it *replaces* the URL the code ships with. When the code's
/// default moves (a new server path) and this file is not moved with it, the
/// build silently uses the old URL — which is how the first-run Mushaf download
/// once got a 404 for every zip and sat at "connection dropped · 0/604".
///
/// This test reads each `String.fromEnvironment('<KEY>', defaultValue: …)` in
/// `lib/` and fails if `config/dev.json` gives that key a different value, or
/// names a key no code reads.
void main() {
  test('config/dev.json matches the URLs the code ships with', () {
    // DEV_JSON points the check at another copy (used to prove it fails).
    final devJson = File(
      Platform.environment['DEV_JSON'] ?? 'config/dev.json',
    );
    expect(devJson.existsSync(), isTrue, reason: 'config/dev.json is missing');
    final overrides = (jsonDecode(devJson.readAsStringSync()) as Map)
        .cast<String, Object?>();

    final defaults = _codeDefaults(Directory('lib'));

    final problems = <String>[];
    overrides.forEach((key, value) {
      final expected = defaults[key];
      if (expected == null) {
        problems.add('$key: no String.fromEnvironment default found in lib/');
      } else if (value != expected) {
        problems.add('$key: dev.json has "$value", code default is "$expected"');
      }
    });
    expect(
      problems,
      isEmpty,
      reason:
          'config/dev.json overrides the code at build time. Update it '
          'together with the code default:\n${problems.join('\n')}',
    );
  });
}

/// `KEY → default value` for every `String.fromEnvironment` in [lib] whose
/// default is a string literal, or a `static const String` in the same file.
Map<String, String> _codeDefaults(Directory lib) {
  final call = RegExp(
    r"String\.fromEnvironment\(\s*'([A-Z0-9_]+)'\s*,\s*defaultValue:\s*"
    r"(?:'([^']*)'|([A-Za-z_][A-Za-z0-9_]*))",
  );
  final result = <String, String>{};
  final files = lib
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .where((f) => !f.path.replaceAll('\\', '/').contains('/graphify-out/'));
  for (final file in files) {
    final source = file.readAsStringSync();
    for (final match in call.allMatches(source)) {
      final key = match.group(1)!;
      final literal = match.group(2);
      final constant = match.group(3);
      final value = literal ?? _constValue(source, constant!);
      if (value != null) result[key] = value;
    }
  }
  return result;
}

String? _constValue(String source, String name) {
  final decl = RegExp(
    'static\\s+const\\s+String\\s+${RegExp.escape(name)}\\s*=\\s*\'([^\']*)\'',
  );
  return decl.firstMatch(source)?.group(1);
}
