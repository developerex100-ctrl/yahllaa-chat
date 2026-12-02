import 'package:dartz/dartz.dart' hide State;
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/base_repository.dart';
import 'package:general/src/core/base/base_response.dart';
import 'package:general/src/core/constants/enums.dart';
import 'package:general/src/core/network/network_exceptions.dart';
import 'package:general/src/core/services/dependency_injection_service.dart';
import 'package:general/src/features/chats/data/engine/chat_repository.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/daos/rooms_dao.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:general/src/features/chats/presentation/chats/bloc/friend_search/friend_search_cubit.dart';
import 'package:general/src/features/chats/presentation/chats/view/chats_page.dart';
import 'package:general/src/features/chats/chat_strings.dart';
import 'package:general/src/features/user_search/domain/use_case/search_use_case.dart';
import 'package:general/src/features/user_search/user_search.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;

const _ownerAnswer = <String, dynamic>{
  'user': [
    {
      'id': 1,
      'uid': '9000001',
      'name': 'احمد سمير',
      'profile': {'image': '', 'joined_at': '2026-10-29', 'gender': 1, 'age': 31},
      'type_user': 0,
    },
  ],
};

class _Search implements UserSearchRepository {
  _Search(this.answer);

  Map<String, dynamic>? answer;
  final calls = <List<String?>>[];

  @override
  ResultFuture<BaseResponse<SearchModel>> search(String keyWord, String? scope, String? page) async {
    calls.add([keyWord, scope, page]);
    final a = answer;
    if (a == null) return const Left(NetworkExceptions());
    return Right(BaseResponse<SearchModel>(success: true, message: '', data: SearchModel.fromJson(a)));
  }
}

class _Dao implements RoomsDao {
  _Dao({this.hits = const []});
  final List<MessageHit> hits;

  @override
  Future<List<RoomWithLast>> searchRooms(String query, {bool withChannels = false}) async => const [];

  @override
  Future<List<MessageHit>> searchMessages(String query, {int limit = 60, bool withChannels = false}) async => hits;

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

void main() {
  setUpAll(() => initializeDateFormatting('en'));

  group('the cubit asks the base search, not the friends only scope', () {
    test('a number goes with no scope: a person who is not a friend is found', () async {
      final repo = _Search(_ownerAnswer);
      final cubit = FriendSearchCubit(SearchUseCase(repo));
      await cubit.search('9000001');
      expect(repo.calls.single, ['9000001', null, null]);
      expect(cubit.state.reqState, RequestState.loaded);
      expect(cubit.state.users.single.id, 1);
      await cubit.close();
    });

    test('nobody found ends in empty, a failed request ends in error', () async {
      final repo = _Search(const {'user': []});
      final cubit = FriendSearchCubit(SearchUseCase(repo));
      await cubit.search('zzz');
      expect(cubit.state.reqState, RequestState.empty);
      repo.answer = null;
      await cubit.search('zzz2');
      expect(cubit.state.reqState, RequestState.error);
      await cubit.close();
    });
  });

  group('the search of the conversations screen', () {
    late AppDatabase db;
    late _Search repo;

    setUp(() async {
      await di.reset();
      repo = _Search(_ownerAnswer);
      di.registerSingleton<SearchUseCase>(SearchUseCase(repo));
      di.registerSingleton<ChatRepository>(_Repo());
    });

    tearDown(() async {
      await di.reset();
    });

    Future<void> search(WidgetTester tester, String text) async {
      // The field is hidden when the page opens; a pull down on the list shows it.
      if (find.byType(TextField).evaluate().isEmpty) {
        await tester.fling(find.byType(ListView).first, const Offset(0, 300), 1000);
        await tester.pumpAndSettle();
      }
      await tester.enterText(find.byType(TextField), text);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      await tester.pump();
    }

    Future<void> open(WidgetTester tester, RoomsDao dao) async {
      di.registerSingleton<RoomsDao>(dao);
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

    testWidgets('a number: the person is listed and no spinner is left (was a spinner forever)', (tester) async {
      await open(tester, _Dao());
      await search(tester, '9000001');

      expect(repo.calls.last, ['9000001', null, null]);
      expect(find.text('احمد سمير'), findsOneWidget);
      expect(find.text(ChatStrings.peopleOnApp), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await leave(tester);
    });

    testWidgets('nobody found: "no results", not a spinner', (tester) async {
      repo.answer = const {'user': []};
      await open(tester, _Dao());
      await search(tester, '0000001');

      expect(find.text(ChatStrings.noSearchResults), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await leave(tester);
    });

    testWidgets('the request fails: a message and a retry that asks again', (tester) async {
      repo.answer = null;
      await open(tester, _Dao());
      await search(tester, '9000001');

      expect(find.text(ChatStrings.searchFailed), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      repo.answer = _ownerAnswer;
      await tester.tap(find.text(ChatStrings.tryAgain));
      await tester.pump();
      await tester.pump();
      expect(find.text('احمد سمير'), findsOneWidget);
      expect(find.text(ChatStrings.searchFailed), findsNothing);
      await leave(tester);
    });

    testWidgets('a word: the people and the messages that hold it are two sections of one screen, the word marked', (tester) async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      late List<MessageHit> hits;
      await tester.runAsync(() async {
        final room = await db.roomsDao.insertRoom(RoomsCompanion.insert(
          type: RoomType.dm,
          serverRoomId: const Value(5),
          title: const Value('Sara'),
        ));
        await db.messagesDao.upsertFromServer(MessagesCompanion.insert(
          clientKey: 'k1',
          roomId: room,
          kind: MessageKind.user,
          type: MessageContentType.text,
          createdAtClient: 1,
          state: MessageState.sent,
          serverMessageId: const Value(10),
          serverSeq: const Value(1),
          body: const Value('see you tomorrow, said ahmed'),
        ));
        hits = await db.roomsDao.searchMessages('ahmed');
        await db.close();
      });
      expect(hits, hasLength(1));

      await open(tester, _Dao(hits: hits));
      await search(tester, 'ahmed');

      expect(find.text('احمد سمير'), findsOneWidget);
      expect(find.text(ChatStrings.peopleOnApp), findsOneWidget);
      expect(find.text('Sara'), findsOneWidget);
      final rich = tester.widgetList<RichText>(find.byType(RichText)).where((r) {
        final span = r.text as TextSpan;
        return (span.children ?? const <InlineSpan>[]).any((c) => c is TextSpan && c.text == 'ahmed' && c.style?.backgroundColor != null);
      });
      expect(rich, isNotEmpty, reason: 'the matched word of the message is marked');
      await leave(tester);
    });
  });
}
