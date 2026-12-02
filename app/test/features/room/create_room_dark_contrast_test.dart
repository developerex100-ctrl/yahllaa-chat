// Create Room in the dark theme: the title, the typed text and the labels were the fixed dark ink of the light page (PinnedColors) on the dark
// navy page (black on navy, QA 2026-11-18). They are the theme's own roles now. A picture per theme (dark and light) is kept, and the contrast of
// what is read is measured in both themes against the page behind it.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/theme/app_theme_mode.dart';
import 'package:general/src/features/room/domain/use_case/create_paid_room_us.dart';
import 'package:general/src/features/room/domain/use_case/create_room_use_case.dart';
import 'package:general/src/features/room/data/model/room_types_model.dart';
import 'package:general/src/features/room/domain/use_case/get_all_room_types_uc.dart';
import 'package:general/src/features/room/presentation/create_room/view/create_room_page.dart';
import 'package:general/src/features/room/presentation/create_room/bloc/create_room_bloc.dart';
import 'package:get_it/get_it.dart';

class _Never1 implements CreateRoomUC {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

/// Two kinds of room, as the server lists them: one is picked in the test, the other is not.
class _Types implements GetAllRoomTypesUC {
  @override
  ResultFuture<BaseResponse<List<RoomTypesModel>>> call() async => Right<NetworkExceptions, BaseResponse<List<RoomTypesModel>>>(
        BaseResponse<List<RoomTypesModel>>(
          success: true,
          message: '',
          data: const [
            RoomTypesModel(id: 1, name: 'Party', image: ''),
            RoomTypesModel(id: 2, name: 'Majlis', image: ''),
          ],
        ),
      );

  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _Never3 implements CreatePaidRoomUs {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

double _ratio(Color a, Color b) {
  final la = a.computeLuminance() + 0.05;
  final lb = b.computeLuminance() + 0.05;
  return la > lb ? la / lb : lb / la;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  const screen = Size(390, 844);

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_create_room_contrast');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  tearDown(() async {
    AppThemeMode.setForTest(null);
    await GetIt.instance.reset();
  });

  for (final dark in [true, false]) {
    final name = dark ? 'dark' : 'light';
    testWidgets('create room, $name: what is read has contrast against the page, and the picture is kept', (tester) async {
      await tester.runAsync(() async {
        final font = FontLoader('AppFont')
          ..addFont(rootBundle.load('assets/fonts/app/NotoSans-Regular.ttf'))
          ..addFont(rootBundle.load('assets/fonts/app/NotoSans-Medium.ttf'))
          ..addFont(rootBundle.load('assets/fonts/app/NotoSans-Bold.ttf'));
        await font.load();
      });
      AppThemeMode.setForTest(dark ? ThemeChoice.dark : ThemeChoice.light);
      GetIt.instance.registerSingleton<CreateRoomBloc>(CreateRoomBloc(_Never1(), _Types(), _Never3()));
      final bloc = GetIt.instance<CreateRoomBloc>();
      bloc.state.name.text = 'QA97room';
      bloc.state.bio.text = 'qa97desc';
      tester.view.physicalSize = screen;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: screen,
          builder: (_, __) => AppLook(
            builder: (context, l) => MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: l.theme,
              home: const RepaintBoundary(key: ValueKey('shot'), child: CreateRoomPage()),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      // the default room picture is an asset: decode it before the picture is taken (the first test of a run drew the frame before the decode ended)
      await tester.runAsync(() => precacheImage(AssetImage(AssetsManager.logo), tester.element(find.byType(CreateRoomPage))));
      bloc.add(SelectRoomTypeEvent(1));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      final page = tester.widget<AppScaffold>(find.byType(AppScaffold)).backgroundColor!;
      final typed = tester.widgetList<EditableText>(find.byType(EditableText)).toList();
      expect(typed, hasLength(2));
      for (final field in typed) {
        expect(_ratio(field.style.color!, page), greaterThanOrEqualTo(4.5), reason: '$name: the typed text against the page (${field.style.color} on $page)');
        expect(_ratio(field.cursorColor, page), greaterThanOrEqualTo(3), reason: '$name: the cursor');
      }
      final title = tester.widget<Text>(find.descendant(of: find.byType(AppBarWidget), matching: find.byType(Text)).first);
      expect(_ratio(title.style!.color!, page), greaterThanOrEqualTo(4.5), reason: '$name: the title (${title.style!.color} on $page)');
      for (final label in ['Please enter the room name', 'Please enter the room intro', 'Select Room type']) {
        final text = tester.widgetList<Text>(find.text(label)).first;
        expect(_ratio(text.style!.color!, page), greaterThanOrEqualTo(3), reason: '$name: "$label" (${text.style!.color} on $page)');
      }

      // the kinds of room: the picked one reads in the accent against the page, the one that is not picked in the page's ink, and its box has a frame
      final page2 = page;
      final picked = tester.widgetList<Text>(find.text('Party')).first;
      expect(picked.style!.color, AppRole.accentEdge, reason: '$name: the picked kind is drawn in the accent edge');
      expect(_ratio(picked.style!.color!, page2), greaterThanOrEqualTo(4.5), reason: '$name: the picked kind against the page');
      final other = tester.widgetList<Text>(find.text('Majlis')).first;
      expect(_ratio(other.style!.color!, page2), greaterThanOrEqualTo(4.5), reason: '$name: the kind not picked against the page');
      final boxes = tester.widgetList<Checkbox>(find.byType(Checkbox)).toList();
      expect(boxes, hasLength(2));
      expect(boxes[0].value, isTrue);
      expect(boxes[1].value, isFalse);
      expect(_ratio(boxes[1].side!.color, page2), greaterThanOrEqualTo(3), reason: '$name: the frame of the box that is not picked');
      // the underline of the field that has the focus
      expect(_ratio(AppRole.accentEdge, page2), greaterThanOrEqualTo(3), reason: '$name: the focused underline against the page');
      final focused = tester.widgetList<TextField>(find.byType(TextField)).map((f) => f.decoration!.focusedBorder).whereType<UnderlineInputBorder>().toList();
      expect(focused, hasLength(2));
      for (final border in focused) {
        expect(border.borderSide.color, AppRole.accentEdge, reason: '$name: the page draws the focused underline in the accent edge');
      }

      await expectLater(find.byKey(const ValueKey('shot')), matchesGoldenFile('goldens/create_room_$name.png'));
    });
  }
}
