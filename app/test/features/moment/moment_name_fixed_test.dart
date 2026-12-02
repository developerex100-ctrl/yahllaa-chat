import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/features/moment/moment_strings.dart';
import 'package:general/src/features/moment/presentation/moment_nav_tab.dart';

/// Owner decision 2026-11-12: the name of the moments feature is not part of a theme. "Moments" (Arabic: the moments) is fixed inside
/// the feature, so the tab, the page tab and the toasts read it whatever look any page is given.
void main() {
  tearDown(Look.reset);

  test('the bottom-bar tab is Moments in every look, including the look the feature used to register', () {
    expect(momentNavTab.drawnLabelKey, 'Moments');
    for (final look in ['news', 'classic', 'tabloid', '']) {
      Look.apply({'moments.wording': look, 'moments.other': look});
      expect(momentNavTab.drawnLabelKey, 'Moments', reason: 'look "$look"');
    }
    expect(MomentStrings.moment, 'Moment');
    expect(MomentStrings.profileTabMoments, 'Moments');
  });

  test('the feature declares no wording page and carries no News text in its code', () {
    final files = Directory('lib/src/features/moment').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));
    for (final f in files) {
      final src = f.readAsStringSync();
      expect(src.contains('moments.wording'), isFalse, reason: f.path);
      expect(src.contains('MomentLooks'), isFalse, reason: f.path);
      expect(src.contains('MomentWords'), isFalse, reason: f.path);
      expect(RegExp(r'''["'][^"']*\bNews\b[^"']*["']''').hasMatch(src), isFalse, reason: f.path);
    }
    expect(File('lib/src/features/moment/moment_looks.dart').existsSync(), isFalse);
  });
}
