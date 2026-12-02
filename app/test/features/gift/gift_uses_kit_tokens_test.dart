import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The gift and lucky_gift features size, space and write text with the kit and draw people with the kit's avatar: a gap, a radius, a padding or a
/// font size is a token (AppSpace, AppRadius, AppText), the bottom number list is the kit's sheet, and a person's picture is UserImage.
void main() {
  final forbidden = <String, RegExp>{
    'raw gap (N.hBox / N.wBox)': RegExp(r'(?<![\w.])\d+(\.\d+)?\.(h|w)Box\b'),
    'raw radius (N.radius)': RegExp(r'(?<![\w.])\d+(\.\d+)?\.radius\b'),
    'raw padding number': RegExp(r'context\.padding(All|Symmetric|Only)\([^)]*(?<![\w.])\d+(\.\d+)?\s*[,)]'),
    'raw font size (N.sp in a TextStyle or copyWith)': RegExp(r'fontSize:\s*\d+(\.\d+)?\.sp'),
    'raw TextStyle with a size': RegExp(r'(?<![\w])TextStyle\([^)]*fontSize'),
    'own dialog route': RegExp(r'\bshowGeneralDialog\b'),
    'raw font family': RegExp(r'''fontFamily:\s*["']'''),
  };
  // geometry the kit has no token for: the offset of the number list from the screen edge
  final allowed = RegExp(r'start:\s*150\b');

  List<File> files() => [
        for (final d in ['lib/src/features/gift', 'lib/src/features/lucky_gift']) ...Directory(d).listSync(recursive: true).whereType<File>(),
      ].where((f) => f.path.endsWith('.dart')).toList();

  test('no gap, radius, padding, font size, dialog route or font family is written by hand', () {
    final hits = <String>[];
    for (final f in files()) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (line.trimLeft().startsWith('//') || allowed.hasMatch(line)) continue;
        forbidden.forEach((name, re) {
          if (re.hasMatch(line)) hits.add('${f.path}:${i + 1} [$name] ${line.trim()}');
        });
      }
    }
    expect(hits, isEmpty, reason: hits.join('\n'));
  });

  test('the people of the send sheet are the kit UserImage, not a hand-made CircleAvatar', () {
    final src = File('lib/src/features/gift/presentation/view/component/normal_gift/gift_users.dart').readAsStringSync();
    expect(src.contains('CircleAvatar'), isFalse);
    expect(RegExp(r'UserImage\(').allMatches(src).length, 3, reason: 'the three lists (the chips, the list and the mico row) draw people with UserImage');
  });

  test('the number list opens as the kit sheet and the supporters page is the kit scaffold', () {
    final bar = File('lib/src/features/gift/presentation/view/component/normal_gift/gift_bottom_bar.dart').readAsStringSync();
    expect(bar.contains('showAppBottomSheet<void>('), isTrue);
    expect(File('lib/src/features/gift/presentation/view/component/normal_gift/global_dialog.dart').existsSync(), isFalse);
    final screen = File('lib/src/features/gift/presentation/supporters/supporters_screen.dart').readAsStringSync();
    expect(screen.contains('AppScaffold('), isTrue);
    expect(RegExp(r'(?<![\w])Scaffold\(').hasMatch(screen), isFalse);
  });
}
