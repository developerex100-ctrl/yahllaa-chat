import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/animated_asset_renderers.dart';
import 'package:general/src/features/animated_media/animated_kind.dart';
import 'package:general/src/features/animated_media/widgets/show_svga.dart';
import 'package:general/src/features/room/home_looks/nuo/nuo_animated_frame.dart';
import 'package:general/src/features/room/room_assets.dart';
import 'package:visibility_detector/visibility_detector.dart';

class _Bundle extends CachingAssetBundle {
  _Bundle({required this.hasSvga});
  final bool hasSvga;

  @override
  Future<ByteData> load(String key) async {
    if (key.endsWith('.svga')) {
      if (!hasSvga) throw FlutterError('no svga');
      return ByteData(4);
    }
    return rootBundle.load(key);
  }
}

Widget _host(bool hasSvga) => DefaultAssetBundle(
      bundle: _Bundle(hasSvga: hasSvga),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Column(children: [
          for (final p in [(RoomAssets.naddyTop1, RoomAssets.naddyFrame1), (RoomAssets.naddyTop2, RoomAssets.naddyFrame2), (RoomAssets.naddyTop3, RoomAssets.naddyFrame3)])
            SizedBox(width: 90, height: 100, child: NuoAnimatedFrame(svga: p.$1, still: p.$2)),
        ]),
      ),
    );

void main() {
  VisibilityDetectorController.instance.updateInterval = Duration.zero;

  setUpAll(() {
    animatedAssetRenderers.register(AnimatedAssetRenderer(
      id: 'test.nuo_frame_svga',
      kind: AnimatedKind.svgaPlayer,
      build: (context, r) => ShowSVGA(svgaAssetPath: r.assetPath, fit: r.fit, pauseWhenHidden: r.pauseWhenHidden),
    ));
  });

  test('the three owner clips are real assets of the room feature', () {
    for (final a in [RoomAssets.naddyTop1, RoomAssets.naddyTop2, RoomAssets.naddyTop3]) {
      expect(a.endsWith('.svga'), isTrue);
    }
  });

  testWidgets('the three places draw the animated clip, with the playback stopped off screen', (tester) async {
    await tester.pumpWidget(_host(true));
    await tester.pump();
    await tester.pump();
    final clips = tester.widgetList<ShowSVGA>(find.byType(ShowSVGA)).toList();
    expect(clips.length, 3);
    expect(clips.map((c) => c.svgaAssetPath), [RoomAssets.naddyTop1, RoomAssets.naddyTop2, RoomAssets.naddyTop3]);
    expect(clips.every((c) => c.pauseWhenHidden), isTrue);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('a clip that cannot be read falls back to the still frame', (tester) async {
    await tester.pumpWidget(_host(false));
    await tester.pump();
    await tester.pump();
    expect(find.byType(ShowSVGA), findsNothing);
    expect(find.byType(Image), findsNWidgets(3));
  });
}
