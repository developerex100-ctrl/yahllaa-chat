// The system lines of a group and a channel: the person a line is about (not who did it), where the meta is stored, the row of the list,
// and an old line with no meta that must never show a raw event name.

import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/channels/channels_chat_slots.dart';
import 'package:general/src/features/channels/data/data_source/channels_remote_data_source.dart';
import 'package:general/src/features/channels/domain/entities/channel_member_entity.dart';
import 'package:general/src/features/channels/presentation/channel_chat/view/widgets/channel_system_message.dart';
import 'package:general/src/features/chat_stories/chat_stories_strings.dart';
import 'package:general/src/features/chats/data/engine/realtime_message_mapper.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:general/src/features/groups/domain/entities/group_member_entity.dart';
import 'package:general/src/features/groups/groups_chat_slots.dart';
import 'package:general/src/features/groups/presentation/group_chat/view/widgets/group_system_message.dart';
import 'package:sqlite3/sqlite3.dart';

Message _line(String event, {int? sender = 1, String? meta}) => Message(
      localId: 1,
      clientKey: 'k$event',
      roomId: 1,
      senderId: sender,
      kind: MessageKind.system,
      systemEvent: event,
      systemMetaJson: meta,
      type: MessageContentType.text,
      createdAtClient: 1,
      state: MessageState.sent,
      deleteState: MessageDeleteState.none,
      forwarded: false,
    );

Widget _host(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: child)),
    );

const _gMembers = [
  GroupMemberEntity(userId: 1, name: 'Owner'),
  GroupMemberEntity(userId: 2, name: 'Sara'),
  GroupMemberEntity(userId: 3, name: 'Omar'),
  GroupMemberEntity(userId: 4, name: 'Lina'),
];
const _cMembers = [
  ChannelMemberEntity(userId: 1, name: 'Owner'),
  ChannelMemberEntity(userId: 2, name: 'Sara'),
  ChannelMemberEntity(userId: 3, name: 'Omar'),
];

class _Dio extends Fake implements DioFactory {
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
  }) async =>
      Response<dynamic>(requestOptions: RequestOptions(path: path), statusCode: 200, data: {
        'data': [
          {
            'id': 7,
            'server_seq': 7,
            'sender_id': 1,
            'kind': 'system',
            'system_event': 'member_promoted',
            'system_meta': {'user_id': 2, 'names': [{'id': 2, 'name': 'Sara'}]},
            'type': 'text',
            'created_at': '2026-11-12T10:00:00+00:00',
          },
        ],
        'paginates': {'limit': 20, 'has_more': false},
      });
}

void main() {
  Future<void> showGroup(WidgetTester tester, Message m, [List<GroupMemberEntity> members = _gMembers]) =>
      tester.pumpWidget(_host(GroupSystemMessage(message: m, members: members)));
  Future<void> showChannel(WidgetTester tester, Message m, [List<ChannelMemberEntity> members = _cMembers]) =>
      tester.pumpWidget(_host(ChannelSystemMessage(message: m, members: members)));

  group('a group line is about the person, not the one who did it', () {
    testWidgets('a promotion names the promoted member, not the owner who promoted', (tester) async {
      await showGroup(tester, _line('member_promoted', meta: '{"user_id":2}'));
      expect(find.text('Sara is now an admin'), findsOneWidget);
    });

    testWidgets('an ownership transfer names the new owner (to), not the old one', (tester) async {
      await showGroup(tester, _line('owner_transferred', meta: '{"from":1,"to":3}'));
      expect(find.text('Omar is now the group owner'), findsOneWidget);
    });

    testWidgets('the live name of the member wins over the name the server wrote', (tester) async {
      await showGroup(tester, _line('member_promoted', meta: '{"user_id":2,"names":[{"id":2,"name":"Sara Old"}]}'));
      expect(find.text('Sara is now an admin'), findsOneWidget);
    });

    testWidgets('a person who is gone from the list is named by the name the server wrote', (tester) async {
      await showGroup(tester, _line('member_kicked', meta: '{"user_id":9,"names":[{"id":9,"name":"Gone"}]}'));
      expect(find.text('Gone was removed from the group'), findsOneWidget);
    });

    testWidgets('a join with no meta is about the author', (tester) async {
      await showGroup(tester, _line('member_joined', sender: 2));
      expect(find.text('Sara joined the group'), findsOneWidget);
    });

    testWidgets('people added together: one, two, and more than two', (tester) async {
      await showGroup(tester, _line('members_joined', meta: '{"user_ids":[2]}'));
      expect(find.text('Sara joined the group'), findsOneWidget);
      await showGroup(tester, _line('members_joined', meta: '{"user_ids":[2,3]}'));
      expect(find.text('Sara and Omar joined the group'), findsOneWidget);
      await showGroup(tester, _line('members_joined', meta: '{"user_ids":[2,3,4]}'));
      expect(find.text('Sara, Omar and 1 others joined the group'), findsOneWidget);
      await showGroup(tester, _line('members_joined', meta: '{"user_ids":[2,3,4,1]}'));
      expect(find.text('Sara, Omar and 2 others joined the group'), findsOneWidget);
    });

    testWidgets('an old line with no meta says the generic text, never an event name', (tester) async {
      await showGroup(tester, _line('member_kicked'));
      expect(find.text('The group was updated'), findsOneWidget);
      expect(find.textContaining('member_kicked'), findsNothing);
      await showGroup(tester, _line('members_joined'));
      expect(find.text('The group was updated'), findsOneWidget);
      expect(find.textContaining('members_joined'), findsNothing);
    });
  });

  group('a channel line is about the person, not the one who did it', () {
    testWidgets('promotion, transfer, live name, snapshot and self event', (tester) async {
      await showChannel(tester, _line('member_promoted', meta: '{"user_id":2}'));
      expect(find.text('Sara is now an admin'), findsOneWidget);
      await showChannel(tester, _line('owner_transferred', meta: '{"from":1,"to":3}'));
      expect(find.text('Omar is now the channel owner'), findsOneWidget);
      await showChannel(tester, _line('member_promoted', meta: '{"user_id":2,"names":[{"id":2,"name":"Sara Old"}]}'));
      expect(find.text('Sara is now an admin'), findsOneWidget);
      await showChannel(tester, _line('member_kicked', meta: '{"user_id":9,"names":[{"id":9,"name":"Gone"}]}'));
      expect(find.text('Gone was removed from the channel'), findsOneWidget);
      await showChannel(tester, _line('member_joined', sender: 2));
      expect(find.text('Sara followed the channel'), findsOneWidget);
    });

    testWidgets('an old line with no meta says the generic text, never an event name', (tester) async {
      await showChannel(tester, _line('member_kicked'));
      expect(find.text('The channel was updated'), findsOneWidget);
      expect(find.textContaining('member_kicked'), findsNothing);
    });
  });

  group('the last line of a list row', () {
    test('only an event about the author may use the author name', () {
      expect(groupSystemRowLine('member_joined', 'Sara'), 'Sara joined the group');
      expect(groupSystemRowLine('member_left', 'Sara'), 'Sara left the group');
      expect(groupSystemRowLine('member_promoted', 'Owner'), '');
      expect(groupSystemRowLine('member_kicked', 'Owner'), '');
      expect(channelSystemRowLine('member_joined', 'Sara'), 'Sara followed the channel');
      expect(channelSystemRowLine('member_left', 'Sara'), 'Sara unfollowed the channel');
      expect(channelSystemRowLine('member_promoted', 'Owner'), '');
      expect(channelSystemRowLine('member_kicked', 'Owner'), '');
    });
  });

  group('the meta is written to the database', () {
    const mapper = RealtimeMessageMapper();

    test('the realtime mapper keeps system_meta as json, and null for a line without one', () {
      final c = mapper.toCompanion({
        'client_key': 'u1',
        'chat_room_id': 1,
        'kind': 'system',
        'system_event': 'member_promoted',
        'system_meta': {'user_id': 2, 'names': [{'id': 2, 'name': 'Sara'}]},
      }, roomLocalId: 1)!;
      expect(jsonDecode(c.systemMetaJson.value!), {'user_id': 2, 'names': [{'id': 2, 'name': 'Sara'}]});
      final plain = mapper.toCompanion({'client_key': 'u2', 'chat_room_id': 1, 'message': 'hi'}, roomLocalId: 1)!;
      expect(plain.systemMetaJson.value, isNull);
    });

    test('the meta survives the insert and the read of the row', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final room = await db.roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.group));
      final c = mapper.toCompanion({
        'client_key': 'u1',
        'id': 41,
        'chat_room_id': 1,
        'kind': 'system',
        'system_event': 'member_promoted',
        'system_meta': {'user_id': 2},
      }, roomLocalId: room)!;
      await db.into(db.messages).insert(c);
      final row = (await db.select(db.messages).get()).single;
      expect(jsonDecode(row.systemMetaJson!), {'user_id': 2});
    });

    test('the posts a channel preview brings keep the meta', () async {
      final page = await ChannelsRemoteDataSourceImp(_Dio()).fetchChannelPosts(4);
      expect(jsonDecode(page.posts.single.systemMetaJson!)['user_id'], 2);
    });
  });

  test('the migration to 18 adds the column to a real schema 17 file and keeps its rows', () async {
    final dir = Directory.systemTemp.createTempSync('chat_v17_cols_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/chat.sqlite');
    final fresh = AppDatabase.forTesting(NativeDatabase(file));
    await fresh.customSelect('SELECT 1').get();
    await fresh.close();
    final raw = sqlite3.open(file.path);
    raw.execute('ALTER TABLE messages DROP COLUMN system_meta_json');
    raw.execute("INSERT INTO rooms (local_id, server_room_id, type, title, member_count, updated_at) VALUES (1, 11, 2, 'G', 0, 1)");
    raw.execute("INSERT INTO messages (local_id, client_key, room_id, kind, type, created_at_client, state, body, server_message_id, server_seq) VALUES (1,'k',1,0,0,5,1,'hello',77,1)");
    raw.execute('PRAGMA user_version = 17');
    List<String> columns() => [for (final r in raw.select('PRAGMA table_info(messages)')) r['name'] as String];
    expect(columns(), isNot(contains('system_meta_json')), reason: 'the file is a real schema 17 one');
    raw.dispose();

    final db = AppDatabase.forTesting(NativeDatabase(file));
    addTearDown(() async => db.close());
    final m = (await db.messagesDao.findByServerMessageId(77))!;
    expect([m.body, m.systemMetaJson], ['hello', null]);
    final cols = await db.customSelect('PRAGMA table_info(messages)').get();
    expect(cols.map((r) => r.read<String>('name')), contains('system_meta_json'));
    expect((await db.customSelect('PRAGMA user_version').getSingle()).read<int>('user_version'), 18);
  });

  test('the word of the muted part of the status list is Not important', () {
    expect(ChatStoriesStrings.muted, 'Not important');
  });
}
