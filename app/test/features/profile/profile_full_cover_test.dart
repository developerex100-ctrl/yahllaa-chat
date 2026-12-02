import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/ui/app_tokens.dart';
import 'package:general/src/features/profile/presentation/common/profile_full_cover.dart';

/// A cover is drawn whole: the picture with BoxFit.contain over the full header box (so a tall and a wide one are never cut),
/// a blurred copy behind it, and the header keeps its height whatever the picture is.
///
/// Mutation: change the contain in ProfileFullCover to cover and the fit expectations fail.
/// The screenshots are written only when MENNA_COVER_SHOTS names a folder.
final String? _shots = Platform.environment['MENNA_COVER_SHOTS'];
const _headerHeight = 300.0;

/// A real picture with a marker on each corner, [w]x[h] pixels.
Future<Uint8List> _picture(int w, int h, Color a, Color b) async {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  c.drawRect(
    Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
    Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(w.toDouble(), h.toDouble()),
        [a, b],
      ),
  );
  // Orange markers on the four corners: a cut shows as a missing marker. No frame: the test picture has no white edge of its own.
  for (final o in [
    Offset.zero,
    Offset(w - 40.0, 0),
    Offset(0, h - 40.0),
    Offset(w - 40.0, h - 40.0),
  ]) {
    c.drawRect(o & const Size(40, 40), Paint()..color = Colors.orange);
  }
  c.drawCircle(Offset(w / 2, h / 2), w / 5, Paint()..color = Colors.black54);
  final img = await rec.endRecording().toImage(w, h);
  return (await img.toByteData(
    format: ui.ImageByteFormat.png,
  ))!.buffer.asUint8List();
}

Widget _app(Widget header) => ScreenUtilInit(
  designSize: const Size(375, 812),
  builder:
      (_, __) => MaterialApp(
        home: Scaffold(
          body: Center(
            child: RepaintBoundary(
              key: const ValueKey('shot'),
              child: SizedBox(width: 360, height: _headerHeight, child: header),
            ),
          ),
        ),
      ),
);

Future<void> _save(WidgetTester t, String name) async {
  final dir = _shots;
  if (dir == null) return;
  await t.runAsync(() async {
    final b = t.firstRenderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('shot')),
    );
    final img = await b.toImage(pixelRatio: 2);
    final bytes =
        (await img.toByteData(
          format: ui.ImageByteFormat.png,
        ))!.buffer.asUint8List();
    await Directory(dir).create(recursive: true);
    await File('$dir/$name.png').writeAsBytes(bytes);
  });
}

/// The test font has no Arabic glyphs: the screenshot borrows the system Arabic font when the machine has one.
Future<void> _arabicFont() async {
  final f = File('C:/Windows/Fonts/tahoma.ttf');
  if (!f.existsSync()) return;
  final loader = FontLoader('ShotArabic')
    ..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
  await loader.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_arabicFont);
  for (final c in [
    ('tall 9:16', 540, 960, 'tall'),
    ('wide 16:9', 960, 540, 'wide'),
  ]) {
    testWidgets(
      '${c.$1} cover: contain over the whole header box, blur behind, height fixed',
      (t) async {
        final bytes = await t.runAsync(
          () => _picture(c.$2, c.$3, Colors.teal, Colors.deepPurple),
        );
        await t.pumpWidget(
          _app(
            Stack(
              fit: StackFit.expand,
              children: [
                ProfileFullCover(
                  url: 'x',
                  imageBuilder:
                      (fit) => Image.memory(
                        bytes!,
                        fit: fit,
                        width: double.infinity,
                        height: double.infinity,
                      ),
                ),
                const Directionality(
                  textDirection: TextDirection.rtl,
                  child: Align(
                    alignment: AlignmentDirectional.bottomStart,
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        'عمر  ·  معرّف 1048576',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontFamily: 'ShotArabic',
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await t.pump();

        final images = t.widgetList<Image>(find.byType(Image)).toList();
        final full = images.singleWhere((i) => i.fit == BoxFit.contain);
        expect(
          images.map((i) => i.fit),
          containsAll([BoxFit.contain, BoxFit.cover]),
        );
        expect(
          images.where((i) => i.fit == BoxFit.cover),
          hasLength(1),
          reason: 'the blur copy',
        );
        expect(full.fit, BoxFit.contain);

        final box = t.getSize(find.byKey(const ValueKey('cover_full')));
        expect(
          box,
          const Size(360, _headerHeight),
          reason: 'the picture is given the whole header',
        );
        expect(
          t.getSize(find.byKey(const ValueKey('shot'))).height,
          _headerHeight,
        );
        expect(find.byKey(const ValueKey('cover_blur')), findsOneWidget);
        expect(find.byType(ImageFiltered), findsOneWidget);
        await _save(t, c.$4);
      },
    );
  }

  testWidgets(
    'a tap on the blurred margin of a cover counts as a tap on the cover (the whole box opens the viewer)',
    (t) async {
      final bytes = await t.runAsync(
        () => _picture(540, 960, Colors.teal, Colors.indigo),
      );
      var taps = 0;
      await t.pumpWidget(
        _app(
          InkWell(
            onTap: () => taps++,
            child: ProfileFullCover(
              url: 'x',
              imageBuilder:
                  (fit) => Image.memory(
                    bytes!,
                    fit: fit,
                    width: double.infinity,
                    height: double.infinity,
                  ),
            ),
          ),
        ),
      );
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await t.pump();
      final box = find.byKey(const ValueKey('shot'));
      await t.tapAt(t.getTopLeft(box) + const Offset(10, 100));
      await t.tapAt(t.getCenter(box));
      expect(taps, 2);
    },
  );
  scrimTests();
  test(
    'the visitor header draws no scrim of its own (the cover has the only one)',
    () {
      final src =
          File(
            'lib/src/features/profile/presentation/visitor_profile/widgets/visitor_profile_header.dart',
          ).readAsStringSync();
      expect(src.contains('LinearGradient'), isFalse);
    },
  );
  testWidgets(
    'swapping a tall cover for a wide one leaves the header height alone',
    (t) async {
      final tall = await t.runAsync(
        () => _picture(540, 960, Colors.orange, Colors.red),
      );
      final wide = await t.runAsync(
        () => _picture(960, 540, Colors.blue, Colors.green),
      );
      Widget cover(Uint8List b) => ProfileFullCover(
        url: 'x',
        imageBuilder:
            (fit) => Image.memory(
              b,
              fit: fit,
              width: double.infinity,
              height: double.infinity,
            ),
      );
      await t.pumpWidget(_app(cover(tall!)));
      final h1 = t.getSize(find.byKey(const ValueKey('shot'))).height;
      await t.pumpWidget(_app(cover(wide!)));
      expect(t.getSize(find.byKey(const ValueKey('shot'))).height, h1);
    },
  );
}

/// The name and the ID of the header sit on a black fade from the bottom edge: 35% of the header high, 0.65 black at the edge,
/// clear at its top, over the picture and its blur (it is the last layer of the cover), and the header draws no second one.
///
/// Mutation: drop the ProfileCoverScrim from ProfileFullCover and the height, colours and order expectations fail.
void scrimTests() {
  testWidgets(
    'the scrim is 35% of the header, black 0.65 at the bottom edge and clear at the top, over both layers',
    (t) async {
      final bytes = await t.runAsync(
        () => _picture(960, 540, Colors.white, Colors.yellow),
      );
      await t.pumpWidget(
        _app(
          ProfileFullCover(
            url: 'x',
            imageBuilder:
                (fit) => Image.memory(
                  bytes!,
                  fit: fit,
                  width: double.infinity,
                  height: double.infinity,
                ),
          ),
        ),
      );
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await t.pump();
      final scrim = find.byKey(const ValueKey('cover_scrim'));
      expect(t.getSize(scrim).height, closeTo(_headerHeight * 0.35, 0.01));
      expect(
        t.getBottomLeft(scrim).dy,
        t.getBottomLeft(find.byKey(const ValueKey('shot'))).dy,
      );
      final g =
          (t.widget<DecoratedBox>(scrim).decoration as BoxDecoration).gradient!
              as LinearGradient;
      expect(g.begin, Alignment.bottomCenter);
      expect(g.colors.first.a, closeTo(0.65, 0.01));
      expect(g.colors.first.r, closeTo(AppRole.coverBlack.r, 0.001), reason: 'the scrim role, not a fixed black');
      expect(g.colors.last.a, 0);
      final stack = t.widget<Stack>(
        find
            .descendant(
              of: find.byType(ProfileFullCover),
              matching: find.byType(Stack),
            )
            .first,
      );
      expect(
        stack.children.last,
        isA<ProfileCoverScrim>(),
        reason: 'over the picture and the blur',
      );
      await _save(t, 'wide_light');
    },
  );
}
