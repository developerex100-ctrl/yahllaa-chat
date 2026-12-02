import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/mall/presentation/component/nine_patch_bubble.dart';

/// issue #586. VIP1's chat bubble (ware 1008, "Bubble Frame") is a
/// 164x164 PNG whose frame sits in the middle with transparent bands above and
/// below. The chat drew it with `BoxFit.fill` on a box as tall as one line of
/// text, which squashed the frame into a thin golden line across the message.
///
/// The test art reproduces that shape: a 150x78 frame centred in a 164x164
/// canvas, four distinctly coloured 30x30 corner blocks, a dark 6px border,
/// transparent inside. The bubble is rendered for a one-line and a five-line
/// box and its pixels are read back.
void main() {
  const canvas = 164;
  const frame = Rect.fromLTWH(7, 43, 150, 78);
  const corner = 30.0;

  const red = Color(0xFFFF0000);
  const green = Color(0xFF00FF00);
  const blue = Color(0xFF0000FF);
  const yellow = Color(0xFFFFFF00);
  const dark = Color(0xFF333333);

  late Directory tmp;
  late String artPath;

  Future<Uint8List> paintArt() async {
    final recorder = ui.PictureRecorder();
    final c = Canvas(recorder);
    final border = Paint()..color = dark;
    // 6px border around the frame.
    c.drawRect(Rect.fromLTWH(frame.left, frame.top, frame.width, 6), border);
    c.drawRect(Rect.fromLTWH(frame.left, frame.bottom - 6, frame.width, 6), border);
    c.drawRect(Rect.fromLTWH(frame.left, frame.top, 6, frame.height), border);
    c.drawRect(Rect.fromLTWH(frame.right - 6, frame.top, 6, frame.height), border);
    void block(double x, double y, Color color) =>
        c.drawRect(Rect.fromLTWH(x, y, corner, corner), Paint()..color = color);
    block(frame.left, frame.top, red);
    block(frame.right - corner, frame.top, green);
    block(frame.left, frame.bottom - corner, blue);
    block(frame.right - corner, frame.bottom - corner, yellow);
    final image = await recorder.endRecording().toImage(canvas, canvas);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    return bytes!.buffer.asUint8List();
  }

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_bubble_test');
    artPath = '${tmp.path}/bubble1008.png';
    await TestWidgetsFlutterBinding.ensureInitialized()
        .runAsync(() async => File(artPath).writeAsBytes(await paintArt()));
  });

  tearDownAll(() {
    try {
      if (tmp.existsSync()) tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows keeps a decoded file open a moment; the OS temp dir is cleaned.
    }
  });

  setUp(BubbleArtLoader.clearForTest);

  /// Renders a bubble of [height] x [width] and returns its pixels at 1:1.
  Future<ByteData> render(
    WidgetTester tester, {
    required double width,
    required double height,
    String? path,
  }) async {
    final key = GlobalKey();
    // Decode in the real zone first (file IO and the image codec do not run
    // under the test's fake async); the widget then finds the art ready.
    await tester.runAsync(() => BubbleArtLoader.load(path ?? artPath));
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: RepaintBoundary(
          key: key,
          child: NinePatchBubbleFrame(
            filePath: path ?? artPath,
            width: width,
            fallback: (_) => const SizedBox(key: ValueKey('fallback')),
            child: SizedBox(height: height),
          ),
        ),
      ),
    ));
    await tester.pump();
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final data = await tester.runAsync(() async {
      final image = await boundary.toImage();
      return image.toByteData(format: ui.ImageByteFormat.rawRgba);
    });
    final box = boundary.size;
    expect(box.width, width);
    expect(box.height, height);
    return data!;
  }

  Color px(ByteData d, int w, int x, int y) {
    final o = (y * w + x) * 4;
    return Color.fromARGB(
        d.getUint8(o + 3), d.getUint8(o), d.getUint8(o + 1), d.getUint8(o + 2));
  }

  bool near(Color a, Color b) =>
      a.a > 0.78 &&
      (a.r - b.r).abs() < 0.24 &&
      (a.g - b.g).abs() < 0.24 &&
      (a.b - b.b).abs() < 0.24;

  int run(ByteData d, int w, int h, Color color, {required bool horizontal}) {
    var n = 0;
    final limit = horizontal ? w : h;
    for (var i = 0; i < limit; i++) {
      final p = horizontal ? px(d, w, i, 2) : px(d, w, 2, i);
      if (!near(p, color)) break;
      n++;
    }
    return n;
  }

  test('the art loader finds the painted frame inside the transparent margins',
      () async {
    final art = await TestWidgetsFlutterBinding.ensureInitialized()
        .runAsync(() => BubbleArtLoader.load(artPath));
    expect(art, isNotNull);
    expect(art!.painted, frame);
  });

  testWidgets('ONE line: the whole frame is drawn, corners stay square',
      (tester) async {
    const w = 270, h = 40;
    final d = await render(tester, width: w.toDouble(), height: h.toDouble());

    // Trimmed: the very first pixel is the frame, not transparent margin.
    expect(near(px(d, w, 0, 0), red), isTrue, reason: 'top-left block');
    expect(near(px(d, w, w - 1, 0), green), isTrue, reason: 'top-right block');
    expect(near(px(d, w, 0, h - 1), blue), isTrue, reason: 'bottom-left block');
    expect(near(px(d, w, w - 1, h - 1), yellow), isTrue,
        reason: 'bottom-right block');
    // Edges run between the corners; the inside stays empty (text shows).
    expect(near(px(d, w, w ~/ 2, 1), dark), isTrue, reason: 'top edge');
    expect(near(px(d, w, w ~/ 2, h - 2), dark), isTrue, reason: 'bottom edge');
    expect(px(d, w, w ~/ 2, h ~/ 2).a, 0, reason: 'the middle is clear');

    // Proportion: corners shrink uniformly, never one axis only.
    final scale = math.min(1.0, math.min(w / frame.width, h / frame.height));
    final expected = (corner * scale).round();
    final rx = run(d, w, h, red, horizontal: true);
    final ry = run(d, w, h, red, horizontal: false);
    expect((rx - ry).abs(), lessThanOrEqualTo(2),
        reason: 'a corner block must stay square (was $rx x $ry)');
    expect((rx - expected).abs(), lessThanOrEqualTo(2));
  });

  testWidgets('FIVE lines: corners at the art\'s own size, edges stretched',
      (tester) async {
    const w = 270, h = 150;
    final d = await render(tester, width: w.toDouble(), height: h.toDouble());

    expect(near(px(d, w, 0, 0), red), isTrue);
    expect(near(px(d, w, w - 1, h - 1), yellow), isTrue);
    final rx = run(d, w, h, red, horizontal: true);
    final ry = run(d, w, h, red, horizontal: false);
    expect((rx - corner).abs(), lessThanOrEqualTo(2), reason: 'natural size');
    expect((ry - corner).abs(), lessThanOrEqualTo(2), reason: 'natural size');
    expect(near(px(d, w, w ~/ 2, 1), dark), isTrue, reason: 'top edge stretched');
    expect(near(px(d, w, 2, h ~/ 2), dark), isTrue, reason: 'left edge stretched');
    expect(px(d, w, w ~/ 2, h ~/ 2).a, 0);
  });

  testWidgets('a file that cannot be sliced falls back instead of vanishing',
      (tester) async {
    final junk = '${tmp.path}/junk.png';
    File(junk).writeAsBytesSync([1, 2, 3, 4]);
    await tester.runAsync(() async {
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: NinePatchBubbleFrame(
          filePath: junk,
          fallback: (_) => const SizedBox(key: ValueKey('fallback')),
          child: const SizedBox(height: 10),
        ),
      ));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    expect(find.byKey(const ValueKey('fallback')), findsOneWidget);
  });
}
