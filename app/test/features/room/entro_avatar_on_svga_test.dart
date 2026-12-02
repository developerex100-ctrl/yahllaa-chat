// A bought wabble has a baked "load failed" avatar placeholder in its
// `Avatar` sprite. The entering user's avatar must replace it, as a circle.
import 'dart:ui' as ui;
import 'package:flutter_svga/flutter_svga.dart';
import 'package:flutter_svga/src/proto/svga.pb.dart' show SpriteEntity;
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/show_entro_widget.dart';

MovieEntity _movie(List<String> keys) => MovieEntity()
  ..sprites.addAll(keys.map((k) => SpriteEntity()..imageKey = k));

Future<ui.Image> _solid(int w, int h, ui.Color c) async {
  final r = ui.PictureRecorder();
  ui.Canvas(r).drawRect(
      ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), ui.Paint()..color = c);
  return r.endRecording().toImage(w, h);
}

void main() {
  test('the Avatar sprite is found in any case; others are not', () {
    expect(entranceAvatarKey(_movie(['bottom', 'Avatar', 'test']), null), 'Avatar');
    expect(entranceAvatarKey(_movie(['img_1', 'avatar']), const {}), 'avatar');
    expect(entranceAvatarKey(_movie(['img_1', 'test', 'Stroke']), null), isNull);
    expect(entranceAvatarKey(MovieEntity(), null), isNull);
  });

  test('a key map that already has an avatar slot is left to the key-map loop', () {
    expect(
        entranceAvatarKey(_movie(['Avatar']), const {'Avatar': 'avatar'}), isNull);
  });

  test('the circle image is square, clipped: corner transparent, centre opaque',
      () async {
    final out = await entranceCircleImage(
        await _solid(200, 100, const ui.Color(0xFFFF0000)),
        size: 64);
    expect([out.width, out.height], [64, 64]);
    final d = (await out.toByteData())!;
    int a(int x, int y) => d.getUint8((y * 64 + x) * 4 + 3);
    expect(a(0, 0), 0);
    expect(a(63, 63), 0);
    expect(a(32, 32), 255);
  });

  test('the avatar lands in the placeholder key, and only there', () async {
    final dyn = SVGADynamicEntity();
    await entranceApplyAvatar(
        dyn, 'Avatar', await _solid(10, 10, const ui.Color(0xFF00FF00)));
    expect(dyn.dynamicImages.keys, ['Avatar']);
    expect(dyn.dynamicImages['Avatar']!.width, 128);
  });
}
