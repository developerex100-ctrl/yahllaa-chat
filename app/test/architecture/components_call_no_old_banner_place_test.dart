import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// The banners show only in the rooms and live lists; the old home banner places (top, middle, discover) and their `home.slots_*` loader
// places were removed. A file in `components` that still names one draws or fires nothing, silently.
const _oldBannerPlaces = [
  'home.top_slot',
  'home.middle_slot',
  'home.discover_slot',
  'home.slots_load',
  'home.slots_reset',
  'home.slots_state',
];

void main() {
  test('no file in components names an old banner place', () {
    final dir = Directory('lib/src/components');
    final hits = <String>[];
    for (final f in dir.listSync(recursive: true).whereType<File>().where((f) => !f.uri.pathSegments.last.startsWith('zz_')).where((f) => f.path.endsWith('.dart'))) {
      final text = f.readAsStringSync();
      for (final place in _oldBannerPlaces) {
        if (text.contains("'$place'") || text.contains('"$place"')) hits.add('${f.path}: $place');
      }
    }
    expect(hits, isEmpty);
  });
}
