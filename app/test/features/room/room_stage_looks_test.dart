import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/index.dart' show AppRole, AppThemeMode, Hive, KeysManager, ThemeChoice;
import 'package:general/src/features/room/home_looks/asri/asri_stage_styles.dart';
import 'package:general/src/features/room/home_looks/mico/mico_stage_styles.dart';
import 'package:general/src/features/room/interactions/room_interactions_register.dart';
import 'package:general/src/features/room_emoji/room_emoji_places.dart';
import 'package:general/src/features/room/home_looks/naqi/naqi_stage_styles.dart';
import 'package:general/src/features/room/home_looks/zujaji/zujaji_stage_styles.dart';
import 'package:general/src/features/room/home_looks/nuo/nuo_stage_styles.dart';
import 'package:general/src/features/room/presentation/component/messages/messages_button/input_board_button.dart';
import 'package:general/src/features/room/presentation/component/messages/messages_view.dart';
import 'package:general/src/features/room/presentation/component/messages/tabbed_messages_view.dart';
import 'package:general/src/features/room/api.dart' show RoomBarButton, RoomBarContext;
import 'package:general/src/features/room/room.dart' show EnterRoomModel, RoomData;
import 'package:general/src/features/room/room_glass_blur.dart';
import 'package:general/src/features/room/room_stage_looks.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart' show UTDChatMessage;
import 'package:general/src/features/themes/palettes/asri_palette.dart';
import 'package:general/src/features/themes/palettes/mico_palette.dart';
import 'package:general/src/features/themes/palettes/naqi_palette.dart';
import 'package:general/src/features/themes/palettes/snapy_palette.dart';
import 'package:general/src/features/themes/palettes/zujaji_palette.dart';
import 'package:general/src/features/themes/palettes/nuo_palette.dart';
import 'package:general/src/features/themes/themes_palettes.dart';

/// The two parts of the room the theme draws, the top bar and the comments (`voice_rooms.top_bar`, `voice_rooms.comments`): the points and the Nuo styles are registered under the text the server declares, a
/// room with no look chosen draws exactly as it always did, and with the Nuo look the line boxes, the capsule and the circles take the look's fill, corners and size.
Widget? _noButton(BuildContext context, RoomBarContext viewer) => null;

void main() {
  late Directory tmp;
  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_room_stage');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });
  tearDownAll(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  setUp(() {
    registerThemePalettes();
    registerRoomStageLooks();
    AppThemeMode.setForTest(ThemeChoice.light);
  });
  tearDown(() {
    RoomGlassBlur.resetForTest();
    AppThemeMode.setForTest(null);
    Look.reset();
    lookRegistry.clear();
  });

  test('the points and the ids are the text the server declares, and the Nuo and Asri styles are registered', () {
    expect(roomsTopBarPoint, 'voice_rooms.top_bar');
    expect(roomsCommentsPoint, 'voice_rooms.comments');
    expect(roomsStageNuo, 'nuo');
    expect(lookRegistry.all.where((e) => e.point == roomsTopBarPoint).map((e) => e.look).toSet(), {'nuo', 'asri', 'naqi', 'zujaji', 'mico', 'snapy'});
    expect(lookRegistry.all.where((e) => e.point == roomsCommentsPoint).map((e) => e.look).toSet(), {'nuo', 'asri', 'naqi', 'zujaji', 'mico', 'snapy'});
    expect(lookRegistry.all.where((e) => e.point == roomsBottomBarPoint).map((e) => e.look).toSet(), {'asri', 'naqi', 'zujaji', 'mico', 'snapy'});
    Look.apply({roomsTopBarPoint: 'classic', roomsCommentsPoint: 'zz_unknown'});
    expect(roomTopBarStyle, isNull);
    expect(roomCommentsStyle, isNull);
    Look.apply({roomsTopBarPoint: 'nuo', roomsCommentsPoint: 'nuo'});
    expect(roomTopBarStyle, same(nuoTopBarStyle));
    expect(roomCommentsStyle, same(nuoCommentsStyle));
  });

  test('a comment line is drawn as it always was with no look, and in the look\'s fill and corner with the Nuo one', () {
    const classic = Color(0x40808080);
    var box = roomCommentLineDecoration(fill: classic, radius: BorderRadius.circular(4));
    expect(box.color, classic);
    expect(box.borderRadius, BorderRadius.circular(4));

    Look.apply({roomsCommentsPoint: 'nuo', 'themes.palette': 'nuo'});
    box = roomCommentLineDecoration(fill: classic, radius: BorderRadius.circular(4));
    expect(box.color, AppRole.shadow(0.35), reason: 'dark see-through boxes');
    expect(box.borderRadius, BorderRadius.circular(8), reason: 'the 8 dp corners of the reference');
    expect(nuoCommentsStyle.tabUnderline(), nuoPalette.light.accent, reason: 'the gold bar under the lit tab');
    expect(nuoCommentsStyle.systemInk(), nuoPalette.light.accent, reason: 'a system line in gold');
  });

  test('the gold follows the look in force: the dark look of the palette answers its own gold', () {
    Look.apply({'themes.palette': 'nuo'});
    AppThemeMode.setForTest(ThemeChoice.dark);
    expect(nuoCommentsStyle.systemInk(), nuoPalette.dark.accent);
  });

  testWidgets('the top bar: the capsule and the circles are there with the Nuo style (36 dp circles, the look\'s fill) and are the child itself without a look', (tester) async {
    Widget host(RoomTopBarStyle? style) => ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, __) => MaterialApp(
            home: Scaffold(
              body: Column(children: [
                RoomTopCapsule(style: style, child: const Text('room')),
                RoomTopCircle(style: style, child: const Icon(Icons.close)),
              ]),
            ),
          ),
        );
    await tester.pumpWidget(host(null));
    expect(find.byKey(const ValueKey('room_top_capsule')), findsNothing);
    expect(find.byKey(const ValueKey('room_top_circle')), findsNothing);
    expect(find.text('room'), findsOneWidget);

    await tester.pumpWidget(host(nuoTopBarStyle));
    expect(find.byKey(const ValueKey('room_top_capsule')), findsOneWidget);
    final circle = tester.widget<Container>(find.byKey(const ValueKey('room_top_circle')));
    expect((circle.decoration! as BoxDecoration).color, AppRole.shadow(0.35));
    expect(tester.getSize(find.byKey(const ValueKey('room_top_circle'))), const Size(36, 36));
    final capsule = tester.widget<DecoratedBox>(find.byKey(const ValueKey('room_top_capsule')));
    expect((capsule.decoration as BoxDecoration).color, AppRole.shadow(0.35));
  });

  group('the asri room', () {
    setUp(() => Look.apply({'themes.palette': 'asri', roomsTopBarPoint: 'asri', roomsCommentsPoint: 'asri', roomsBottomBarPoint: 'asri'}));

    test('the styles are resolved by the ids and the accent is the Asri palette in both looks', () {
      expect(roomTopBarStyle, same(asriTopBarStyle));
      expect(roomCommentsStyle, same(asriCommentsStyle));
      expect(roomBottomBarStyle, same(asriBottomBarStyle));
      for (final mode in [ThemeChoice.light, ThemeChoice.dark]) {
        AppThemeMode.setForTest(mode);
        final accent = (mode == ThemeChoice.light ? asriPalette.light : asriPalette.dark).accent;
        expect(asriTopBarStyle.capsuleBorder!(), accent, reason: 'the 1 dp line of the capsule');
        expect(asriCommentsStyle.nameInk!(), accent, reason: 'the name of the sender');
        expect(asriCommentsStyle.systemInk(), accent);
      }
    });

    test('the shape: no circle behind the buttons, 12 dp bubbles at most 75% wide, a field of 156 by 36 on a bar of 52', () {
      expect(asriTopBarStyle.circleFill, isNull);
      expect(asriCommentsStyle.lineRadius, 12);
      expect(asriCommentsStyle.maxWidthFactor, 0.75);
      expect(asriBottomBarStyle.barHeight, 52);
      expect(asriBottomBarStyle.fieldWidth, 156);
      expect(asriBottomBarStyle.fieldHeight, 36);
      final box = roomCommentLineDecoration(fill: const Color(0x40808080), radius: BorderRadius.circular(4));
      expect(box.borderRadius, BorderRadius.circular(12));
      expect(box.color, AppRole.shadow(0.28));
    });

    testWidgets('the button of a top bar with no circle fill keeps a touch box of 44 and no background; the capsule has its line', (tester) async {
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(
          home: Scaffold(body: Column(children: [RoomTopCapsule(style: asriTopBarStyle, child: const Text('room')), RoomTopCircle(style: asriTopBarStyle, child: const Icon(Icons.close))])),
        ),
      ));
      expect(tester.getSize(find.byKey(const ValueKey('room_top_circle'))), const Size(44, 44));
      expect((tester.widget<Container>(find.byKey(const ValueKey('room_top_circle'))).decoration), isNull);
      final capsule = tester.widget<DecoratedBox>(find.byKey(const ValueKey('room_top_capsule')));
      expect((capsule.decoration as BoxDecoration).border, isNotNull);
    });

    testWidgets('the writing field with the bottom bar look: a 156 by 36 capsule with a line and no fill; without the look the room field as it always was', (tester) async {
      Future<void> show() => tester.pumpWidget(ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, __) => const MaterialApp(home: Scaffold(body: Center(child: AudioRoomInRoomMessageInputBoardButton()))),
          ));
      await show();
      await tester.pump();
      final field = find.byKey(const ValueKey('room_input_field'));
      expect(field, findsOneWidget);
      expect(tester.getSize(field), Size(156.w, 36.h));
      expect((tester.widget<Container>(field).decoration! as BoxDecoration).color, isNull, reason: 'no fill');
      Look.apply({'themes.palette': 'asri', roomsBottomBarPoint: 'classic'});
      await tester.pumpWidget(const SizedBox());
      await show();
      await tester.pump();
      expect(find.byKey(const ValueKey('room_input_field')), findsNothing, reason: 'no bottom bar look: the field of the room');
    });

    testWidgets('a comment line: at most 75% of the screen wide with the sender name in the accent; with no comments look the line is as the room drew it', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final message = UTDChatMessage(senderUserId: '5', senderName: 'Sara', text: 'hello everyone in the room', timestamp: DateTime(2026), messageID: 'm1', userData: const {});
      Future<void> show() => tester.pumpWidget(ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, __) => MaterialApp(home: Scaffold(body: MessagesView(message: message))),
          ));
      AppThemeMode.setForTest(ThemeChoice.light);
      await show();
      await tester.pump();
      expect(tester.getSize(find.byKey(const ValueKey('room_comment_bubble'))).width, lessThanOrEqualTo(390 * 0.75 + 0.5));
      final name = tester.widgetList<Text>(find.byType(Text)).firstWhere((t) => (t.data ?? t.textSpan?.toPlainText() ?? '').contains('Sara'));
      final ink = name.style?.color ?? name.textSpan?.style?.color;
      expect(ink, asriPalette.light.accent, reason: 'the name of the sender');

      Look.apply({'themes.palette': 'asri', roomsCommentsPoint: 'classic'});
      await tester.pumpWidget(const SizedBox());
      await show();
      await tester.pump();
      expect(find.byKey(const ValueKey('room_comment_bubble')), findsNothing, reason: 'no comments look: no cap on the width');
    });
  });

  group('the naqi room', () {
    setUp(() => Look.apply({'themes.palette': 'naqi', roomsTopBarPoint: 'naqi', roomsCommentsPoint: 'naqi', roomsBottomBarPoint: 'naqi'}));

    test('the styles are resolved by the ids; the accent is the Naqi turquoise in both looks', () {
      expect(roomTopBarStyle, same(naqiTopBarStyle));
      expect(roomCommentsStyle, same(naqiCommentsStyle));
      expect(roomBottomBarStyle, same(naqiBottomBarStyle));
      for (final mode in [ThemeChoice.light, ThemeChoice.dark]) {
        AppThemeMode.setForTest(mode);
        final accent = (mode == ThemeChoice.light ? naqiPalette.light : naqiPalette.dark).accent;
        expect(naqiBottomBarStyle.giftFill!(), accent, reason: 'the gift button plate');
        expect(naqiCommentsStyle.systemInk(), accent);
      }
    });

    test('the shape: no capsule, no circle, boxes of 8 dp at most 67% wide, a short field with a fill and no line on a bar of 56', () {
      expect(naqiTopBarStyle.capsuleFill, isNull);
      expect(naqiTopBarStyle.circleFill, isNull);
      expect(naqiCommentsStyle.lineRadius, 8);
      expect(naqiCommentsStyle.maxWidthFactor, 0.67);
      expect(naqiBottomBarStyle.barHeight, 56);
      expect(naqiBottomBarStyle.fieldWidth, 124);
      expect(naqiBottomBarStyle.fieldFill, isNotNull);
      expect(naqiBottomBarStyle.fieldBorder, isNull);
    });

    testWidgets('no capsule on top: the picture and the name are the child itself; the buttons keep a 44 touch box', (tester) async {
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(home: Scaffold(body: Column(children: [RoomTopCapsule(style: naqiTopBarStyle, child: const Text('room')), RoomTopCircle(style: naqiTopBarStyle, child: const Icon(Icons.close))]))),
      ));
      expect(find.byKey(const ValueKey('room_top_capsule')), findsNothing);
      expect(find.text('room'), findsOneWidget);
      expect(tester.getSize(find.byKey(const ValueKey('room_top_circle'))), const Size(44, 44));
    });

    testWidgets('the gift button stands out: a 48 dp plate in the accent raised 4 dp (the most that keeps it inside the bar); the button as it is without the look', (tester) async {
      Widget host(RoomBottomBarStyle? style) => ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, __) => MaterialApp(home: Scaffold(body: Center(child: RoomGiftPlate(style: style, child: const Icon(Icons.card_giftcard, key: ValueKey('gift')))))),
          );
      await tester.pumpWidget(host(null));
      expect(find.byKey(const ValueKey('room_gift_plate')), findsNothing);
      final flat = tester.getCenter(find.byKey(const ValueKey('gift'))).dy;

      await tester.pumpWidget(host(naqiBottomBarStyle));
      final plate = find.byKey(const ValueKey('room_gift_plate'));
      expect(tester.getSize(plate), const Size(48, 48));
      expect((tester.widget<Container>(plate).decoration! as BoxDecoration).color, naqiBottomBarStyle.giftFill!());
      expect(tester.getCenter(find.byKey(const ValueKey('gift'))).dy, flat - 4, reason: 'the look asks 6 dp, the bar has 4 dp over the plate: raised 4 dp, never past the bar');
      await tester.pumpWidget(host(asriBottomBarStyle));
      expect(find.byKey(const ValueKey('room_gift_plate')), findsNothing, reason: 'a look with no plate leaves the gift button as it is');
    });
  });

  group('the zujaji room', () {
    setUp(() => Look.apply({'themes.palette': 'zujaji', roomsTopBarPoint: 'zujaji', roomsCommentsPoint: 'zujaji', roomsBottomBarPoint: 'zujaji'}));

    test('the styles are resolved by the ids; the glass is the scrim at the text share with a white line at 28% and the accent is the Zujaji blue in both looks', () {
      expect(roomTopBarStyle, same(zujajiTopBarStyle));
      expect(roomCommentsStyle, same(zujajiCommentsStyle));
      expect(roomBottomBarStyle, same(zujajiBottomBarStyle));
      expect(zujajiGlass.fill(), AppRole.shadow(roomTextScrim));
      expect(zujajiGlass.border().a, closeTo(0.28, 0.005));
      expect(zujajiGlass.blur, 14);
      for (final mode in [ThemeChoice.light, ThemeChoice.dark]) {
        AppThemeMode.setForTest(mode);
        final accent = (mode == ThemeChoice.light ? zujajiPalette.light : zujajiPalette.dark).accent;
        expect(zujajiBottomBarStyle.giftFill!(), accent, reason: 'the gift plate');
        expect(zujajiCommentsStyle.tabUnderline(), accent);
      }
    });

    test('the shape: one glass capsule on top, bubbles of 16 dp with a line at most 64% wide, a floating bar of 56 dp with a field of 40 and a flat gift plate of 44', () {
      expect(zujajiTopBarStyle.capsuleGlass, same(zujajiGlass));
      expect(zujajiTopBarStyle.circleFill, isNull);
      expect(zujajiCommentsStyle.lineRadius, 16);
      expect(zujajiCommentsStyle.maxWidthFactor, 0.64);
      final box = roomCommentLineDecoration(fill: const Color(0x40808080), radius: BorderRadius.circular(4));
      expect(box.border, isNotNull, reason: 'the 1 dp line of the glass');
      expect(zujajiBottomBarStyle.barGlass, same(zujajiGlass));
      expect(zujajiBottomBarStyle.barHeight, 56);
      expect(zujajiBottomBarStyle.fieldHeight, 40);
      expect(zujajiBottomBarStyle.giftSize, 44);
      expect(zujajiBottomBarStyle.giftLift, 0, reason: 'the plate sits in the bar, it does not rise');
    });

    testWidgets('the glass blurs what is behind it, fills it and lines it; with the blur at 0 (a weak phone) the fill and the line stay and no blur is drawn', (tester) async {
      Widget host(double blur) => ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, __) => MaterialApp(
              home: Scaffold(body: Center(child: RoomGlassSurface(glass: RoomGlass(fill: zujajiGlass.fill, border: zujajiGlass.border, blur: blur), radius: 20, child: const SizedBox(width: 100, height: 40)))),
            ),
          );
      await tester.pumpWidget(host(14));
      expect(find.byType(BackdropFilter), findsOneWidget);
      final decorated = tester.widget<DecoratedBox>(find.descendant(of: find.byType(RoomGlassSurface), matching: find.byType(DecoratedBox)));
      expect((decorated.decoration as BoxDecoration).color, zujajiGlass.fill());
      expect((decorated.decoration as BoxDecoration).border, isNotNull);
      await tester.pumpWidget(host(0));
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.byType(DecoratedBox), findsWidgets, reason: 'the fill and the line stay');
    });

    testWidgets('the top capsule of the look is a glass surface (and not the plain capsule)', (tester) async {
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(home: Scaffold(body: RoomTopCapsule(style: zujajiTopBarStyle, child: const Text('room')))),
      ));
      expect(find.byKey(const ValueKey('room_top_capsule')), findsOneWidget);
      expect(find.byType(RoomGlassSurface), findsOneWidget);
      expect(find.byType(BackdropFilter), findsOneWidget);
    });
  });

  group('the compact bars (owner 11-27): only the mico room has them', () {
    test('the mico top bar puts the visitors beside the exit and moves the share into the tools sheet; the mico bottom bar keeps the field, the chat, the mic, the tools and the gift', () {
      expect(micoTopBarStyle.compact, isTrue);
      expect(micoBottomBarStyle.compact, isTrue);
    });

    test('a tool that has a button in the bar has no tile in the tools sheet: the emoji stays in the compact bar, the others do not', () {
      expect(roomEmojiBarButton.builder.staysInCompactBar, isTrue);
      expect(roomInteractionsBarButton.builder.staysInCompactBar, isFalse);
      expect(const RoomBarButton(build: _noButton).staysInCompactBar, isFalse, reason: 'false unless the button says so');
    });

    test('no other look is compact: their bars are drawn as they always were', () {
      for (final e in lookRegistry.all) {
        if (e.look == 'mico') continue;
        final value = e.value;
        if (value is RoomTopBarStyle) expect(value.compact, isFalse, reason: '${e.point}:${e.look}');
        if (value is RoomBottomBarStyle) expect(value.compact, isFalse, reason: '${e.point}:${e.look}');
      }
    });
  });

  group('the mico room', () {
    setUp(() => Look.apply({'themes.palette': 'mico', roomsTopBarPoint: 'mico', roomsCommentsPoint: 'mico', roomsBottomBarPoint: 'mico'}));

    test('the styles are resolved by the ids; the surfaces are the 35% scrim with a halo for the ink and the gift plate is the Mico violet in both looks', () {
      expect(roomTopBarStyle, same(micoTopBarStyle));
      expect(roomCommentsStyle, same(micoCommentsStyle));
      expect(roomBottomBarStyle, same(micoBottomBarStyle));
      expect(micoTopBarStyle.capsuleFill!(), AppRole.shadow(0.35), reason: 'see-through as the real MICO: 35%');
      expect(micoTopBarStyle.circleFill!(), AppRole.shadow(0.35));
      expect(micoCommentsStyle.lineFill(), AppRole.shadow(0.35));
      expect(micoScrimShare, 0.35);
      expect(micoTopBarStyle.inkHalo, isNotNull);
      expect(micoCommentsStyle.inkHalo, isNotNull);
      for (final mode in [ThemeChoice.light, ThemeChoice.dark]) {
        AppThemeMode.setForTest(mode);
        expect(micoBottomBarStyle.giftFill!(), (mode == ThemeChoice.light ? micoPalette.light : micoPalette.dark).accent);
      }
    });

    test('the shape: circles of 44 on top, boxes of 14 dp, a bar of 56 with a gift plate of 41 that sits in the bar', () {
      expect(micoTopBarStyle.circleSize, 44);
      expect(micoCommentsStyle.lineRadius, 14);
      expect(micoBottomBarStyle.barHeight, 56);
      expect(micoBottomBarStyle.giftSize, 41);
      expect(micoBottomBarStyle.giftLift, 0);
      expect(roomCommentLineDecoration(fill: const Color(0x40808080), radius: BorderRadius.circular(4)).borderRadius, BorderRadius.circular(14));
    });
  });

  double contrast(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    return (la > lb ? la + 0.05 : lb + 0.05) / (la > lb ? lb + 0.05 : la + 0.05);
  }

  group('the writing on the glass and the dark surfaces reads on ANY room background', () {
    test('white room behind it (the worst): the comment bubble, the tabs, the capsule and the circles keep the ink at 4.5:1 or more, in both modes and with no blur at all', () {
      final cases = <String, Map<String, Color Function()>>{
        'zujaji': {
          'the bubble': zujajiCommentsStyle.lineFill,
          'the tabs': zujajiCommentsStyle.tabsFill,
          'the capsule glass': zujajiGlass.fill,
          'the system line': zujajiCommentsStyle.lineFill,
        },
      };
      // mico is see-through (35%): its ink is held by the halo instead of the fill, what is right behind a glyph is the halo's own darkness over the surface
      Color behindInk(Color surface) => micoInkHalo().fold(surface, (under, shadow) => Color.alphaBlend(shadow.color, under));
      void check(String look, String name, Color over, Color ink, ThemeChoice mode) => expect(contrast(Color.alphaBlend(ink, over), over), greaterThanOrEqualTo(4.5), reason: '$look $name in $mode on a white room');
      for (final mode in [ThemeChoice.light, ThemeChoice.dark]) {
        Look.apply({'themes.palette': 'mico', roomsTopBarPoint: 'mico', roomsCommentsPoint: 'mico', roomsBottomBarPoint: 'mico'});
        AppThemeMode.setForTest(mode);
        for (final surface in {'the bubble': micoCommentsStyle.lineFill, 'the tabs': micoCommentsStyle.tabsFill, 'the capsule': micoTopBarStyle.capsuleFill!, 'the circles': micoTopBarStyle.circleFill!}.entries) {
          final white = Color.alphaBlend(surface.value(), const Color(0xFFFFFFFF));
          check('mico', surface.key, behindInk(white), AppRole.onCover, mode);
          expect(contrast(Color.alphaBlend(AppRole.onCover, white), white), lessThan(4.5), reason: 'the fill alone does not read: the halo is what the test is for');
        }
      }
      for (final entry in cases.entries) {
        for (final mode in [ThemeChoice.light, ThemeChoice.dark]) {
          Look.apply({'themes.palette': entry.key, roomsTopBarPoint: entry.key, roomsCommentsPoint: entry.key, roomsBottomBarPoint: entry.key});
          AppThemeMode.setForTest(mode);
          for (final surface in entry.value.entries) {
            final over = Color.alphaBlend(surface.value(), const Color(0xFFFFFFFF));
            final ink = Color.alphaBlend(AppRole.onCover, over);
            expect(contrast(ink, over), greaterThanOrEqualTo(4.5), reason: '${entry.key} ${surface.key} in $mode on a white room');
          }
        }
      }
      expect(roomTextScrim, greaterThanOrEqualTo(0.7), reason: 'the share the ink of a cover is held to');
    });
  });

  group('the blur goes off by itself on a phone that cannot keep up, for this stay only', () {
    setUp(() => RoomGlassBlur.resetForTest(skipWarmUp: true));

    void window(int slow) {
      for (var i = 0; i < RoomGlassBlur.window; i++) {
        RoomGlassBlur.record(Duration(milliseconds: i < slow ? 40 : 5));
      }
    }

    test('one slow window is not enough, two in a row turn it off, a good one in between starts the count again, and it does not come back by itself', () {
      window(RoomGlassBlur.slowLimit);
      expect(RoomGlassBlur.enabled.value, isTrue, reason: 'one slow window: a slow entry must not cost the blur');
      window(RoomGlassBlur.slowLimit - 1);
      window(RoomGlassBlur.slowLimit);
      expect(RoomGlassBlur.enabled.value, isTrue, reason: 'a good window between: the count started again');
      window(RoomGlassBlur.slowLimit);
      expect(RoomGlassBlur.enabled.value, isFalse, reason: 'two slow windows one after the other: off');
      RoomGlassBlur.record(const Duration(milliseconds: 1));
      expect(RoomGlassBlur.enabled.value, isFalse, reason: 'it does not come back by itself within the stay');
    });

    test('the first seconds of the stay are not counted', () {
      RoomGlassBlur.resetForTest();
      for (var i = 0; i < RoomGlassBlur.window * 4; i++) {
        RoomGlassBlur.record(const Duration(milliseconds: 40));
      }
      expect(RoomGlassBlur.enabled.value, isTrue, reason: 'all slow, but inside the warm-up');
    });

    testWidgets('a new stay judges again: when the last glass surface goes and another comes, the blur is back; nothing is kept in Hive', (tester) async {
      Widget host(bool show) => ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, __) => MaterialApp(home: Scaffold(body: show ? RoomGlassSurface(glass: zujajiGlass, radius: 20, child: const SizedBox(width: 100, height: 40)) : const SizedBox())),
          );
      await tester.pumpWidget(host(true));
      RoomGlassBlur.enabled.value = false;
      await tester.pumpWidget(host(false));
      await tester.pumpWidget(host(true));
      expect(RoomGlassBlur.enabled.value, isTrue, reason: 'the new stay begins with the blur on');
      expect(find.byType(BackdropFilter), findsOneWidget);
    });

    testWidgets('with the switch off the glass keeps its fill and its line and draws no blur; with it on the blur is there', (tester) async {
      Widget host() => ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, __) => MaterialApp(home: Scaffold(body: Center(child: RoomGlassSurface(glass: zujajiGlass, radius: 20, child: const SizedBox(width: 100, height: 40))))),
          );
      await tester.pumpWidget(host());
      expect(find.byType(BackdropFilter), findsOneWidget);
      RoomGlassBlur.enabled.value = false;
      await tester.pump();
      expect(find.byType(BackdropFilter), findsNothing, reason: 'the switch turned the blur off while the glass is on screen');
      final decorated = tester.widget<DecoratedBox>(find.descendant(of: find.byType(RoomGlassSurface), matching: find.byType(DecoratedBox)));
      expect((decorated.decoration as BoxDecoration).color, zujajiGlass.fill());
      expect((decorated.decoration as BoxDecoration).border, isNotNull);
    });
  });

  group('the gift button in the bar', () {
    Widget host(RoomBottomBarStyle style, double tool, VoidCallback onTap) => ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, __) => MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  key: const ValueKey('bar'),
                  height: style.barHeight,
                  width: 200,
                  child: Center(child: RoomGiftPlate(style: style, child: GestureDetector(key: const ValueKey('tool'), behavior: HitTestBehavior.opaque, onTap: onTap, child: SizedBox.square(dimension: tool)))),
                ),
              ),
            ),
          ),
        );

    testWidgets('the plate never rises past the top of the bar, and a touch on its top rim reaches the tool', (tester) async {
      var taps = 0;
      await tester.pumpWidget(host(naqiBottomBarStyle, 20, () => taps++));
      final bar = tester.getRect(find.byKey(const ValueKey('bar')));
      final plate = tester.getRect(find.byKey(const ValueKey('room_gift_plate')));
      expect(naqiBottomBarStyle.liftInside, 4);
      expect(plate.top, greaterThanOrEqualTo(bar.top - 0.01), reason: 'the whole plate is inside the bar');
      await tester.tapAt(plate.topCenter + const Offset(0, 2));
      expect(taps, 1, reason: 'the top rim of the plate, over the tool, is a touch of the button');
      await tester.tapAt(plate.centerLeft + const Offset(2, 0));
      expect(taps, 2, reason: 'and so is its side rim');
    });

    testWidgets('a tool bigger than the plate (the picture icon is 50) shrinks into it: no overflow, nothing outside the plate', (tester) async {
      await tester.pumpWidget(host(micoBottomBarStyle, 50, () {}));
      expect(tester.takeException(), isNull);
      final plate = tester.getRect(find.byKey(const ValueKey('room_gift_plate')));
      final tool = tester.getRect(find.byKey(const ValueKey('tool')));
      expect(plate.size, const Size(41, 41));
      expect(tool.width, lessThanOrEqualTo(plate.width + 0.5));
      expect(tool.height, lessThanOrEqualTo(plate.height + 0.5));
      expect(plate.contains(tool.center), isTrue);
    });

    testWidgets('a bar of the glass looks takes 80 dp (56 and 12 round it) and the comments above it are left with the rest: nothing is laid over them', (tester) async {
      expect(zujajiBottomBarStyle.occupied, 80);
      expect(micoBottomBarStyle.occupied, 56);
      expect(const RoomBottomBarStyle(fieldInk: _ink).occupied, 52, reason: 'the classic bar');
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(
          home: Scaffold(
            body: Column(children: [
              const Expanded(child: SizedBox(key: ValueKey('comments'))),
              SizedBox(key: const ValueKey('bar'), height: zujajiBottomBarStyle.occupied),
            ]),
          ),
        ),
      ));
      final comments = tester.getRect(find.byKey(const ValueKey('comments')));
      final bar = tester.getRect(find.byKey(const ValueKey('bar')));
      expect(comments.bottom, bar.top, reason: 'the comments end where the bar begins');
      expect(bar.height, 80);
    });
  });

  group('the bar of the comments', () {
    testWidgets('the bar under the lit tab is the look\'s colour (the gold of the Nuo look), and white with no look', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      RoomData.instance.room = EnterRoomModel(roomName: 'r');
      Future<void> show() => tester.pumpWidget(ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, __) => const MaterialApp(home: Scaffold(body: SizedBox(height: 400, child: TabbedMessagesView(showTabs: true)))),
          ));
      Color? underline() {
        final lit = tester.widgetList<AnimatedContainer>(find.byType(AnimatedContainer)).map((c) => c.decoration).whereType<BoxDecoration>().where((d) => d.border != null).toList();
        expect(lit, hasLength(1), reason: 'one tab is lit');
        return (lit.single.border! as Border).bottom.color;
      }

      Look.apply({'themes.palette': 'nuo', roomsCommentsPoint: 'nuo'});
      await show();
      await tester.pump();
      expect(underline(), nuoCommentsStyle.tabUnderline());
      expect(underline(), isNot(const Color(0xFFFFFFFF)), reason: 'not the default white');

      Look.apply({'themes.palette': 'nuo', roomsCommentsPoint: 'classic'});
      await tester.pumpWidget(const SizedBox());
      await show();
      await tester.pump();
      expect(underline(), const Color(0xFFFFFFFF), reason: 'with no look the bar is white as it always was');
    });
  });

  group('the halo of the mico ink', () {
    setUp(() => Look.apply({'themes.palette': 'mico', roomsTopBarPoint: 'mico', roomsCommentsPoint: 'mico'}));

    testWidgets('the writing and the icons of the capsule and the circle are drawn with the halo; with no look they are not', (tester) async {
      Widget host(RoomTopBarStyle? style) => ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, __) => MaterialApp(
              home: Scaffold(body: Column(children: [RoomTopCapsule(style: style, child: const Text('room')), RoomTopCircle(style: style, child: const Icon(Icons.close))])),
            ),
          );
      await tester.pumpWidget(host(micoTopBarStyle));
      final text = DefaultTextStyle.of(tester.element(find.text('room'))).style;
      expect(text.shadows, hasLength(2));
      expect(text.shadows!.first.color, AppRole.shadow(0.9));
      expect(IconTheme.of(tester.element(find.byIcon(Icons.close))).shadows, hasLength(2));
      await tester.pumpWidget(host(nuoTopBarStyle));
      expect(DefaultTextStyle.of(tester.element(find.text('room'))).style.shadows, isNull, reason: 'a look with no halo draws plain');
    });

    testWidgets('a comment line and the lit tab are drawn with the halo of the comments look', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final message = UTDChatMessage(senderUserId: '5', senderName: 'Sara', text: 'hello everyone', timestamp: DateTime(2026), messageID: 'm1', userData: const {});
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(home: Scaffold(body: MessagesView(message: message))),
      ));
      await tester.pump();
      final first = tester.widgetList<Text>(find.byType(Text)).first;
      expect(DefaultTextStyle.of(tester.element(find.byWidget(first))).style.shadows, hasLength(2));
    });
  });

  test('the podium of the Nuo family card wears the frames of Naddy Star, with no colour of its own, no role of coin or VIP, no round clip and no empty catch', () {
    final src = File('lib/src/features/room/home_looks/nuo/nuo_rank_cards.dart').readAsStringSync();
    expect(src.contains('0xFF'), isFalse);
    expect(src.contains('AppRole.gold') || src.contains('AppRole.orangeDeep') || src.contains('AppRole.amber'), isFalse);
    expect(src.contains('ClipOval'), isFalse);
    expect(RegExp(r'catch \(_\)\s*\{\s*\}').hasMatch(src), isFalse);
    expect(src.contains('EntityImage('), isTrue);
    expect(src.contains('naddyFrame1') && src.contains('naddyFrame2') && src.contains('naddyFrame3'), isTrue);
  });

  group('the snapy room (made like the naqi room, in the colours of the snapy palette)', () {
    setUp(() => Look.apply({'themes.palette': 'snapy', roomsTopBarPoint: 'snapy', roomsCommentsPoint: 'snapy', roomsBottomBarPoint: 'snapy'}));

    test('the three points give the shapes of the naqi room, and the colour of the gift plate and of the names is the accent of the SNAPY palette, in both modes', () {
      expect(roomsStageSnapy, 'snapy');
      expect(roomTopBarStyle, same(naqiTopBarStyle));
      expect(roomCommentsStyle, same(naqiCommentsStyle));
      expect(roomBottomBarStyle, same(naqiBottomBarStyle));
      for (final mode in [ThemeChoice.light, ThemeChoice.dark]) {
        AppThemeMode.setForTest(mode);
        final accent = (mode == ThemeChoice.light ? snapyPalette.light : snapyPalette.dark).accent;
        expect(naqiBottomBarStyle.giftFill!(), accent);
        expect(naqiCommentsStyle.tabUnderline(), accent);
        expect(naqiCommentsStyle.systemInk(), accent);
      }
    });
  });
}

Color _ink() => const Color(0xFFFFFFFF);
