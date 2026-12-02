import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/place_actions.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/entities/user_entity.dart';
import 'package:general/src/core/services/dependency_injection_service.dart';
import 'package:general/src/core/ui/app_tab_bar.dart';
import 'package:general/src/core/ui/color_manager.dart';
import 'package:general/src/features/chats/chats_module.dart';
import 'package:general/src/features/chats/data/engine/chat_repository.dart';
import 'package:general/src/features/chats/data/local/daos/rooms_dao.dart';
import 'package:general/src/features/chats/presentation/chats/view/chats_page.dart';
import 'package:general/src/core/ui/app_count_dot.dart';
import 'package:general/src/features/chats/presentation/chats/view/widgets/chats_search_bar.dart';
import 'package:general/src/features/chats/presentation/chats/view/widgets/synthetic_chat_card.dart';
import 'package:get_it/get_it.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;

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

void _fillProfile(List<String> log, {int unread = 3, List<UserEntity> people = const [], ValueNotifier<int>? changes}) {
  final feed = ValueNotifier<PeopleFeed>(PeopleFeed(people: people));
  Places.register(
      'social.visitors',
      PlaceEntry(id: 'social', feature: 'profile', data: {
        'feed': () => feed,
        'loaded': () => true,
        'count': () => people.length,
        'unread': () => changes?.value ?? unread,
        if (changes != null) 'unread_changes': () => changes,
        'call': (Map<String, Object?> args) async {
          log.add('visitors:${args['op']}');
          return {'ok': true};
        },
      }));
  Places.register(
      'social.relations',
      PlaceEntry(id: 'social', feature: 'profile', data: {
        'call': (Map<String, Object?> args) async {
          log.add('relations:${args['op']}:${args['tab']}');
          return {'ok': true};
        },
      }));
}

void main() {
  setUpAll(() => initializeDateFormatting('en'));
  setUp(() async {
    Places.clear();
    await di.reset();
    di.registerSingleton<RoomsDao>(_Dao());
    di.registerSingleton<ChatRepository>(_Repo());
  });
  tearDown(() async {
    Places.clear();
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

  test('the chat no longer says it draws the visitors: the profile does', () {
    try {
      ChatsModule().registerDependencies(GetIt.asNewInstance());
    } catch (_) {}
    expect(Places.entries('profile.visitors_home'), isEmpty);
  });

  testWidgets('even with the profile filled, the chat page has no visitors icon, no count and never loads them', (tester) async {
    final log = <String>[];
    _fillProfile(log, unread: 3, people: const [UserEntity(id: 7, name: 'Salma')]);
    await pumpPage(tester);

    expect(find.byIcon(Icons.directions_walk), findsNothing);
    expect(find.byType(AppCountDot), findsNothing);
    expect(log, isNot(contains('visitors:load')));
    expect(find.byType(SyntheticChatCard), findsNothing);
    await leave(tester);
  });

  testWidgets('the search is hidden when the page opens and a pull down shows it', (tester) async {
    await pumpPage(tester);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(ChatsSearchBar), findsNothing);

    await tester.fling(find.byType(ListView).first, const Offset(0, 300), 1000);
    await tester.pumpAndSettle();
    expect(find.byType(ChatsSearchBar), findsOneWidget);
    await leave(tester);
  });

  testWidgets('the pills sit on the page itself: the tabs bar paints no fill of its own', (tester) async {
    await pumpPage(tester);
    final bar = tester.widget<AppBar>(find.descendant(of: find.byType(AppTabsAppBar), matching: find.byType(AppBar)));
    expect(bar.backgroundColor, ColorManager.transparent);
    await leave(tester);
  });

  testWidgets('the search sits above the tabs', (tester) async {
    await pumpPage(tester);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.fling(find.byType(ListView).first, const Offset(0, 300), 1000);
    await tester.pumpAndSettle();

    final search = tester.getRect(find.byType(ChatsSearchBar));
    final firstTab = tester.getRect(find.text('All').first);
    expect(search.bottom, lessThanOrEqualTo(firstTab.top), reason: 'the field is over the tab pills');
    await leave(tester);
  });
}
