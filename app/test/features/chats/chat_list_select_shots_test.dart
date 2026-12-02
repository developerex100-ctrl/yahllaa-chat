// A SCREENSHOT TOOL, not a regression test: does nothing unless CHAT_LIST_SHOTS names a folder.
// Draws the real chats page (the All tab) with a chat, a pinned group and a group, and again with a row selected, light and dark.
// With CHAT_I18N_ROOT (the server's Modules folder) the Arabic is the real one.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/chats/api.dart';
import 'package:general/src/features/chats/data/engine/chat_repository.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/daos/rooms_dao.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:general/src/features/chats/presentation/chats/view/chats_page.dart';
import 'package:general/src/features/groups/groups_chat_slots.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;

import '../../support/shot_arabic.dart';

class _Dao implements RoomsDao {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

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

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await l.load();
}

void main() {
  final out = Platform.environment['CHAT_LIST_SHOTS'];
  final enabled = out != null && out.isNotEmpty;
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('chat list shots', (tester) async {
    if (!enabled) return;
    await _font('AppFont', 'C:/Windows/Fonts/arial.ttf');
    await _font('Roboto', 'C:/Windows/Fonts/arial.ttf');
    await _font('MaterialIcons', 'C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
    Directory(out).createSync(recursive: true);
    final arabicRoot = shotArabicRoot;
    final ar = arabicRoot != null;
    final hiveDir = Directory.systemTemp.createTempSync('chat_list_shots_hive_');
    addTearDown(() {
      try {
        hiveDir.deleteSync(recursive: true);
      } on FileSystemException {
        // the folder is already gone
      }
    });
    await tester.runAsync(() async {
      Hive.init(hiveDir.path);
      await Hive.openBox(KeysManager.USER_BOX);
      await initializeDateFormatting('en');
      if (ar) await useRealArabic(arabicRoot);
    });
    final dir = ar ? TextDirection.rtl : TextDirection.ltr;
    final tag = ar ? 'ar' : 'en';

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    var serverId = 100;
    Future<RoomWithLast> room(RoomType type, String title, String preview, int unread, {bool pinned = false}) async {
      final now = DateTime.now().millisecondsSinceEpoch;
      final id = await db.roomsDao.insertRoom(RoomsCompanion.insert(
        type: type,
        serverRoomId: Value(++serverId),
        groupId: type == RoomType.dm ? const Value.absent() : Value(serverId),
        peerUserId: type == RoomType.dm ? Value(serverId) : const Value.absent(),
        title: Value(title),
        myRole: type == RoomType.dm ? const Value.absent() : const Value('member'),
        lastPreviewText: Value(preview),
        unreadCount: Value(unread),
        pinnedAt: Value(pinned ? now : null),
        updatedAt: Value(now - serverId * 600000),
      ));
      return RoomWithLast(room: (await db.roomsDao.findByLocalId(id))!);
    }

    final rooms = [
      await room(RoomType.group, ar ? 'مجموعة الجامعة' : 'Uni group', ar ? 'سارة: نلتقي غدًا' : 'Sara: see you tomorrow', 2, pinned: true),
      await room(RoomType.dm, ar ? 'دينا' : 'Dina', ar ? 'نشوفك بكرة' : 'See you tomorrow', 3),
      await room(RoomType.dm, ar ? 'عمر' : 'Omar', ar ? 'تمام' : 'ok', 0),
      await room(RoomType.group, ar ? 'فريق العمل' : 'Work team', ar ? 'أحمد: تم الرفع' : 'Ahmed: uploaded', 0),
    ];

    await di.reset();
    chatListTabSlot.clear();
    chatStatusSectionSlot.clear();
    chatRowRendererSlot.clear();
    chatRowRendererSlot.register(groupChatRowSlot);
    di.registerSingleton<RoomsDao>(_Dao());
    di.registerSingleton<ChatRepository>(_Repo(rooms));

    Future<void> shoot(String name, ThemeChoice look, {required bool select}) async {
      AppThemeMode.setForTest(look);
      tester.view.physicalSize = const Size(390, 844);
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
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      TestGesture? finger;
      if (select) {
        finger = await tester.startGesture(tester.getCenter(find.text(ar ? 'دينا' : 'Dina')));
        await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 300));
      }
      await tester.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await boundary.toImage(pixelRatio: 1);
        final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
        File('$out/$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
      });
      await finger?.up();
      await tester.pumpWidget(const SizedBox());
    }

    await shoot('chat_list_all_${tag}_light', ThemeChoice.light, select: false);
    await shoot('chat_list_all_${tag}_dark', ThemeChoice.dark, select: false);
    await shoot('chat_list_selected_${tag}_light', ThemeChoice.light, select: true);
    await shoot('chat_list_selected_${tag}_dark', ThemeChoice.dark, select: true);
    addTearDown(tester.view.reset);
  });
}
