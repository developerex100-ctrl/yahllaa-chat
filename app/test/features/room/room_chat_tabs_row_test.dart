import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/engine/room_chat_tabs.dart';
import 'package:general/src/features/room/presentation/setting/view/widgets/room_chat_tabs_row.dart';

/// The owner's switch for the chat filter row.
void main() {
  Future<void> pump(WidgetTester t, ChatTabsSaver saver,
      void Function(bool) broadcast) async {
    await t.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: RoomChatTabsRow(roomId: 5, saver: saver, broadcast: broadcast),
        ),
      ),
    ));
  }

  setUp(() => RoomChatTabs.enabled.value = false);

  testWidgets('default off; turning on saves, shows the row, tells the room',
      (t) async {
    final saved = <bool>[];
    final sent = <bool>[];
    await pump(t, (id, v) async {
      saved.add(v);
      return true;
    }, sent.add);
    expect(t.widget<AppSwitch>(find.byKey(const Key('room_chat_tabs_switch'))).value,
        isFalse);
    await t.tap(find.byKey(const Key('room_chat_tabs_switch')));
    await t.pump();
    expect(saved, [true]);
    expect(sent, [true]);
    expect(RoomChatTabs.enabled.value, isTrue);
    await t.tap(find.byKey(const Key('room_chat_tabs_switch')));
    await t.pump();
    expect(saved, [true, false], reason: 'false must be written too');
    expect(RoomChatTabs.enabled.value, isFalse);
  });

  testWidgets('a refused save changes nothing and tells nobody', (t) async {
    final sent = <bool>[];
    await pump(t, (id, v) async => false, sent.add);
    await t.tap(find.byKey(const Key('room_chat_tabs_switch')));
    await t.pump();
    expect(sent, isEmpty);
    expect(RoomChatTabs.enabled.value, isFalse);
    await t.pump(const Duration(seconds: 10));
    await t.pump(const Duration(seconds: 1));
  });
}
