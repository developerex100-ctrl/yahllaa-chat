import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/room_exit_ui.dart';

/// app#360-5c: the panel a room opens when it is left is a port; the live
/// stream asks it, the audio room answers it.
void main() {
  tearDown(RoomExitUi.clear);

  testWidgets('with nothing registered, opening it does nothing and does not throw',
      (t) async {
    await t.pumpWidget(Builder(builder: (c) {
      expect(RoomExitUi.available, isFalse);
      return const SizedBox();
    }));
    late BuildContext ctx;
    await t.pumpWidget(Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    }));
    await RoomExitUi.show(ctx);
  });

  testWidgets('the registered panel is opened with the room screen context',
      (t) async {
    BuildContext? got;
    RoomExitUi.provide((c) async => got = c);
    late BuildContext ctx;
    await t.pumpWidget(Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    }));

    await RoomExitUi.show(ctx);

    expect(RoomExitUi.available, isTrue);
    expect(identical(got, ctx), isTrue);
  });

  testWidgets('registering again replaces it, clear() removes it', (t) async {
    var first = 0, second = 0;
    RoomExitUi.provide((_) async => first++);
    RoomExitUi.provide((_) async => second++);
    late BuildContext ctx;
    await t.pumpWidget(Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    }));
    await RoomExitUi.show(ctx);
    expect([first, second], [0, 1]);

    RoomExitUi.clear();
    expect(RoomExitUi.available, isFalse);
  });

  test('the room module registers its side panel as the exit UI', () {
    final src = File('lib/src/features/room/room_module.dart')
        .readAsStringSync()
        .replaceAll('\r\n', '\n');
    expect(src.contains('RoomExitUi.provide(ExitSidePanelOverlay.show)'), isTrue);
  });
}
