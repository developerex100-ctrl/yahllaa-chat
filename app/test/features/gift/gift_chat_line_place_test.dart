import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/gift/presentation/messages/gift_chat_line_view.dart';

/// The room and the live chat read a gift announcement in the reader's language by asking the `gift.chat_line` place; the
/// wire protocol lives in the gift feature, so neither chat imports it.
void main() {
  tearDown(Places.clear);

  String? ask(String wire) => Places.entry('gift.chat_line', 'gift')
      ?.get<String? Function(String)>('localize')
      ?.call(wire);

  test('nobody fills it: the chat shows the text as it arrived', () {
    expect(ask('2 x ارسل هدية قيمتها 80 الى Sara'), isNull);
  });

  test('the gift feature fills it with the localizer, and an ordinary comment answers null', () {
    Places.register('gift.chat_line', PlaceEntry(id: 'gift', data: {'localize': GiftChatLineView.localized}));
    expect(ask('hello'), isNull);
    expect(ask('2 x ارسل هدية قيمتها 80 الى Sara'), contains('Sara'));
  });

  test('GiftModule fills the place', () {
    expect(File('lib/src/features/gift/gift_module.dart').readAsStringSync(), contains("'gift.chat_line'"));
  });

  test('the room and the live chat ask the place and import no gift file', () {
    for (final f in [
      'lib/src/features/room/presentation/component/messages/messages_view.dart',
      'lib/src/features/live/presentation/component/messages/live_messages_view.dart',
    ]) {
      final s = File(f).readAsStringSync();
      expect(s, contains("Places.entry('gift.chat_line', 'gift')"), reason: f);
      expect(s, isNot(contains('GiftChatLine')), reason: f);
      expect(s, isNot(contains('features/gift/')), reason: f);
    }
  });
}
