import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/base_response.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/network/dio_factory.dart';
import 'package:general/src/core/network/network_exceptions.dart';
import 'package:general/src/features/chats/common/share_wire.dart';
import 'package:general/src/features/chats/data/engine/in_app_chat_notifier.dart';
import 'package:general/src/features/chats/data/engine/realtime_message_mapper.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/daos/rooms_dao.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:general/src/features/chats/data/share_key_settings.dart';
import 'package:general/src/features/chats/presentation/chats/view/widgets/room_to_conversation_mapper.dart';
import 'package:general/src/features/messages/chat_share_target.dart';
import 'package:general/src/features/messages/data/mappers/drift_message_mapper.dart';
import 'package:general/src/features/messages/message_params.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;

void main_0() {
  const wire = 'share_reel:k:desc\n:9:Reel';

  Future<Either<NetworkExceptions, BaseResponse<String>>> ok(
          SendMessageAllPram _) async =>
      const Right(BaseResponse(success: true, message: 'sent', data: 'x'));

  group('audience -> the wire params the server expects', () {
    test('everyone', () {
      final p = ChatShareTarget.paramsFor(
          const {'audience': 'all', 'message': wire, 'mediaUrl': 'u'});
      expect([p.type, p.users, p.exceptUsers, p.url, p.message],
          ['all', '', '', 'u', wire]);
    });
    test('only the picked ones', () {
      final p = ChatShareTarget.paramsFor(
          const {'audience': 'only', 'message': wire, 'userIds': [4, 5]});
      expect([p.type, p.users, p.exceptUsers], ['one', '4,5', '']);
    });
    test('everyone except the picked ones', () {
      final p = ChatShareTarget.paramsFor(
          const {'audience': 'allExcept', 'message': wire, 'userIds': [4, 5]});
      expect([p.type, p.users, p.exceptUsers], ['not', '', '4,5']);
    });
  });

  test('success returns the server text and reloads the conversation list',
      () async {
    var refreshed = 0;
    final t = ChatShareTarget(send: ok, refreshChats: () => refreshed++);
    final answer = await t.call(const {'audience': 'all', 'message': wire});
    expect(answer, {'ok': true, 'message': 'sent'});
    expect(refreshed, 1);
  });

  test('a refusal answers not ok with the readable reason and no reload',
      () async {
    var refreshed = 0;
    final t = ChatShareTarget(
      send: (_) async => const Left(BadRequest('blocked')),
      refreshChats: () => refreshed++,
    );
    final answer = await t.call(const {'audience': 'all', 'message': wire});
    expect(answer['ok'], isFalse);
    expect('${answer['message']}', contains('blocked'));
    expect(refreshed, 0);
  });

}


class _Dio implements DioFactory {
  _Dio(this.answers);
  final List<Object> answers;
  int calls = 0;

  @override
  Future<Response<dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    Map<String, dynamic>? headers,
    bool forceRefresh = false,
    Duration? cacheDuration,
    ProgressCallback? onSendProgress,
    CancelToken? cancelToken,
  }) async {
    final answer = answers[calls < answers.length ? calls : answers.length - 1];
    calls++;
    if (answer is Exception) throw answer;
    return Response(requestOptions: RequestOptions(path: path), data: answer);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

void main_1() {
  tearDown(() {
    Places.clear();
  });

  test('the key comes from data.shared_key and is kept after the first read', () async {
    final dio = _Dio([{'data': {'shared_key': 'abc'}}]);
    final settings = ShareKeySettings(dio);
    expect(await settings.sharedKey(), 'abc');
    expect(await settings.sharedKey(), 'abc');
    expect(dio.calls, 1);
  });

}




const _key = 'SECRETKEY';

void main_2() {
  setUpAll(() {
    ShareWire.register(ShareKind(prefix: 'share_item:', kind: 'Item', label: () => 'Item'));
    ShareWire.register(ShareKind(prefix: 'share_reel:', kind: 'Reel', label: () => 'Reels'));
  });
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ShareWire.previewText', () {
    test('an item whose name contains ":" previews as Item · name', () {
      final p = ShareWire.previewText('share_item:$_key:Party: 10:30 tonight\n:54:Item')!;

      expect(p, contains('Party: 10:30 tonight'));
      expect(p, isNot(contains(_key)));
      expect(p, isNot(contains('share_item')));
    });

    test('a malformed room wire falls back to a generic room label', () {
      for (final body in [
        'share_item:$_key:no id here',
        'share_item:$_key:name\n:abc:Item',
        'share_item:$_key',
      ]) {
        final p = ShareWire.previewText(body);
        expect(p, isNotNull, reason: body);
        expect(p, isNot(contains(_key)), reason: body);
        expect(p, isNot(contains('share_item')), reason: body);
      }
    });

    test('a malformed reel wire falls back too', () {
      final p = ShareWire.previewText('share_reel:$_key:broken')!;

      expect(p, isNot(contains(_key)));
    });

    test('ordinary text is left alone', () {
      expect(ShareWire.previewText('see you at 10:30'), isNull);
      expect(ShareWire.previewText(null), isNull);
    });

    test('looksLikeShare catches malformed wires parse() rejects', () {
      expect(ShareWire.parse('share_item:$_key:no id'), isNull);
      expect(ShareWire.looksLikeShare('share_item:$_key:no id'), isTrue);
      expect(ShareWire.looksLikeShare('hello'), isFalse);
    });
  });

  group('in-app banner', () {
    test('an incoming shared item shows Item · name, not the wire', () {
      final line = InAppChatNotifier.previewFor({
        'type': 'img',
        'message': "share_item:$_key:Mim's list\n:136:Item",
      });

      expect(line, contains("Mim's list"));
      expect(line, isNot(contains(_key)));
      expect(line, isNot(contains('share_item')));
    });

    test('a malformed share in a banner is still hidden', () {
      final line = InAppChatNotifier.previewFor({'message': 'share_item:$_key:x'});

      expect(line, isNot(contains(_key)));
    });

    test('a normal text message is shown as is', () {
      expect(InAppChatNotifier.previewFor({'message': 'hi there'}), 'hi there');
    });
  });
}




const _wire = 'share_item:SECRETKEY:Mim\'s list\n:136:Item';

Map<String, dynamic> _serverRow({String type = 'img', String? message = _wire}) => {
      'id': 283,
      'room_id': 900,
      'server_seq': 12,
      'client_key': null,
      'sender_id': 9,
      'kind': 'user',
      'type': type,
      'message': message,
      'status': 'received',
      'created_at': '2026-09-25T13:13:41+00:00',
      'albums': [
        {
          'id': 77,
          'user_id': 5,
          'file': 'rooms/095d4ff8429086c34f759f3e665e22d1ec49a511.png',
          'frame': null,
          'type': 'img',
          'duration': '',
        }
      ],
    };

void main_3() {
  setUpAll(() async {
    await initializeDateFormatting('en');
    ShareWire.register(ShareKind(prefix: 'share_item:', kind: 'Item', label: () => 'Item'));
    ShareWire.register(ShareKind(prefix: 'share_reel:', kind: 'Reel', label: () => 'Reels'));
  });
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() async => db.close());

  Future<int> seedRoom() => db.roomsDao.insertRoom(
        RoomsCompanion.insert(type: RoomType.dm, serverRoomId: const Value(900)),
      );

  Future<Message> roundTrip(Map<String, dynamic> json) async {
    final room = await seedRoom();
    final comp = const RealtimeMessageMapper().toCompanion(json, roomLocalId: room);
    await db.messagesDao.upsertFromServer(comp!);
    return (await db.messagesDao.findByServerMessageId(json['id'] as int))!;
  }

  group('server media rows reach the 1:1 thread as media', () {
    test('a shared live keeps its image type and its cover', () async {
      final row = await roundTrip(_serverRow());
      final e = DriftMessageMapper.toEntity(row, currentUserId: 5);

      expect(row.type, MessageContentType.image);
      expect(e.type, 'img');
      expect(e.albums?.file, 'rooms/095d4ff8429086c34f759f3e665e22d1ec49a511.png');
    });

    test('a plain photo from the server is an image too', () async {
      final row = await roundTrip(_serverRow(message: null));

      expect(DriftMessageMapper.toEntity(row, currentUserId: 5).type, 'img');
    });

    test('a voice note from the server is audio', () async {
      final row = await roundTrip(_serverRow(type: 'voice', message: null));

      expect(row.type, MessageContentType.audio);
      expect(DriftMessageMapper.toEntity(row, currentUserId: 5).type, 'voice');
    });
  });

  group('chats list', () {
    test('a shared live previews as a label, never the wire or the key', () async {
      final room = await seedRoom();
      final comp = const RealtimeMessageMapper().toCompanion(_serverRow(), roomLocalId: room);
      await db.messagesDao.upsertFromServer(comp!);
      final chat = RoomToConversationMapper.toUserChat(RoomWithLast(
        room: (await db.roomsDao.findByLocalId(room))!,
        last: await db.messagesDao.findByServerMessageId(283),
      ));

      expect(chat.lastMessage.message, isNot(contains('share_item')));
      expect(chat.lastMessage.message, isNot(contains('SECRETKEY')));
      expect(chat.lastMessage.message, contains("Mim's list"));
      expect(chat.lastMessage.type, 'text');
    });
  });

}


void main() {
  group('chat_share_target', main_0);
  group('share_key_settings', main_1);
  group('share_wire_never_shown_raw', main_2);
  group('chat_shared_item_message', main_3);
}
