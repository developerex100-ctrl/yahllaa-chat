import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/gift/presentation/messages/gift_chat_line.dart';

/// THE GIFT LINE IS A WIRE FORMAT, NOT A SENTENCE.
///
/// A gift is announced as an ordinary chat message carrying a fixed Arabic
/// text, which every renderer turns into the reader's own language. Two things
/// therefore have to hold, and both broke in production before:
///
///  * EVERY WORDING THAT EXISTS MUST PARSE. Lucky gifts are announced with
///    their own wording ("ارسل هدية حظ") built by LuckyEngine, and it did not
///    match the plain-gift pattern — so the raw Arabic reached readers of all
///    six languages, in the live room and the audio room alike.
///
///  * OLD LINES MUST KEEP PARSING. These messages are sitting in the chat
///    history of live customers. A reader may gain a wording; it may never
///    lose one.
///
/// The samples below are the exact bytes the producers emit — including the
/// double spaces LuckyEngine's string concatenation leaves behind.
void main() {
  // backend: LuckyEngine::getCommentMessage()
  //   "{$number} x ارسل هدية حظ " . " قيمتها {$giftPrice} " . " الى {$to}"
  String luckyWire(int n, int price, String to) =>
      '$n x ارسل هدية حظ  قيمتها $price  الى $to';

  // app: LiveGiftTransport.creditLocalSend()
  String plainWire(int n, int price, String to) =>
      '$n x ارسل هدية قيمتها $price الى $to';

  group('lucky gift', () {
    test('the wording LuckyEngine emits is read as a lucky gift', () {
      final line = GiftChatLine.parse(luckyWire(3, 4500, 'Sara'));

      expect(line, isNotNull);
      expect(line!.isLucky, isTrue);
      expect(line.count, 3);
      expect(line.price, 4500);
      expect(line.recipient, 'Sara');
      expect(line.isWholeAudience, isFalse);
    });

    test('a gift to the whole room is flagged, not shown as "الغرفة"', () {
      // LuckyEngine::getReceiverName writes this word instead of a name.
      final line = GiftChatLine.parse(luckyWire(1, 100, 'الغرفة'));

      expect(line, isNotNull);
      expect(line!.isWholeAudience, isTrue);
    });

    test('it is not mistaken for a plain gift', () {
      // The plain pattern must not swallow the lucky wording: it would strip
      // the word "حظ" and read the line as an ordinary gift.
      expect(GiftChatLine.parse(luckyWire(2, 50, 'Ali'))!.isLucky, isTrue);
    });
  });

  group('plain gift — lines already in customers\' history', () {
    test('the Arabic wording still parses', () {
      final line = GiftChatLine.parse(plainWire(7, 210, 'Omar'));

      expect(line, isNotNull);
      expect(line!.isLucky, isFalse);
      expect(line.count, 7);
      expect(line.price, 210);
      expect(line.recipient, 'Omar');
    });

    test('the older English wording still parses', () {
      final line = GiftChatLine.parse('2 x Send a gift its value 80 to Lina');

      expect(line, isNotNull);
      expect(line!.isLucky, isFalse);
      expect(line.count, 2);
      expect(line.price, 80);
      expect(line.recipient, 'Lina');
    });

    test('several recipients stay on one line', () {
      expect(GiftChatLine.parse(plainWire(1, 10, 'Ali , Sara'))!.recipient,
          'Ali , Sara');
    });
  });

  group('everything else is left alone', () {
    test('an ordinary comment is not a gift line', () {
      expect(GiftChatLine.mentionsGift('مساء الخير'), isFalse);
      expect(GiftChatLine.parse('مساء الخير'), isNull);
      expect(GiftChatLine.parse('Send a gift'), isNull);
    });

    test('a gift-looking line that does not parse is still recognised', () {
      // mentionsGift stays looser than parse on purpose: such a line is shown
      // as it arrived rather than run through the ordinary comment path.
      const malformed = 'hello 5 x ارسل هدية قيمتها 10 الى Ali';
      expect(GiftChatLine.mentionsGift(malformed), isTrue);
      expect(GiftChatLine.parse(malformed), isNull);
    });

    test('every wording the readers accept is announced by mentionsGift', () {
      for (final wire in [
        luckyWire(1, 1, 'Ali'),
        plainWire(1, 1, 'Ali'),
        '1 x Send a gift its value 1 to Ali',
      ]) {
        expect(GiftChatLine.mentionsGift(wire), isTrue, reason: wire);
        expect(GiftChatLine.parse(wire), isNotNull, reason: wire);
      }
    });
  });
}
