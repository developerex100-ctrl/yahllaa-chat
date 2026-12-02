// An ANIMATED bubble (GIF / animated WebP) used to fall back to the
// stretched plain image with no body inset, so the text could sit on the
// ornaments (app#167 fixed that only for still art). The first frame is now
// decoded to measure the body, and the frames play inside the same nine-slice.
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/mall/presentation/component/chat_bubble_box.dart';
import 'package:general/src/features/mall/presentation/component/nine_patch_bubble.dart';
import 'dart:ui' as ui;

/// 100x80 art: solid body at rows 14..65 and columns 12..87; a crown on the top
/// 14 rows and a pendant on the bottom 14 rows (20px wide) and a wing on each
/// side (9 rows tall), so the
/// painted box is the whole picture and the body sits 14/14/12/12 inside it.
/// Palette index 0 is transparent, 1 and 2 are the two colours of the frames.
List<int> _pixels(int color) {
  return [
    for (var y = 0; y < 80; y++)
      for (var x = 0; x < 100; x++)
        (y >= 14 && y <= 65 && x >= 12 && x <= 87) ||
                ((y < 14 || y > 65) && x >= 40 && x < 60) ||
                ((x < 12 || x > 87) && y >= 36 && y <= 44)
            ? color
            : 0,
  ];
}

/// A two-frame GIF written by hand: LZW with a clear code before every pixel
/// (3-bit codes), which every decoder reads and which needs no dictionary.
List<int> _gif(List<List<int>> frames) {
  final out = <int>[
    ...'GIF89a'.codeUnits,
    100, 0, 80, 0, 0xF1, 0, 0,
    0, 0, 0, 220, 30, 30, 30, 30, 220, 0, 0, 0,
    0x21, 0xFF, 0x0B, ...'NETSCAPE2.0'.codeUnits, 3, 1, 0, 0, 0,
  ];
  for (final px in frames) {
    out.addAll([0x21, 0xF9, 4, 0x09, 10, 0, 0, 0]);
    out.addAll([0x2C, 0, 0, 0, 0, 100, 0, 80, 0, 0]);
    out.add(2);
    final bits = <int>[];
    void put(int code) {
      for (var i = 0; i < 3; i++) {
        bits.add((code >> i) & 1);
      }
    }
    for (final c in px) {
      put(4);
      put(c);
    }
    put(5);
    final bytes = <int>[];
    for (var i = 0; i < bits.length; i += 8) {
      var v = 0;
      for (var j = 0; j < 8 && i + j < bits.length; j++) {
        v |= bits[i + j] << j;
      }
      bytes.add(v);
    }
    for (var i = 0; i < bytes.length; i += 255) {
      final chunk = bytes.sublist(i, i + 255 > bytes.length ? bytes.length : i + 255);
      out.add(chunk.length);
      out.addAll(chunk);
    }
    out.add(0);
  }
  out.add(0x3B);
  return out;
}

String _writeGif() {
  final f = File('${Directory.systemTemp.createTempSync('bub').path}/b.gif')
    ..writeAsBytesSync(_gif([_pixels(1), _pixels(2)]));
  return f.path;
}

const _long =
    'This is a long chat message of ninety eight characters to wrap onto four '
    'lines inside a bubble!!!!!!!';

void main() {
  late String gif;
  setUpAll(() => gif = _writeGif());
  setUp(BubbleArtLoader.clearForTest);

  test('the generated art really is animated', () async {
    // A guard on the fixture: a one-frame file would pass everything below.
    final codec = await ui.instantiateImageCodec(File(gif).readAsBytesSync());
    expect(codec.frameCount, 2);
    codec.dispose();
  });

  testWidgets('the first frame is measured: 14/14/12/12 and frameCount 2',
      (tester) async {
    final art = await tester.runAsync(() => BubbleArtLoader.load(gif));
    expect(art, isNotNull, reason: 'animated art is no longer refused');
    expect(art!.frameCount, 2);
    expect(art.isAnimated, isTrue);
    expect(art.painted, const Rect.fromLTRB(0, 0, 100, 80));
    expect(art.bodyInsetTop, 14);
    expect(art.bodyInsetBottom, 14);
    expect(art.bodyInsetLeft, 12);
    expect(art.bodyInsetRight, 12);
  });

  testWidgets('four lines stay inside the body of an animated bubble',
      (tester) async {
    final art = (await tester.runAsync(() => BubbleArtLoader.load(gif)))!;
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 200,
          child: NinePatchBubbleFrame(
            filePath: gif,
            fallback: (_) => const SizedBox(key: ValueKey('fallback')),
            child: const Padding(
              padding: EdgeInsets.fromLTRB(15, 20, 15, 15),
              child: Text(_long,
                  key: ValueKey('t'), style: TextStyle(fontSize: 13)),
            ),
          ),
        ),
      ),
    ));
    await tester.runAsync(() => Future<void>.delayed(
        const Duration(milliseconds: 300)));
    await tester.pump();
    expect(find.byKey(const ValueKey('fallback')), findsNothing);
    final bubble = tester.getRect(find.byType(NinePatchBubble));
    final text = tester.getRect(find.byKey(const ValueKey('t')));
    expect(text.height, greaterThan(50));
    expect(text.top - bubble.top, greaterThanOrEqualTo(20 + art.bodyInsetTop));
    expect(bubble.bottom - text.bottom,
        greaterThanOrEqualTo(15 + art.bodyInsetBottom));
    expect(text.left - bubble.left, greaterThanOrEqualTo(15 + art.bodyInsetLeft));
    expect(bubble.right - text.right,
        greaterThanOrEqualTo(15 + art.bodyInsetRight));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('ChatBubbleBox over animated art: margin plus the measured band',
      (tester) async {
    await tester.runAsync(() => BubbleArtLoader.load(gif));
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: const MediaQueryData(size: Size(400, 800)),
        child: Align(
          alignment: Alignment.topLeft,
          child: ChatBubbleBox.fromFile(
            filePath: gif,
            child: const Text(_long,
                key: ValueKey('t'), style: TextStyle(fontSize: 13)),
          ),
        ),
      ),
    ));
    await tester.runAsync(() => Future<void>.delayed(
        const Duration(milliseconds: 300)));
    await tester.pump();
    final bubble = tester.getRect(find.byType(NinePatchBubble));
    final text = tester.getRect(find.byKey(const ValueKey('t')));
    expect(text.top - bubble.top, greaterThanOrEqualTo(8 + 14));
    expect(bubble.bottom - text.bottom, greaterThanOrEqualTo(8 + 14));
    expect(text.left - bubble.left, greaterThanOrEqualTo(8 + 12));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the frames play: the painted image changes over time',
      (tester) async {
    await tester.runAsync(() => BubbleArtLoader.load(gif));
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: NinePatchBubbleFrame(
        filePath: gif,
        fallback: (_) => const SizedBox(),
        child: const Text('hi'),
      ),
    ));
    final seen = <Object>{};
    for (var i = 0; i < 8; i++) {
      await tester
          .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pump(const Duration(milliseconds: 150));
      final w = find.byType(NinePatchBubble);
      if (w.evaluate().isNotEmpty) {
        seen.add(tester.widget<NinePatchBubble>(w).art.image);
      }
    }
    expect(seen.length, greaterThanOrEqualTo(2),
        reason: 'at least the first frame and one played frame were drawn');
    await tester.pumpWidget(const SizedBox());
  });
}
