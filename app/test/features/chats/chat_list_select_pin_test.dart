import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:flutter/material.dart';
import 'package:general/src/core/base/internal_slot.dart';
import 'package:general/src/features/channels/channels_chat_slots.dart';
import 'package:general/src/features/chats/api.dart';
import 'package:general/src/features/chats/data/engine/chat_repository.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/daos/rooms_dao.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:general/src/features/chats/presentation/chats/view/chats_page.dart';
import 'package:general/src/features/groups/groups_chat_slots.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;

/// The chats list: the All tab holds one-to-one chats and groups only, a long press selects a row the moment it completes (the finger
/// is still down), the selection bar takes the header, a tap adds or drops a row, back closes it, and the pin works on every kind.
class _Dao implements RoomsDao {
  final List<(int, int?)> pins = [];

  @override
  Future<void> setPinned(int roomLocalId, int? pinnedAt) async => pins.add((roomLocalId, pinnedAt));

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

class _NeverRepo implements ChatRepository {
  @override
  Stream<List<RoomWithLast>> watchRooms() => const Stream.empty();

  @override
  Future<int> refreshRooms() async => 0;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Pushes extends NavigatorObserver {
  int pushed = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => pushed++;
}

void main() {
  setUpAll(() => initializeDateFormatting('en'));

  late _Dao dao;
  late _Pushes pushes;
  late List<RoomWithLast> rooms;

  setUp(() async {
    forgetChatsPageTabMemory();
    chatListTabSlot.clear();
    chatStatusSectionSlot.clear();
    chatRowRendererSlot.clear();
    await di.reset();
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    Future<RoomWithLast> add(RoomsCompanion c) async => RoomWithLast(room: (await db.roomsDao.findByLocalId(await db.roomsDao.insertRoom(c)))!);
    rooms = [
      await add(RoomsCompanion.insert(type: RoomType.dm, serverRoomId: const Value(11), peerUserId: const Value(7), title: const Value('Dina'))),
      await add(RoomsCompanion.insert(type: RoomType.group, serverRoomId: const Value(12), groupId: const Value(12), title: const Value('Uni group'), myRole: const Value('member'))),
      await add(RoomsCompanion.insert(type: RoomType.channel, serverRoomId: const Value(13), groupId: const Value(13), title: const Value('Daily news'), myRole: const Value('member'))),
    ];
    dao = _Dao();
    pushes = _Pushes();
    di.registerSingleton<RoomsDao>(dao);
    di.registerSingleton<ChatRepository>(_Repo(rooms));
    chatRowRendererSlot.register(groupChatRowSlot);
    chatRowRendererSlot.register(channelChatRowSlot);
  });

  tearDown(() async {
    chatListTabSlot.clear();
    chatStatusSectionSlot.clear();
    chatRowRendererSlot.clear();
    await di.reset();
  });

  Future<void> pumpPage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(navigatorObservers: [pushes], home: const ChatsPage()),
    ));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// The finger goes down on [text] and stays: nothing lifts it.
  Future<TestGesture> holdOn(WidgetTester tester, String text) async {
    final gesture = await tester.startGesture(tester.getCenter(find.text(text)));
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    return gesture;
  }

  test('the unread badge counts the chats and the groups, never a channel', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    Future<RoomWithLast> add(RoomType type, int unread) async => RoomWithLast(
        room: (await db.roomsDao.findByLocalId(await db.roomsDao.insertRoom(RoomsCompanion.insert(type: type, unreadCount: Value(unread)))))!);
    final all = [await add(RoomType.dm, 2), await add(RoomType.group, 3), await add(RoomType.channel, 40)];
    expect(totalUnreadOfRooms(all), 5);
  });

  testWidgets('the Unread tab is not there while nothing is unread', (tester) async {
    await pumpPage(tester);
    expect(find.text('Unread'), findsNothing);
  });

  testWidgets('the Unread tab appears once a chat has an unread message', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final id = await db.roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.dm, serverRoomId: const Value(21), peerUserId: const Value(8), title: const Value('Omar'), unreadCount: const Value(2)));
    final unread = RoomWithLast(room: (await db.roomsDao.findByLocalId(id))!);
    await di.unregister<ChatRepository>();
    di.registerSingleton<ChatRepository>(_Repo([unread]));
    await pumpPage(tester);
    expect(find.text('Unread'), findsWidgets);
  });

  testWidgets('a tab that comes or goes while the person is on Unread leaves them on Unread', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final id = await db.roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.dm, serverRoomId: const Value(21), peerUserId: const Value(8), title: const Value('Omar'), unreadCount: const Value(2)));
    final unread = RoomWithLast(room: (await db.roomsDao.findByLocalId(id))!);
    await di.unregister<ChatRepository>();
    di.registerSingleton<ChatRepository>(_Repo([unread]));
    final shown = ValueNotifier<bool>(false);
    chatListTabSlot.register(InternalSlot<ChatListTab>(
      id: 'switchable',
      order: 90,
      feature: 'switchable',
      builder: ChatListTab(title: () => 'Own', page: (_) => const SizedBox(), shown: shown),
    ));
    await pumpPage(tester);
    tester.widget<TabBarView>(find.byType(TabBarView)).controller!.animateTo(1);
    await tester.pumpAndSettle();
    expect(tester.widget<TabBarView>(find.byType(TabBarView)).controller!.index, 1);

    shown.value = true;
    await tester.pump();
    await tester.pump();

    final controller = tester.widget<TabBarView>(find.byType(TabBarView)).controller!;
    expect(controller.length, 3);
    expect(controller.index, 1, reason: 'still on Unread');
  });

  testWidgets('a tab that comes while the person is on another add-on tab leaves them on that tab', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final id = await db.roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.dm, serverRoomId: const Value(21), peerUserId: const Value(8), title: const Value('Omar'), unreadCount: const Value(2)));
    final unread = RoomWithLast(room: (await db.roomsDao.findByLocalId(id))!);
    await di.unregister<ChatRepository>();
    di.registerSingleton<ChatRepository>(_Repo([unread]));
    final shown = ValueNotifier<bool>(false);
    chatListTabSlot.register(InternalSlot<ChatListTab>(
      id: 'first',
      order: 80,
      feature: 'first',
      builder: ChatListTab(title: () => 'First', page: (_) => const SizedBox()),
    ));
    chatListTabSlot.register(InternalSlot<ChatListTab>(
      id: 'second',
      order: 90,
      feature: 'second',
      builder: ChatListTab(title: () => 'Second', page: (_) => const SizedBox(), shown: shown),
    ));
    await pumpPage(tester);
    tester.widget<TabBarView>(find.byType(TabBarView)).controller!.animateTo(2);
    await tester.pumpAndSettle();
    expect(tester.widget<TabBarView>(find.byType(TabBarView)).controller!.index, 2, reason: 'on First (All, Unread, First)');

    shown.value = true;
    await tester.pump();
    await tester.pump();

    final controller = tester.widget<TabBarView>(find.byType(TabBarView)).controller!;
    expect(controller.length, 4);
    expect(controller.index, 2, reason: 'still on First');
  });

  testWidgets('the page opens with the Unread tab it had, so the tabs do not jump when the rooms arrive', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final id = await db.roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.dm, serverRoomId: const Value(21), peerUserId: const Value(8), title: const Value('Omar'), unreadCount: const Value(2)));
    final unread = RoomWithLast(room: (await db.roomsDao.findByLocalId(id))!);
    await di.unregister<ChatRepository>();
    di.registerSingleton<ChatRepository>(_Repo([unread]));
    await pumpPage(tester);
    expect(find.text('Unread'), findsWidgets);
    await tester.pumpWidget(const SizedBox());

    await di.unregister<ChatRepository>();
    di.registerSingleton<ChatRepository>(_NeverRepo());
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(navigatorObservers: [pushes], home: const ChatsPage()),
    ));
    await tester.pump();
    expect(tester.widget<TabBarView>(find.byType(TabBarView)).controller!.length, 2, reason: 'before any room arrives');
  });

  testWidgets('the All tab shows the chats and the groups, never a channel', (tester) async {
    await pumpPage(tester);
    expect(find.text('Dina'), findsOneWidget);
    expect(find.text('Uni group'), findsOneWidget);
    expect(find.text('Daily news'), findsNothing);
  });

  for (final name in ['Uni group', 'Dina']) {
    testWidgets('a long press on $name selects it while the finger is still down, and opens no screen', (tester) async {
      await pumpPage(tester);
      final before = pushes.pushed;
      final finger = await holdOn(tester, name);
      expect(find.byKey(const ValueKey('chat_selection_bar')), findsOneWidget);
      expect(find.byKey(const ValueKey('chat_row_selected_tick')), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      await finger.up();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('chat_selection_bar')), findsOneWidget);
      expect(pushes.pushed, before);
    });
  }

  testWidgets('the selected row is shaded across the whole width, with no margin and no corners', (tester) async {
    await pumpPage(tester);
    final finger = await holdOn(tester, 'Uni group');
    final shade = find.ancestor(of: find.text('Uni group'), matching: find.byType(Material)).first;
    expect(tester.getSize(shade).width, 390);
    expect(tester.getTopLeft(shade).dx, 0);
    expect(tester.widget<Material>(shade).borderRadius, isNull);
    await finger.up();
  });

  testWidgets('a tap adds a row, a tap on a picked row drops it, and the last one closes the selection', (tester) async {
    await pumpPage(tester);
    final finger = await holdOn(tester, 'Dina');
    await finger.up();
    await tester.pump();
    await tester.tap(find.text('Uni group'));
    await tester.pump();
    expect(find.text('2'), findsOneWidget);
    await tester.tap(find.text('Uni group'));
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
    await tester.tap(find.text('Dina'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('chat_selection_bar')), findsNothing);
  });

  testWidgets('back closes the selection and stays on the list', (tester) async {
    await pumpPage(tester);
    final finger = await holdOn(tester, 'Uni group');
    await finger.up();
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('chat_selection_back')));
    await tester.pump();
    expect(find.byKey(const ValueKey('chat_selection_bar')), findsNothing);
    expect(find.text('Uni group'), findsOneWidget);
  });

  testWidgets('the pin on the bar pins a selected group and closes the selection', (tester) async {
    await pumpPage(tester);
    final finger = await holdOn(tester, 'Uni group');
    await finger.up();
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('chat_selection_pin')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(dao.pins.first.$1, rooms[1].room.localId);
    expect(dao.pins.first.$2, isNotNull);
    expect(find.byKey(const ValueKey('chat_selection_bar')), findsNothing);
  });

  testWidgets('a group and a chat selected together can be pinned but the delete is only for chats', (tester) async {
    await pumpPage(tester);
    final finger = await holdOn(tester, 'Dina');
    await finger.up();
    await tester.pump();
    expect(find.byKey(const ValueKey('chat_selection_delete')), findsOneWidget);
    await tester.tap(find.text('Uni group'));
    await tester.pump();
    expect(find.byKey(const ValueKey('chat_selection_delete')), findsNothing);
    expect(find.byKey(const ValueKey('chat_selection_pin')), findsOneWidget);
  });
}
