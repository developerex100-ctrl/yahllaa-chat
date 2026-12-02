// The big profile header's identity block on a light, busy cover (a neutral generated one: a grey gradient with dark bars, no photo of anybody)
// with its scrims, 12 icons from the features' own assets in place of the admin-uploaded badges, and plain painted marks. 360 wide, Arabic
// and English. The white name must hold 4.5:1 on the picture under it, on this cover and on a plain white one.
// Make or renew the pictures with: flutter test test/features/profile/profile_header_contrast_test.dart --update-goldens
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/profile/presentation/common/profile_full_cover.dart';
import 'package:general/src/features/profile/presentation/common/profile_image_sizes.dart';

import '../../support/golden_fonts.dart';

const _icons = 'lib/src/features/';

const _badgeFiles = [
  '${_icons}ranking/assets/icons/icon_cr_crown_1.webp',
  '${_icons}badges/assets/icons/badges_192.webp',
  '${_icons}achievement/assets/icons/medals_192.webp',
  '${_icons}levels/assets/icons/levels.webp',
  '${_icons}vip/assets/icons/vip.webp',
  '${_icons}live/assets/images/room_rank_badge.webp',
  '${_icons}profile/assets/me_looks/mico/badge.webp',
  '${_icons}profile/assets/me_looks/icons/ic_me_vip.webp',
  '${_icons}host_level/assets/images/ic_weekly_level_3.webp',
  '${_icons}host_level/assets/images/ic_weekly_level_7.webp',
  '${_icons}ranking/assets/icons/icon_wr_crown_2.webp',
  '${_icons}room/assets/images/room_rank_badge.webp',
];
const _medalFiles = [
  '${_icons}achievement/assets/icons/medals_192.webp',
  '${_icons}ranking/assets/icons/icon_cr_crown_3.webp',
  '${_icons}badges/assets/icons/badges_192.webp',
  '${_icons}vip/assets/icons/vip.webp',
  '${_icons}levels/assets/icons/levels.webp',
];

const _subject = IdentitySubject(publicId: '222', flagIso: 'EG', age: 31, gender: 1);
const _names = {TextDirection.rtl: 'احمد سمير', TextDirection.ltr: 'Ahmed Samir'};

final Map<String, ui.Image> _loaded = {};

/// The pictures are decoded once, before the scene is built (a file image would need frames the test clock does not give).
Future<void> _load(Iterable<String> files) async {
  for (final f in files) {
    if (_loaded.containsKey(f)) continue;
    final codec = await ui.instantiateImageCodec(await File(f).readAsBytes());
    _loaded[f] = (await codec.getNextFrame()).image;
  }
}

Widget _image(String path, {double? w, double? h, BoxFit fit = BoxFit.contain}) => RawImage(image: _loaded[path], width: w, height: h, fit: fit);

Widget _plate(Color a, Color b, String label, double w) => DecoratedBox(
      decoration: BoxDecoration(gradient: LinearGradient(colors: [a, b]), borderRadius: BorderRadius.circular(40)),
      child: SizedBox(width: w, child: Center(child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700)))),
    );

void _fill() {
  Places.register(
    'user.flag',
    PlaceEntry(id: 'test_flag', data: {
      'builder': (BuildContext c, Map<String, Object?> a) => ClipRRect(
            borderRadius: BorderRadius.circular(a['radius'] as double),
            child: SizedBox(
              width: a['width'] as double,
              height: a['height'] as double,
              child: const Column(children: [
                Expanded(child: ColoredBox(color: Color(0xFFCE1126), child: SizedBox.expand())),
                Expanded(child: ColoredBox(color: Color(0xFFFFFFFF), child: SizedBox.expand())),
                Expanded(child: ColoredBox(color: Color(0xFF000000), child: SizedBox.expand())),
              ]),
            ),
          ),
    }),
  );
  identityMarks.register(IdentityMarkEntry(
    id: 'vip',
    order: 0,
    builder: (c, s, st) => [IdentityMarkBox(height: st.height, aspect: 1, child: SizedBox(width: 42, height: 42, child: DecoratedBox(decoration: const BoxDecoration(color: Color(0xFFB8860B), shape: BoxShape.circle))))],
  ));
  identityMarks.register(IdentityMarkEntry(
    id: 'levels',
    order: 10,
    builder: (c, s, st) => [
      IdentityMarkBox(height: st.height, aspect: 174 / 52, child: SizedBox(width: 174, height: 52, child: _plate(const Color(0xFF1E88E5), const Color(0xFF64B5F6), 'Lv.21', 174))),
      IdentityMarkBox(height: st.height, aspect: 174 / 52, child: SizedBox(width: 174, height: 52, child: _plate(const Color(0xFF5E35B1), const Color(0xFF9575CD), 'Lv.26', 174))),
    ],
  ));
  identityTags.register(IdentityTagEntry(id: 'badges', order: 0, builder: (c, s) => [for (final f in _badgeFiles) _image(f)]));
  identityStrip.register(IdentityStripEntry(id: 'medals', order: 0, builder: (c, s) => [for (final f in _medalFiles) _image(f)]));
}

void _clear() {
  identityChips.clear();
  identityMarks.clear();
  identityTags.clear();
  identityStrip.clear();
  identityDataSources.clear();
  IdentityDirectory.instance.reset();
  Places.clear();
}

Widget _scene({required TextDirection dir, required bool block, required bool plainWhite, GlobalKey? key}) => RepaintBoundary(
      key: key,
      child: ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: goldenTheme(ThemeData(fontFamily: 'AppFont')),
          builder: (context, c) => Directionality(
            textDirection: dir,
            child: DefaultTextStyle.merge(style: const TextStyle(fontFamily: 'AppFont', fontFamilyFallback: ['NotoSansArabic']), child: c!),
          ),
          home: Scaffold(
            body: SizedBox(
              width: 360,
              height: 340,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: plainWhite
                        ? const ColoredBox(color: Color(0xFFFFFFFF))
                        : const _NeutralCover(),
                  ),
                  const Positioned.fill(child: ProfileCoverScrim()),
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: ProfileIdentityScrim(
                      child: Padding(
                        padding: EdgeInsetsDirectional.fromSTEB(16.w, 0, 16.w, 10.h),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // the avatar and its frame take this room in the real header
                            SizedBox(height: 100.h),
                            8.verticalSpace,
                            Opacity(
                              opacity: block ? 1 : 0,
                              child: IdentityHeaderBlock(
                                subject: _subject,
                                name: _names[dir]!,
                                nameStyle: TextStyle(color: AppRole.onDark, fontSize: 18.sp, fontWeight: FontWeight.w700),
                              ),
                            ),
                            // the cover's page dots sit in this band, under the block
                            ProfileImageSizes.coverDotsBand.hBox,
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 8,
                    left: 0,
                    right: 0,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [for (var i = 0; i < 6; i++) Container(width: 5, height: 5, margin: const EdgeInsets.symmetric(horizontal: 3), decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: i == 2 ? 1 : 0.5)))],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

double _luminance(int r, int g, int b) {
  double lin(int v) {
    final c = v / 255;
    return c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b);
}

class _StripePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x33888888)
      ..strokeWidth = 6;
    for (var x = -size.height; x < size.width; x += 22) {
      canvas.drawLine(Offset(x, 0), Offset(x + size.height, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// A light, busy stand-in for a cover photo: a grey sky-to-sea gradient with light diagonal stripes.
class _NeutralCover extends StatelessWidget {
  const _NeutralCover();

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF2F2F2), Color(0xFFD0D0D0), Color(0xFF9A9A9A)]),
          ),
        ),
        // a busy pattern a photo would have, in light greys only: no block of dark under the name
        CustomPaint(painter: _StripePainter()),
      ],
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadGoldenFonts();
  });
  setUp(() {
    _clear();
    _fill();
  });
  tearDown(_clear);

  Future<void> pump(WidgetTester tester, TextDirection dir, {bool block = true, bool plainWhite = false, GlobalKey? key}) async {
    tester.view.physicalSize = const Size(360, 340);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
        await tester.runAsync(() => _load([..._badgeFiles, ..._medalFiles]));
    await tester.pumpWidget(_scene(dir: dir, block: block, plainWhite: plainWhite, key: key));
    await tester.pump(const Duration(milliseconds: 100));
  }

  for (final dir in TextDirection.values) {
    final tag = dir == TextDirection.rtl ? 'ar' : 'en';

    testWidgets('12 feature icons as badges, light generated cover: $tag', (tester) async {
      final key = GlobalKey();
      await pump(tester, dir, key: key);
      await expectLater(find.byKey(key), matchesGoldenFile('goldens/profile_header_neutral_$tag.png'));
    });

    for (final plain in [false, true]) {
      testWidgets('the white name holds 4.5:1 on the picture under it ($tag, ${plain ? 'white cover' : 'light cover'})', (tester) async {
        await pump(tester, dir, plainWhite: plain);
        final nameRect = tester.getRect(find.byKey(const ValueKey('identity_header_name')));
        // the same scene with the block hidden: what is behind the name
        final key = GlobalKey();
        await pump(tester, dir, block: false, plainWhite: plain, key: key);
        late ByteData data;
        await tester.runAsync(() async {
          final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage();
          data = (await image.toByteData())!;
        });
        var worst = 0.0;
        for (var y = nameRect.top.floor(); y < nameRect.bottom.ceil(); y++) {
          for (var x = nameRect.left.floor(); x < nameRect.right.ceil(); x++) {
            final i = (y * 360 + x) * 4;
            worst = worst > _luminance(data.getUint8(i), data.getUint8(i + 1), data.getUint8(i + 2))
                ? worst
                : _luminance(data.getUint8(i), data.getUint8(i + 1), data.getUint8(i + 2));
          }
        }
        final ratio = (1.0 + 0.05) / (worst + 0.05);
        expect(ratio, greaterThanOrEqualTo(4.5), reason: 'white name on the brightest pixel behind it: $ratio:1');
      });
    }
  }
}
