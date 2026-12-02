// The wabble is drawn by ONE widget, EntranceBannerView, in the room
// and in the store/bag preview. A second drawing path (a bare CacheSvgaWidget
// for the preview) is what showed the baked "load failed" avatar placeholder.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String p) => File(p).readAsStringSync();

void main() {
  const view =
      'lib/src/features/room/engine/entrance_banner_view.dart';
  const room =
      'lib/src/features/room/engine/show_entro_widget.dart';
  // The store asks the room for the preview by kind (lookPreviewFor); the room
  // draws it in room_look_previews.dart.
  const preview =
      'lib/src/features/room/presentation/room_look_previews.dart';

  test('the room banner and the store/bag preview both build EntranceBannerView',
      () {
    expect(_read(room), contains('EntranceBannerView('));
    expect(_read(preview), contains('EntranceBannerView('));
  });

  test('the preview uses the current user name and picture', () {
    final src = _read(preview);
    final dialog = src;
    expect(dialog, contains('me.name'));
    expect(dialog, contains('me.profile?.image'));
    expect(dialog, isNot(contains('CacheSvgaWidget')));
  });

  test('only the shared widget draws a wabble: name and avatar are applied '
      'nowhere else', () {
    final offenders = <String>[];
    for (final f in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final path = f.path.split(Platform.pathSeparator).join('/');
      if (path.endsWith('entrance_banner_view.dart')) continue;
      final src = f.readAsStringSync();
      if (src.contains('entranceAttachNameDrawer(') ||
          src.contains('entranceApplyAvatar(') ||
          src.contains('entranceAvatarKey(')) {
        offenders.add(path);
      }
    }
    expect(offenders, isEmpty,
        reason: 'wabble name/avatar must be applied only in EntranceBannerView');
  });

  test('the room widget no longer owns an SVGA player of its own', () {
    final src = _read(room);
    expect(src, isNot(contains('SVGAImage(')));
    expect(src, isNot(contains('SVGAAnimationController')));
  });
}
