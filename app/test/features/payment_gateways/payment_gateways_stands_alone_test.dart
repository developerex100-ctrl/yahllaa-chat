import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// payment_gateways declares no `requires`: it may import only itself, the base (features/auth, layout, ui_theme,
// user_search, setting, core) and the components feature.yaml lists. A closed feature (agency, ...) that is not installed
// must never be a compile error here, and a package only another component declares must not be imported.
const _base = {'payment_gateways', 'auth', 'layout', 'ui_theme', 'user_search', 'setting'};
const _components = {'agency_kit', 'id_look', 'idempotency_key', 'payload_flag', 'value_format', 'web_view'};
const _foreignPackages = ['package:android_intent_plus/'];

void main() {
  test('payment_gateways imports no feature, component or package it does not declare', () {
    final files = Directory('lib/src/features/payment_gateways')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();
    expect(files, isNotEmpty);
    final importPattern = RegExp(r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''', multiLine: true);
    final bad = <String>[];
    for (final file in files) {
      for (final m in importPattern.allMatches(file.readAsStringSync())) {
        final uri = m.group(1)!;
        final feature = RegExp(r'package:general/src/features/([a-z_0-9]+)/').firstMatch(uri)?.group(1);
        final component = RegExp(r'package:general/src/components/([a-z_0-9]+)/').firstMatch(uri)?.group(1);
        if (feature != null && !_base.contains(feature)) bad.add('${file.path}: $uri');
        if (component != null && !_components.contains(component)) bad.add('${file.path}: $uri');
        if (_foreignPackages.any(uri.startsWith)) bad.add('${file.path}: $uri');
        if (uri.startsWith('.') && uri.contains('/features/')) bad.add('${file.path}: $uri');
      }
    }
    expect(bad, isEmpty, reason: bad.join('\n'));
  });
}
