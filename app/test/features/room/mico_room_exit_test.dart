import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/home_looks/mico/mico_stage_styles.dart';
import 'package:general/src/features/room/home_looks/naqi/naqi_stage_styles.dart';
import 'package:general/src/features/room/home_looks/nuo/nuo_stage_styles.dart';

void main() {
  test('the mico room exits at once and draws its share and exit icons white, whatever the palette', () {
    expect(micoTopBarStyle.exitsDirectly, isTrue);
    expect(micoTopBarStyle.ink!(), Colors.white);
  });

  test('every other look keeps the side panel and the palette ink', () {
    for (final s in [naqiTopBarStyle, nuoTopBarStyle]) {
      expect(s.exitsDirectly, isFalse);
      expect(s.ink, isNull);
    }
  });

  test('the header opens the side panel only for a style that does not exit directly, and takes the ink from the style', () {
    final src = File('lib/src/features/room/presentation/component/room_header/room_header.dart').readAsStringSync();
    expect(src, contains('style?.exitsDirectly == true'));
    expect(src, contains('leaveRoomFromPanel('));
    expect('style?.ink?.call()'.allMatches(src).length, 2);
  });
}
