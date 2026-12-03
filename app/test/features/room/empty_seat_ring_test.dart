// An empty chair is a see-through white picture: on a light room colour (no background picture, a light theme) it was nearly invisible (a developer's
// report, 12-02). It wears a light ring inside a dark one, so it shows on a light and on a dark background.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/ui/color_manager.dart';
import 'package:general/src/core/constants/end_points.dart';
import 'package:general/src/features/room/mic_image_store.dart';
import 'package:general/src/core/utils/cache/keys_manager.dart';
import 'package:general/src/features/room/app_room_spec.dart';
import 'package:general/src/features/room/presentation/component/seat_config/empty_seat_widget.dart';
import 'package:hive_flutter/hive_flutter.dart';

const _png = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==';
const _light = Color(0xFFF1EDE4);
const _dark = Color(0xFF1B1446);

Widget _host(Color background) => ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          backgroundColor: background,
          body: Align(alignment: Alignment.topCenter, child: SizedBox(width: 80, height: 80, child: EmptySeat(index: 1, size: 80, roomSpec: const AppRoomSpec()))),
        ),
      ),
    );

BoxDecoration _face(WidgetTester tester) => (tester.widget<Container>(find.byKey(const ValueKey('emptySeatFace'))).decoration! as BoxDecoration);

/// The best contrast the chair's two rings give against the colour behind it (each ring painted over that colour).
double _ringContrast(BoxDecoration d, Color behind) {
  final inner = Color.alphaBlend((d.border! as Border).top.color, behind);
  final outer = Color.alphaBlend(d.boxShadow!.first.color, behind);
  final a = ColorManager.contrastRatio(inner, behind);
  final b = ColorManager.contrastRatio(outer, behind);
  return a > b ? a : b;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_empty_seat_ring');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });
  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  for (final entry in {'light': _light, 'dark': _dark}.entries) {
    testWidgets('the empty chair has a ring that shows on a ${entry.key} background', (tester) async {
      await tester.pumpWidget(_host(entry.value));
      await tester.pump();

      final d = _face(tester);
      expect(d.shape, BoxShape.circle);
      expect(d.border, isNotNull, reason: 'the chair has its light ring');
      expect(d.boxShadow, isNotEmpty, reason: 'and its dark ring');
      expect(_ringContrast(d, entry.value), greaterThanOrEqualTo(3.0), reason: 'one of the two rings is seen on ${entry.key}');
    });
  }

  testWidgets('the two rings are different: one light, one dark (that is why both backgrounds work)', (tester) async {
    await tester.pumpWidget(_host(_light));
    await tester.pump();

    final d = _face(tester);
    final inner = (d.border! as Border).top.color;
    final outer = d.boxShadow!.first.color;
    expect(inner.computeLuminance(), greaterThan(outer.computeLuminance()));
  });

  testWidgets('a seat picture the owner chose has its own frame: no ring on it', (tester) async {
    EndPoints.setStorageBaseUrl('https://cdn.example/files/');
    MicImageStore.fetch = (url) async {
      final f = File('${tmp.path}/${url.hashCode}.png');
      await f.writeAsBytes(base64Decode(_png));
      return f;
    };
    await tester.runAsync(() => MicImageStore.sync((open: 'mic/own-open.png', close: 'mic/own-close.png'), const {}));
    try {
      // a file image loads through the real event loop
      await tester.runAsync(() async {
        await tester.pumpWidget(_host(_light));
      });
      await tester.pump();

      final d = _face(tester);
      expect(MicImageStore.seatPathFor(MicSide.open), isNotNull, reason: 'the owner picture is the one drawn');
      expect(d.border, isNull);
      expect(d.boxShadow, isNull);
    } finally {
      await tester.runAsync(() => Hive.box(KeysManager.USER_BOX).clear());
    }
  });
}
