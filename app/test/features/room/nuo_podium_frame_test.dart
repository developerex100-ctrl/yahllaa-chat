import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/theme_palette.dart';
import 'package:general/src/core/index.dart' show AppThemeMode, ThemeChoice;
import 'package:general/src/features/room/domain/entities/room_entity.dart';
import 'package:general/src/features/room/domain/use_case/fetch_rooms_uc.dart';
import 'package:general/src/features/room/home_looks/nuo/nuo_animated_frame.dart';
import 'package:general/src/features/room/home_looks/nuo/nuo_room_podium.dart';
import 'package:general/src/features/room/presentation/home_rooms/bloc/home_bloc.dart';
import 'package:general/src/features/themes/themes_palettes.dart';
import 'package:hive/hive.dart';

/// XD on Naddy Star (2026-11-29 23:40): "Frame size isn't perfectly matching. Top room bar size is big from ranking frame". The frames of the
/// first three rooms are square SVGAs (420 x 420) that were stretched into a card of 0.9, and the room's picture was a whole card 6 dp in, so
/// its corners showed past the frame and above its crest. Now the card has the frame's own ratio, and the picture's edges run inside the metal
/// of the frame on every side, at 360, 412 and 480 dp.

class _Rooms implements FetchRoomsUC {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// The metal of the frames, measured on frames 0, 15, 30 and 45 of naddy_top1-3.svga (420 x 420): from the outer edge of the metal to the
/// inner edge of the opening, on each side. A picture edge outside it shows past the frame; inside it, a gap shows in the opening.
const _metal = (left: (28.0, 57.0), top: (39.0, 109.0), right: (391.0, 363.0), bottom: (416.0, 369.0));
const _art = 420.0;

/// The viewBox of an SVGA 2.x file: zlib, then field 2 (params) of the movie, whose fields 1 and 2 are the width and the height (floats).
Size _viewBox(String path) {
  final data = zlib.decode(File(path).readAsBytesSync());
  var i = 0;
  int varint() {
    var r = 0, s = 0;
    while (true) {
      final c = data[i++];
      r |= (c & 0x7f) << s;
      s += 7;
      if (c < 0x80) return r;
    }
  }

  while (i < data.length) {
    final key = varint();
    final field = key >> 3, type = key & 7;
    if (type == 2) {
      final len = varint();
      final body = data.sublist(i, i + len);
      i += len;
      if (field != 2) continue;
      final p = ByteData.sublistView(Uint8List.fromList(body));
      var j = 0;
      double? w, h;
      while (j < body.length) {
        final k = body[j++];
        final f = k >> 3, t = k & 7;
        if (t == 5) {
          final v = p.getFloat32(j, Endian.little);
          j += 4;
          if (f == 1) w = v;
          if (f == 2) h = v;
        } else if (t == 0) {
          while (body[j++] >= 0x80) {}
        } else {
          break;
        }
      }
      return Size(w!, h!);
    } else if (type == 0) {
      varint();
    } else if (type == 5) {
      i += 4;
    } else if (type == 1) {
      i += 8;
    }
  }
  throw StateError('no params in $path');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late HomeBloc bloc;
  late Directory tmp;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_nuo_podium');
    Hive.init(tmp.path);
  });
  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  setUp(() {
    registerThemePalettes();
    AppThemeMode.setForTest(ThemeChoice.light);
    Look.apply({themesPalettePoint: 'nuo'});
    bloc = HomeBloc(_Rooms());
    // ignore: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member
    bloc.emit(bloc.state.copyWith(popular: const [
      RoomEntity(id: 1, name: 'One', visitorsCount: 3),
      RoomEntity(id: 2, name: 'Two', visitorsCount: 2),
      RoomEntity(id: 3, name: 'Three', visitorsCount: 1),
    ]));
  });

  tearDown(() async {
    await bloc.close();
    AppThemeMode.setForTest(null);
    Look.reset();
  });

  test('the card has the ratio of the frames themselves (the viewBox of the three clips)', () {
    for (final rank in [1, 2, 3]) {
      final box = _viewBox('lib/src/features/room/assets/icons/naddy_top$rank.svga');
      expect(box.width / box.height, NuoRoomPodium.frameRatio, reason: 'naddy_top$rank.svga is ${box.width} x ${box.height}');
    }
  });

  for (final dir in [TextDirection.ltr, TextDirection.rtl]) {
    for (final width in [360.0, 412.0, 480.0]) {
      testWidgets('$width dp, ${dir.name}: each frame is drawn at its own ratio and the picture is cut inside the metal of the frame', (t) async {
        t.view.physicalSize = Size(width, width * 2.2);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await t.pumpWidget(ScreenUtilInit(
          designSize: const Size(400, 900),
          builder: (_, __) => MaterialApp(
            home: Directionality(textDirection: dir, child: Scaffold(body: NuoRoomPodium(bloc: bloc, newRooms: false))),
          ),
        ));
        await t.pump();
        expect(t.takeException(), isNull);

        for (final rank in [1, 2, 3]) {
          final frame = t.getRect(find.byKey(ValueKey('nuo_place_frame_$rank')));
          final cover = t.getRect(find.byKey(ValueKey('nuo_place_cover_$rank')));
          expect(t.widget<NuoAnimatedFrame>(find.byKey(ValueKey('nuo_place_frame_$rank'))).svga, endsWith('naddy_top$rank.svga'));
          expect(frame.width / frame.height, closeTo(NuoRoomPodium.frameRatio, 0.01), reason: 'place $rank: the frame is not stretched (${frame.size})');

          // the picture's edges in the units of the art (420): inside the metal on every side
          double x(double v) => (v - frame.left) / frame.width * _art;
          double y(double v) => (v - frame.top) / frame.height * _art;
          expect(x(cover.left), inInclusiveRange(_metal.left.$1, _metal.left.$2), reason: 'place $rank: the left edge of the picture is under the metal');
          expect(x(cover.right), inInclusiveRange(_metal.right.$2, _metal.right.$1), reason: 'place $rank: the right edge');
          expect(y(cover.top), inInclusiveRange(_metal.top.$1, _metal.top.$2), reason: 'place $rank: the top edge, under the crest and the wings');
          expect(y(cover.bottom), inInclusiveRange(_metal.bottom.$2, _metal.bottom.$1), reason: 'place $rank: the bottom edge');

          // the people capsule sits in the opening of the frame, not on its metal
          final viewers = t.getRect(find.byKey(ValueKey('nuo_place_viewers_$rank')));
          final opening = Rect.fromLTRB(
            frame.left + frame.width * _metal.left.$2 / _art,
            frame.top + frame.height * _metal.top.$2 / _art,
            frame.left + frame.width * _metal.right.$2 / _art,
            frame.top + frame.height * _metal.bottom.$2 / _art,
          );
          expect(viewers.bottom, lessThanOrEqualTo(opening.bottom + 0.5), reason: 'place $rank: the capsule is above the bottom metal');
          if (dir == TextDirection.ltr) {
            expect(viewers.left, greaterThanOrEqualTo(opening.left - 0.5), reason: 'place $rank: the capsule is right of the left metal');
          } else {
            expect(viewers.right, lessThanOrEqualTo(opening.right + 0.5), reason: 'place $rank: the capsule is left of the right metal');
          }
        }
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 1));
      });
    }
  }
}
