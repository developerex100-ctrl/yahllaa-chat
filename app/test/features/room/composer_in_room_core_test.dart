import 'dart:io';

// ignore: implementation_imports
import 'package:easy_localization/src/localization.dart';
// ignore: implementation_imports
import 'package:easy_localization/src/translations.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/message_input.dart';
import 'package:general/src/components/utd_stream/user_in_room_model.dart';
import 'package:general/src/features/room/room_user_row.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/components/utd_stream/special_message.dart';

class _Banner implements SpecialMessage {
  final on = ValueNotifier<bool>(false);
  final sent = <String>[];
  bool priceAsked = false;
  @override
  ValueListenable<bool> get isEnabled => on;
  @override
  void enable() => on.value = true;
  @override
  void disable() => on.value = false;
  @override
  Future<String> fetchPrice() async {
    priceAsked = true;
    return '50';
  }

  @override
  void send({required String roomId, required String message}) =>
      sent.add('$roomId:$message');
  @override
  void received(Map<String, dynamic> payload) {}
  @override
  Widget get rejectionListener => const SizedBox.shrink();
}

Future<void> _pump(
  WidgetTester t, {
  required String roomId,
  required void Function(String, Map<String, dynamic>) onSend,
}) async {
  t.view.physicalSize = const Size(1170, 2532);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(ScreenUtilInit(
    designSize: const Size(390, 844),
    builder: (_, __) => MaterialApp(
      home: Scaffold(
        body: InRoomMessageInput(
          autofocus: false,
          roomIdResolver: () => roomId,
          messageSender: onSend,
          chatBanned: null,
          participantIds: () => Stream.value(const <int>[]),
        ),
      ),
    ),
  ));
  await t.pump();
}

/// app#360 card 4f: the message box lives in room_core, takes everything it
/// needs from its caller (no fallback to the audio room) and names no feature.
void main() {
  setUp(() {
    Localization.load(const Locale('en'), translations: Translations({}));
    BanService.clear();
  });
  tearDown(() {
    BanService.clear();
    SpecialMessages.clear();
    RoomUserRows.clear();
  });

  testWidgets('a message goes out on the channel and room it was given',
      (t) async {
    final sent = <String>[];
    await _pump(t,
        roomId: '77', onSend: (m, d) => sent.add('$m|${d['type']}'));

    await t.enterText(find.byType(TextField), 'hello');
    await t.pump();
    await t.tap(find.byIcon(Icons.send));
    await t.pump();

    expect(sent, ['hello|message']);
  });

  testWidgets('with no special bar provided its switch is not drawn',
      (t) async {
    SpecialMessages.clear();
    await _pump(t, roomId: '1', onSend: (_, __) {});
    expect(find.text('special_message'), findsNothing);
    expect(find.byType(InkWell), findsNothing,
        reason: 'the only InkWell of the box is the special-message switch');
  });

  testWidgets('with the special message on, a message is also sent as a banner',
      (t) async {
    final banner = _Banner()..on.value = true;
    SpecialMessages.provide(banner);
    final sent = <String>[];
    await _pump(t, roomId: '9', onSend: (m, d) => sent.add(m));

    await t.enterText(find.byType(TextField), 'sale');
    await t.pump();
    await t.tap(find.byIcon(Icons.send));
    await t.pump();

    expect(sent, ['sale']);
    expect(banner.sent, ['9:sale']);
  });

  testWidgets('the special-message switch is drawn once a feature provides it, and '
      'gone again after clear()', (t) async {
    SpecialMessages.provide(_Banner());
    await _pump(t, roomId: '1', onSend: (_, __) {});
    expect(find.byType(InkWell), findsOneWidget);

    SpecialMessages.clear();
    await _pump(t, roomId: '1', onSend: (_, __) {});
    expect(find.byType(InkWell), findsNothing);
  });

  test('the composer files name no other feature and no RoomData', () {
    for (final (p, own) in [
      ('lib/src/features/room/engine/message_input.dart', 'room'),
      ('lib/src/features/room/engine/input_board.dart', 'room'),
      ('lib/src/features/live/engine/message_input.dart', 'live'),
      ('lib/src/features/live/engine/input_board.dart', 'live'),
    ]) {
      final src = File(p).readAsStringSync();
      expect(RegExp('src/features/(?!$own/)').hasMatch(src), isFalse, reason: p);
      if (own == 'live') continue;
      expect(src.contains('RoomData'), isFalse, reason: p);
      expect(src.contains('LiveRoomData'), isFalse, reason: p);
    }
  });

  test('an unused row builder is harmless (the mention sheet asks it per user)',
      () {
    RoomUserRows.provide((c, s) => Text('${(s.extras[roomUserRowUserExtra] as UserInRoomModel).name}'));
    expect(RoomUserRows.available, isTrue);
  });
}
