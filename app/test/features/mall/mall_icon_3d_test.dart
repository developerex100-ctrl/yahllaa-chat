import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/widgets/image_widget.dart';
import 'package:general/src/features/mall/mall_module.dart';

/// The store's profile entry shows the 3D `mall.webp` in every look, square and with no tint. Set MALL_ICON_SHOTS_DIR to also write
/// the light and dark pictures.
void main() {
  const asset = 'lib/src/features/mall/assets/icons/mall.webp';

  ImageWidget iconIn(ProfileMenuSkin skin) {
    final build = mallMenuEntry.iconBuilders[skin] ?? mallMenuEntry.iconBuilder;
    return build(_Ctx()) as ImageWidget;
  }

  test('the entry draws mall.webp in the classic card and every themed look, untinted and square', () {
    final classic = mallMenuEntry.iconBuilder(_Ctx()) as ImageWidget;
    final all = [classic, ...mallMenuEntry.iconBuilders.values.map((b) => b(_Ctx()) as ImageWidget)];
    expect(mallMenuEntry.iconBuilders, isNotEmpty);
    for (final icon in all) {
      expect(icon.image, asset);
      expect(icon.color, isNull);
      expect(icon.width, icon.height);
    }
    expect(File(asset).existsSync(), isTrue);
    expect(File('lib/src/features/mall/assets/icons/mall_shopping.png').existsSync(), isFalse);
    expect(iconIn(ProfileMenuSkin('grid')).image, asset);
  });

  final out = Platform.environment['MALL_ICON_SHOTS_DIR'];
  for (final dark in [false, true]) {
    testWidgets('picture ${dark ? 'dark' : 'light'}', skip: out == null || out.isEmpty, (tester) async {
      final key = GlobalKey();
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          key: key,
          child: Container(
            color: dark ? const Color(0xFF121212) : Colors.white,
            padding: const EdgeInsets.all(24),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              mallMenuEntry.iconBuilder(_Ctx()),
              const SizedBox(width: 24),
              mallMenuEntry.iconBuilders.values.first(_Ctx()),
              const SizedBox(width: 24),
              const ImageWidget(image: asset, height: 192, width: 192),
            ]),
          ),
        ),
      ));
      await tester.runAsync(() => precacheImage(const AssetImage(asset), tester.element(find.byType(Row))));
      await tester.pump();
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final img = await boundary.toImage(pixelRatio: 2);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory(out!).createSync(recursive: true);
        File('$out/mall_${dark ? 'dark' : 'light'}.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    });
  }
}

class _Ctx extends Fake implements BuildContext {}
