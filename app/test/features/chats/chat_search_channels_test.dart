import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/ui/app_skeleton.dart';
import 'package:general/src/core/ui/app_status_strip.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';

/// The search of the chats list finds chats and groups, never a channel (a channel is on the updates page); the moments card keeps its own height.
void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> room(RoomType type, String title, String body, int n) async {
    final id = await db.roomsDao.insertRoom(RoomsCompanion.insert(type: type, serverRoomId: Value(n), title: Value(title)));
    await db.messagesDao.upsertFromServer(MessagesCompanion.insert(
      clientKey: 'k$n',
      roomId: id,
      kind: MessageKind.user,
      type: MessageContentType.text,
      createdAtClient: n,
      state: MessageState.delivered,
      serverMessageId: Value(n),
      serverSeq: const Value(1),
      body: Value(body),
    ));
  }

  Future<void> seed() async {
    await room(RoomType.dm, 'Match dm', 'match words dm', 1);
    await room(RoomType.group, 'Match group', 'match words group', 2);
    await room(RoomType.channel, 'Match channel', 'match words channel', 3);
  }

  test('the rooms found are chats and groups, not channels', () async {
    await seed();
    final found = (await db.roomsDao.searchRooms('Match')).map((r) => r.room.title).toSet();
    expect(found, {'Match dm', 'Match group'});
  });

  test('the messages found are those of chats and groups, not of channels', () async {
    await seed();
    final found = (await db.roomsDao.searchMessages('match words')).map((h) => h.room.title).toSet();
    expect(found, {'Match dm', 'Match group'});
  });

  test('a search that asks for channels (the updates page) still finds them', () async {
    await seed();
    expect((await db.roomsDao.searchRooms('Match', withChannels: true)).map((r) => r.room.title), contains('Match channel'));
    expect((await db.roomsDao.searchMessages('match words', withChannels: true)).map((h) => h.room.title), contains('Match channel'));
  });

  testWidgets('the moments status card is 150 tall and the status page card 140', (tester) async {
    tester.view.physicalSize = const Size(600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const item = AppStatusItem(name: 'Sara');
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => const MaterialApp(
        home: Scaffold(body: Row(children: [AppStatusCard(key: ValueKey('plain'), item: item), AppStatusCard(key: ValueKey('ring'), item: item, ownerRing: true)])),
      ),
    ));
    expect(tester.getSize(find.byKey(const ValueKey('plain'))).height, closeTo(150.h, 0.5));
    expect(tester.getSize(find.byKey(const ValueKey('ring'))).height, closeTo(140.w, 0.5));
  });

  testWidgets('the status page card, its strip and its skeleton keep 4:7 on a screen that is not the design proportions', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const item = AppStatusItem(name: 'Sara');
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: Column(children: [
            const AppStatusCard(key: ValueKey('ring'), item: item, ownerRing: true),
            AppStatusStrip(key: const ValueKey('strip'), items: const [item], ownerRing: true),
            AppSkeleton.statusStrip(key: const ValueKey('skel'), count: 1, ownerRing: true),
          ]),
        ),
      ),
    ));
    final card = tester.getSize(find.byKey(const ValueKey('ring')));
    expect(card.height / card.width, closeTo(7 / 4, 0.01));
    final skeleton = tester.getSize(find.descendant(of: find.byKey(const ValueKey('skel')), matching: find.byType(AppSkeleton)));
    expect(skeleton.height / skeleton.width, closeTo(7 / 4, 0.01));
    expect(skeleton, card);
    expect(tester.getSize(find.byKey(const ValueKey('skel'))).height, closeTo(card.height, 0.5));
    expect(tester.getSize(find.descendant(of: find.byKey(const ValueKey('strip')), matching: find.byType(ListView))).height, closeTo(card.height, 0.5));
    await tester.pump(const Duration(milliseconds: 100));
  });
}
