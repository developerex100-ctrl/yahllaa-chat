// The seat draws the name in the colour the kit reads from the participant's attributes: the new `ncolor` key, or the old `name_color_name` of
// a peer on an older kit (the kit's own reader, UTDAttributeKeys.readNameColor, decides which wins).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/presentation/component/seat_config/seat_avatar_widget.dart';

void main() {
  late Directory tmp;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('seat_name_color_test');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  Future<Color?> nameColor(WidgetTester tester, Map<String, String> attributes) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final previous = FlutterError.onError;
    FlutterError.onError = (_) {};
    addTearDown(() => FlutterError.onError = previous);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(360, 740),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: Center(
            child: SeatAvatarWidget(userId: '7', attributes: {'name': 'Zed', ...attributes}, size: 64),
          ),
        ),
      ),
    ));
    await tester.pump();
    final text = find.text('Zed');
    if (text.evaluate().isEmpty) return null;
    return tester.widget<Text>(text.first).style?.color;
  }

  testWidgets('the new ncolor key colours the name', (tester) async {
    expect(await nameColor(tester, {'ncolor': '#FF0000'}), const Color(0xFFFF0000));
  });

  testWidgets('an older peer (name_color_name) still colours the name', (tester) async {
    expect(await nameColor(tester, {'name_color_name': '#00FF00'}), const Color(0xFF00FF00));
  });

  testWidgets('with both, ncolor wins', (tester) async {
    expect(await nameColor(tester, {'ncolor': '#0000FF', 'name_color_name': '#00FF00'}), const Color(0xFF0000FF));
  });
}
