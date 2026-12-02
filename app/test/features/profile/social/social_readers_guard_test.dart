import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Everybody but the profile reaches its social folder by the text keys of its places
// (social.follow, social.relations, social.blocks, social.friends).
void main() {
  test('no feature but the profile imports the social folder of the profile', () {
    final bad = <String>[];
    for (final f in Directory('lib/src').listSync(recursive: true).whereType<File>()) {
      final path = f.path.replaceAll(r'\', '/');
      if (!path.endsWith('.dart') || path.startsWith('lib/src/features/profile/')) continue;
      if (path == 'lib/src/app_modules.dart') continue;
      if (f.readAsStringSync().contains('features/profile/social/')) bad.add(path);
    }
    expect(bad, isEmpty);
  });

  test('the base has no social port left', () {
    expect(File('lib/src/core/base/social_port.dart').existsSync(), isFalse);
    for (final f in Directory('lib/src/core').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final text = f.readAsStringSync();
      expect(text.contains('SocialPort'), isFalse, reason: f.path);
    }
  });
}
