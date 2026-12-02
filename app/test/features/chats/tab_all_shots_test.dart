import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/theme/app_theme_mode.dart';
import '../../support/shot_arabic.dart';
import 'package:general/src/features/chats/data/admin_messages_feed.dart';
import 'package:general/src/features/chats/data/engine/chat_repository.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/daos/rooms_dao.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:general/src/features/chats/presentation/chats/view/chats_page.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;

/// Not a regression test: a SCREENSHOT TOOL for the real chats page (the All tab) with real rows and the official-team row.
/// Does nothing unless TAB_ALL_SHOTS names a folder. The only avatars on the page are the ones in the rows: the page draws no
/// portrait strip under the list (the status ring belongs to the Status tab and the avatars of the rows).
class _Repo implements ChatRepository {
  _Repo(this.rooms);

  final List<RoomWithLast> rooms;

  @override
  Stream<List<RoomWithLast>> watchRooms() => Stream.value(rooms);

  @override
  Future<int> refreshRooms() async => 0;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Dao implements RoomsDao {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await l.load();
}

void main() {
  final out = Platform.environment['TAB_ALL_SHOTS'];
  final enabled = out != null && out.isNotEmpty;
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('tab_all shots', (tester) async {
    if (!enabled) return;
    await _font('AppFont', 'C:/Windows/Fonts/arial.ttf');
    await _font('Roboto', 'C:/Windows/Fonts/arial.ttf');
    await _font('MaterialIcons', 'C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
    Directory(out!).createSync(recursive: true);
    final arabicRoot = shotArabicRoot;
    final ar = arabicRoot != null;
    final hiveDir = Directory.systemTemp.createTempSync('tab_all_shots_hive_');
    addTearDown(() {
      try {
        hiveDir.deleteSync(recursive: true);
      } on FileSystemException {}
    });
    await tester.runAsync(() async {
      Hive.init(hiveDir.path);
      await Hive.openBox(KeysManager.USER_BOX);
      await initializeDateFormatting('en');
      if (ar) await useRealArabic(arabicRoot);
    });
    final dir = ar ? TextDirection.rtl : TextDirection.ltr;
    final tag = ar ? 'tab_all_ar' : 'tab_all';

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    var serverId = 100;
    Future<RoomWithLast> room(String title, String preview, int unread, {int? mutedUntil}) async {
      final id = await db.roomsDao.insertRoom(RoomsCompanion.insert(
        type: RoomType.dm,
        serverRoomId: Value(++serverId),
        title: Value(title),
        lastPreviewText: Value(preview),
        unreadCount: Value(unread),
        mutedUntil: Value(mutedUntil),
        updatedAt: Value(DateTime.now().millisecondsSinceEpoch - serverId * 600000),
      ));
      return RoomWithLast(room: (await db.roomsDao.findByLocalId(id))!);
    }

    final rooms = [
      await room(ar ? 'دينا' : 'Dina', ar ? 'نشوفك بكرة' : 'See you tomorrow', 3),
      await room(ar ? 'عمر' : 'Omar', ar ? 'تمام' : 'ok', 0),
      await room(ar ? 'سارة' : 'Sara', ar ? 'رسالة صوتية' : 'Voice message', 120, mutedUntil: DateTime.now().millisecondsSinceEpoch + 86400000),
    ];

    await di.reset();
    di.registerSingleton<RoomsDao>(_Dao());
    di.registerSingleton<ChatRepository>(_Repo(rooms));
    di.registerLazySingleton(() => AdminMessagesFeed());
    Places.register(
      adminMessagesPlace,
      PlaceEntry(id: 'customer_service', feature: 'customer_service', data: {
        'call': (Map<String, Object?> args) async => args['op'] == 'list'
            ? {
                'ok': true,
                'unread': 3,
                'messages': [
                  {'id': 1, 'title': 'New update', 'content': 'New update', 'img': '', 'url': '', 'created_at': '2026-11-03 06:19:00', 'is_read': false},
                ],
              }
            : {'ok': true},
      }),
    );

    Future<void> shoot(String name, ThemeChoice look, TextDirection dir) async {
      AppThemeMode.setForTest(look);
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, __) => MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(fontFamily: 'AppFont', brightness: look == ThemeChoice.dark ? Brightness.dark : Brightness.light),
            builder: (ctx, w) => Directionality(textDirection: dir, child: w!),
            home: const ChatsPage(),
          ),
        ),
      ));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      // An asset picture is decoded off the test clock: without this the official-team logo is not on the frame yet.
      await tester.runAsync(() => precacheImage(AssetImage(AssetsManager.logo), tester.element(find.byType(ChatsPage))));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await boundary.toImage(pixelRatio: 1);
        final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
        File('$out/$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
      });
      await tester.pumpWidget(const SizedBox());
    }

    await shoot('${tag}_light', ThemeChoice.light, dir);
    await shoot('${tag}_dark', ThemeChoice.dark, dir);
    addTearDown(tester.view.reset);
  });
}
