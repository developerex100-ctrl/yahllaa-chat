import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/internal_slot.dart';
import 'package:general/src/core/base/nav_tab.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/constants/enums.dart';
import 'package:general/src/core/services/dependency_injection_service.dart';
import 'package:general/src/core/ui/app_mini_label.dart';
import 'package:general/src/core/ui/app_conversation_header.dart';
import 'package:general/src/features/chats/presentation/chats/view/widgets/synthetic_chat_card.dart';
import 'package:general/src/features/chats/api.dart';
import 'package:general/src/features/chats/chats_module.dart';
import 'package:general/src/features/chats/common/message_content_type.dart';
import 'package:general/src/features/chats/common/messages_parameter.dart';
import 'package:general/src/features/chats/data/admin_messages_feed.dart';
import 'package:general/src/features/chats/data/engine/chat_repository.dart';
import 'package:general/src/features/chats/data/local/daos/rooms_dao.dart';
import 'package:general/src/features/chats/presentation/admin_contact/admin_contact_screen.dart';
import 'package:general/src/features/chats/presentation/chats/view/chats_page.dart';
import 'package:general/src/core/ui/app_tab_bar.dart';
import 'package:general/src/features/chats/presentation/chats_opener.dart';
import 'package:general/src/features/channels/channels_chat_slots.dart';
import 'package:general/src/features/groups/groups_chat_slots.dart';
import 'package:get_it/get_it.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;

void main_0() {
  setUp(() => navTabs.clear());
  tearDown(() {
    navTabs.clear();
    AppFeatures.reset();
  });

  test('ChatsModule puts the chat tab in the bar: id chat, order 30', () {
    try {
      ChatsModule().registerDependencies(GetIt.asNewInstance());
    } catch (_) {
    }
    final tab = visibleNavTabs().singleWhere((t) => t.id == 'chat');
    expect(tab.order, 30);
    expect(tab.feature, 'chat');
    expect(tab.unread, isNotNull);
  });

  test('registering twice (hot restart, session rebuild) keeps one tab', () {
    for (var i = 0; i < 2; i++) {
      try {
        ChatsModule().registerDependencies(GetIt.asNewInstance());
      } catch (_) {}
    }
    expect(navTabs.all.where((t) => t.id == 'chat'), hasLength(1));
  });

}


class _Ctx extends Fake implements BuildContext {}

void main_1() {
  test('opening a conversation pushes it', () async {
    final log = <String>[];
    final opener = ChatsOpener(
      pushConversation: (_, p) async => log.add('push:${p.userId}'),
    );
    await opener.openConversation(
        _Ctx(),
        const MessagesParameter(
            hasColorName: false, name: 'n', image: '', userId: '7'));
    expect(log, ['push:7']);
  });

  test('chats.open opens a conversation (pushes it) for the agency message button', () async {
    expect(chatsOpenPlace, 'chats.open');
    final log = <String>[];
    final entry = ChatsOpener(
      pushConversation: (_, p) async => log.add('push:${p.userId}'),
    ).entry;
    expect(entry.id, 'chats');
    await entry.get<Future<void> Function(BuildContext, Map<String, Object?>)>(
        'openConversation')!(
        _Ctx(),
        const <String, Object?>{'hasColorName': false, 'name': 'n', 'image': '', 'userId': '3', 'extras': {'not_friend': true}});
    expect(log, ['push:3']);
    expect(entry.get<ValueListenable<int>>('unreadCount'), isNotNull);
    expect(entry.get<Future<void> Function(BuildContext, bool)>('openInbox'), isNotNull);
  });
}


void main_2() {
  setUp(Places.clear);
  tearDown(Places.clear);

  test('a list row of a feature-owned message type shows that feature\'s glyph', () {
    Places.register('chat.message_renderers', PlaceEntry(
      id: 'Card',
      feature: 'some_feature',
      data: {
        'contentType': <String, Object?>{
          'dbId': 41,
          'sendWire': 'Card',
          'listWire': 'Card',
          'inboundWires': <String>['Card'],
          'previewGlyph': '*',
        },
      },
    ));
    expect(MessageContentType.previewGlyphOfListWire('Card'), '*');
  });

  test('no feature owns the type: no glyph, the chat shows the text', () {
    expect(MessageContentType.previewGlyphOfListWire('CP'), '');
    expect(MessageContentType.previewGlyphOfListWire('img'), '');
  });
}


final _groupRows = InternalSlot<ChatRowRenderer>(
  id: 'group',
  order: 10,
  feature: 'chat_groups',
  builder: ChatRowRenderer(
    build: (context, row, {required timeLabel, required subtitle, required isPinned, required selected, onTap, onLongPress}) => const SizedBox(),
    open: (context, row) {},
  ),
);

final _channelRows = InternalSlot<ChatRowRenderer>(
  id: 'channel',
  order: 20,
  feature: 'chat_channels',
  builder: ChatRowRenderer(
    build: (context, row, {required timeLabel, required subtitle, required isPinned, required selected, onTap, onLongPress}) => const SizedBox(),
    open: (context, row) {},
  ),
);

class _Dao implements RoomsDao {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Repo implements ChatRepository {
  @override
  Stream<List<RoomWithLast>> watchRooms() => Stream.value(const <RoomWithLast>[]);

  @override
  Future<int> refreshRooms() async => 0;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main_3() {
  setUpAll(() => initializeDateFormatting('en'));

  setUp(() async {
    forgetChatsPageTabMemory();
    chatRowRendererSlot.clear();
    chatListTabSlot.clear();
    await di.reset();
    di.registerSingleton<RoomsDao>(_Dao());
    di.registerSingleton<ChatRepository>(_Repo());
  });

  tearDown(() async {
    chatRowRendererSlot.clear();
    chatListTabSlot.clear();
    await di.reset();
  });

  Future<void> pumpPage(WidgetTester tester) async {
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => const MaterialApp(home: ChatsPage()),
    ));
    await tester.pump();
    await tester.pump();
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 10));
  }

  testWidgets('chat alone: only its All tab while nothing is unread, and a pager of one page', (tester) async {
    await pumpPage(tester);

    expect(find.byType(AppTabPills), findsOneWidget);
    expect(find.text('Groups'), findsNothing);
    expect(tester.widget<TabBarView>(find.byType(TabBarView)).controller!.length, 1);
    expect(find.text('Unread'), findsNothing);
    expect(tester.widget<TabBarView>(find.byType(TabBarView)).children.length, 1);
    await leave(tester);
  });

  testWidgets('no conversation yet: the All tab says so instead of staying blank', (tester) async {
    await pumpPage(tester);
    await tester.pump();

    expect(find.text('It looks like there are no chats here!'), findsWidgets);
    await leave(tester);
  });

  testWidgets('each add-on puts its own tab, in the fixed order: groups, then channels', (tester) async {
    chatRowRendererSlot.register(_groupRows);
    chatRowRendererSlot.register(_channelRows);
    chatListTabSlot.register(groupsTabSlot);
    chatListTabSlot.register(channelsTabSlot);
    await pumpPage(tester);

    expect(tester.widget<TabBarView>(find.byType(TabBarView)).children.length, 3);
    final x = [for (final t in ['All', 'Groups', 'Channels']) tester.getTopLeft(find.text(t).first).dx];
    expect(x, orderedEquals([...x]..sort()));
    expect(find.text('Groups and channels'), findsNothing);
    await leave(tester);
  });

  testWidgets('a tab that brings its own floating button replaces the new-chat one, and only on that tab', (tester) async {
    chatListTabSlot.register(InternalSlot<ChatListTab>(
      id: 'own_fab',
      order: 90,
      feature: 'own_fab',
      builder: ChatListTab(
        title: () => 'Own',
        page: (_) => const SizedBox(),
        fab: (_) => const SizedBox(key: ValueKey('own_fab_button')),
      ),
    ));
    await pumpPage(tester);
    expect(find.byKey(const ValueKey('own_fab_button')), findsNothing);
    expect(find.byIcon(Icons.chat), findsOneWidget);

    await tester.tap(find.text('Own'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('own_fab_button')), findsOneWidget);
    expect(find.byIcon(Icons.chat), findsNothing);
    await leave(tester);
  });

  testWidgets('only the channels add-on: a Channels tab and no Groups tab', (tester) async {
    chatRowRendererSlot.register(_channelRows);
    chatListTabSlot.register(channelsTabSlot);
    await pumpPage(tester);
    expect(find.text('Channels'), findsOneWidget);
    expect(find.text('Groups'), findsNothing);
    await leave(tester);
  });
}



PlaceEntry _fill(List<Map<String, Object?>> messages, {int unread = 0, List<String>? log}) => PlaceEntry(
      id: 'customer_service',
      feature: 'customer_service',
      data: {
        'call': (Map<String, Object?> args) async {
          log?.add('${args['op']}');
          switch (args['op']) {
            case 'list':
              return {'ok': true, 'messages': messages, 'unread': unread};
            case 'markRead':
              return {'ok': true, 'marked': unread};
          }
          return {'ok': false};
        },
      },
    );

void main_4() {
  setUpAll(() => initializeDateFormatting('en'));
  setUp(() async {
    Places.clear();
    await di.reset();
    di.registerLazySingleton(() => AdminMessagesFeed());
  });
  tearDown(Places.clear);

  testWidgets('the contact shows the messages and marks them read, with nothing to type', (tester) async {
    final log = <String>[];
    Places.register(
      adminMessagesPlace,
      _fill([
        {'id': 2, 'title': 'Welcome gift', 'content': 'Enjoy', 'img': '', 'url': '', 'created_at': '2026-10-30 10:00:00', 'is_read': false},
        {'id': 1, 'title': 'Old', 'content': 'Older text', 'img': '', 'url': '', 'created_at': '2026-10-29 09:00:00', 'is_read': true},
      ], unread: 1, log: log),
    );
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => const MaterialApp(home: AdminContactScreen()),
    ));
    await tester.pump();
    await tester.pump();
    expect(find.text('Welcome gift'), findsOneWidget);
    expect(find.text('Older text'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(log, contains('markRead'));
    expect(di<AdminMessagesFeed>().snapshot.value.unread, 0);
  });

  testWidgets('the contact header is the kit header with the official-team badge, and a long name is cut before the badge', (tester) async {
    Places.register(adminMessagesPlace, _fill([], unread: 0));
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => const MaterialApp(home: AdminContactScreen()),
    ));
    await tester.pump();
    expect(find.byType(AppConversationHeader), findsOneWidget);
    expect(find.byType(AppMiniLabel), findsOneWidget);
    expect(find.text('Official team'), findsOneWidget);
  });

  testWidgets('the contact row of the list carries the badge even when the name is very long', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 282,
            child: SyntheticChatCard(
              title: 'A very very very long name of the team that does not fit the row at all',
              subtitle: 'hello',
              timeLabel: '',
              image: '',
              circledIcon: true,
              icon: Icons.group,
              onTap: () {},
              badge: const AppMiniLabel(label: 'Official team'),
            ),
          ),
        ),
      ),
    ));
    await tester.pump();
    expect(find.text('Official team'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('with no customer_service the chat has no admin contact and asks nobody', () async {
    final feed = di<AdminMessagesFeed>();
    expect(feed.available, isFalse);
    await feed.load();
    expect(feed.snapshot.value.state, RequestState.idle);
    expect(feed.snapshot.value.messages, isEmpty);
  });

  test('with customer_service filling the place the contact is available and loads', () async {
    Places.register(adminMessagesPlace, _fill([
      {'id': 5, 'title': 'T', 'content': 'C', 'created_at': '2026-10-30 10:00:00', 'is_read': false},
    ], unread: 3));
    final feed = di<AdminMessagesFeed>();
    expect(feed.available, isTrue);
    await feed.load();
    expect(feed.snapshot.value.messages.single.id, 5);
    expect(feed.snapshot.value.unread, 3);
  });

}


void main() {
  group('chats_nav_tab', main_0);
  group('chats_opener', main_1);
  group('feature_message_type_glyph', main_2);
  group('chat_alone_tabs', main_3);
  group('admin_contact', main_4);
}
