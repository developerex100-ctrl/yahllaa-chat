// The entrance effect (wabble) must carry the user's name. Wabbles
// uploaded without a key map have no text slot, so the SVGA branch drew
// nothing. The name is now drawn into the animation's own banner sprite, so
// it follows the asset's right-to-left motion frame by frame.
import 'package:flutter/painting.dart';
import 'package:flutter_svga/flutter_svga.dart';
import 'package:flutter_svga/src/proto/svga.pb.dart'
    show SpriteEntity, Layout;
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/show_entro_widget.dart';

class _Recorder implements Canvas {
  final calls = <String>[];
  @override
  dynamic noSuchMethod(Invocation i) {
    calls.add(i.memberName.toString().replaceAll(RegExp(r'Symbol\("|"\)'), ''));
    return null;
  }
}

FrameEntity _frame(double w, double h, {double? alpha}) {
  final f = FrameEntity()..layout = (Layout()..width = w..height = h);
  if (alpha != null) f.alpha = alpha;
  return f;
}

MovieEntity _banner() => MovieEntity()
  ..sprites.addAll([
    SpriteEntity()
      ..imageKey = 'avatar'
      ..frames.addAll([_frame(60, 60), _frame(60, 60)]),
    SpriteEntity()
      ..imageKey = 'body'
      ..frames.addAll([_frame(400, 80), _frame(400, 80, alpha: 0)]),
  ]);

void main() {
  test('name: whole up to 16 letters, else first word cut with an ellipsis', () {
    expect(entranceDisplayName('QA2 Receiver'), 'QA2 Receiver');
    expect(entranceDisplayName(null), '');
    expect(entranceDisplayName('abcdefghijklmnopqrst uv'), 'abcdefghijklmnop...');
  });

  test('name: the cut is by letters as the user sees them, never between the halves of an emoji or a styled letter', () {
    // 15 letters, then an emoji (two UTF-16 units) and one more letter: a cut at 16 units splits the emoji and the text engine throws on it.
    final cut = entranceDisplayName('123456789012345\u{1F600}x');
    expect(cut, '123456789012345\u{1F600}...');
    expect(cut.codeUnits.where((u) => u >= 0xD800 && u <= 0xDFFF).length, 2, reason: 'the emoji keeps both halves');
    // 16 emoji (32 units) is the whole name by letters: it is not cut.
    final sixteen = List.filled(16, '\u{1F600}').join();
    expect(entranceDisplayName(sixteen), sixteen);
    // a styled letter made of a base and a combining mark counts as one
    expect(entranceDisplayName('a\u0301' * 17), '${'a\u0301' * 16}...');
  });

  test('text slot is found only when the key map names one', () {
    expect(entranceHasTextSlot(null), isFalse);
    expect(entranceHasTextSlot(const {}), isFalse);
    expect(entranceHasTextSlot(const {'img_1': 'avatar'}), isFalse);
    expect(entranceHasTextSlot(const {'img_1': 'avatar', 't': 'text'}), isTrue);
  });

  test('the banner body is the widest sprite, not the avatar', () {
    expect(entranceNameHostKey(_banner()), 'body');
    expect(entranceNameHostKey(MovieEntity()), isNull);
  });

  test('the name is drawn on a visible frame and skipped on a hidden one', () {
    final movie = _banner();
    final dyn = SVGADynamicEntity();
    entranceAttachNameDrawer(movie, dyn, 'body', 'QA2 Receiver Entered the room');
    final drawer = dyn.dynamicDrawer['body']!;

    final shown = _Recorder();
    drawer(shown, 0);
    expect(shown.calls, contains('drawParagraph'));

    final hidden = _Recorder();
    drawer(hidden, 1);
    expect(hidden.calls, isNot(contains('drawParagraph')));
    drawer(hidden, 99);
    expect(hidden.calls, isEmpty);
    expect(dyn.dynamicDrawer.keys, ['body']);
  });
}
