import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/chats/common/link_preview.dart';
import 'package:general/src/features/chats/common/link_preview_draft.dart';
import 'package:general/src/features/chats/data/engine/chat_repository.dart';
import 'package:general/src/features/chats/data/engine/outbox_worker.dart';
import 'package:general/src/features/chats/data/engine/realtime_message_mapper.dart';
import 'package:general/src/features/chats/data/engine/sync_engine.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:general/src/features/messages/data/mappers/drift_message_mapper.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

import 'support/fake_realtime_http.dart';

const _card = {
  'url': 'https://news.example.com/story',
  'title': 'Big story',
  'description': 'What happened',
  'image': 'chat/link-previews/ab/abc.jpg',
  'domain': 'news.example.com',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the card from the server', () {
    test('reads the wire shape and keeps only what is shown', () {
      final card = LinkPreview.fromWire({..._card, 'secret': 'x'})!;

      expect(card.title, 'Big story');
      expect(card.domain, 'news.example.com');
      expect(card.image, 'chat/link-previews/ab/abc.jpg');
      expect(card.toJson().keys, ['url', 'title', 'description', 'image', 'domain']);
    });

    test('a card with no title, no web address or another scheme is not a card', () {
      expect(LinkPreview.fromWire({..._card, 'title': ''}), isNull);
      expect(LinkPreview.fromWire({..._card, 'title': null}), isNull);
      expect(LinkPreview.fromWire({..._card, 'url': ''}), isNull);
      for (final bad in ['javascript:alert(1)', 'file:///etc/passwd', 'ftp://x.example.com/', 'data:text/html,hi', '//x.example.com']) {
        expect(LinkPreview.fromWire({..._card, 'url': bad}), isNull, reason: bad);
      }
      expect(LinkPreview.fromWire(null), isNull);
      expect(LinkPreview.fromWire('not json'), isNull);
      expect(LinkPreview.fromWire(const []), isNull);
    });

    test('a card with no picture or no description is still a card', () {
      final card = LinkPreview.fromWire({'url': 'https://a.example.com/', 'title': 'T'})!;

      expect(card.image, isNull);
      expect(card.description, '');
      expect(card.domain, '');
    });

    test('is kept as one JSON string and read back the same', () {
      final encoded = LinkPreview.encode(_card)!;

      expect(LinkPreview.fromWire(encoded), LinkPreview.fromWire(_card));
      expect(jsonDecode(encoded), isA<Map>());
      expect(LinkPreview.encode(null), isNull);
      expect(LinkPreview.encode({'title': 'no url'}), isNull);
    });
  });

  group('the draft above the write box', () {
    late TextEditingController text;
    late List<String> asked;
    late Map<String, LinkPreview?> answers;
    late LinkPreviewDraft draft;
    const wait = Duration(milliseconds: 600);

    LinkPreview cardOf(String url) => LinkPreview(url: url, title: 'Title of $url', domain: 'd.example.com');

    setUp(() {
      text = TextEditingController();
      asked = [];
      answers = {};
      draft = LinkPreviewDraft(
        wait: wait,
        fetch: (url) async {
          asked.add(url);
          if (!answers.containsKey(url)) answers[url] = cardOf(url);
          return answers[url];
        },
        skip: (url) => url.contains('invite.example.com'),
      )..bind(text);
    });

    tearDown(() {
      draft.dispose();
      text.dispose();
    });

    testWidgets('waits until typing pauses, asks once for the first link and shows its card', (tester) async {
      text.text = 'look at https://a.exa';
      await tester.pump(const Duration(milliseconds: 300));
      text.text = 'look at https://a.example.com/x';
      await tester.pump(const Duration(milliseconds: 500));
      expect(asked, isEmpty, reason: 'a link still being typed is not asked for: the wait starts again with every change of the link');
      expect(draft.preview, isNull);
      text.text = 'look at https://a.example.com/x now';

      await tester.pump(wait);
      await tester.pump();

      expect(asked, ['https://a.example.com/x']);
      expect(draft.preview!.url, 'https://a.example.com/x');
    });

    testWidgets('a text with no link shows nothing and asks nothing', (tester) async {
      text.text = 'hello there, example.com is not a link here';
      await tester.pump(wait * 2);

      expect(asked, isEmpty);
      expect(draft.preview, isNull);
    });

    testWidgets('www. is a link and is asked with https', (tester) async {
      text.text = 'www.example.com/page';
      await tester.pump(wait);
      await tester.pump();

      expect(asked, ['https://www.example.com/page']);
    });

    testWidgets('the X removes the card and it does not come back while the same link is in the text', (tester) async {
      text.text = 'https://a.example.com/x';
      await tester.pump(wait);
      await tester.pump();
      expect(draft.preview, isNotNull);

      draft.dismiss();
      expect(draft.preview, isNull);
      text.text = 'https://a.example.com/x and more words';
      await tester.pump(wait * 2);

      expect(draft.preview, isNull);
      expect(asked, ['https://a.example.com/x'], reason: 'it was asked once and never again for the removed link');
      final choice = draft.take();
      expect(choice.declined, isTrue, reason: 'the send tells the server to write no card');
      expect(choice.preview, isNull);
    });

    testWidgets('a different link after the X starts over; removing the link and typing the first again asks again', (tester) async {
      text.text = 'https://a.example.com/x';
      await tester.pump(wait);
      await tester.pump();
      draft.dismiss();

      text.text = 'https://b.example.com/y';
      await tester.pump(wait);
      await tester.pump();
      expect(draft.preview!.url, 'https://b.example.com/y');

      text.text = '';
      await tester.pump();
      text.text = 'https://a.example.com/x';
      await tester.pump(wait);
      await tester.pump();
      expect(draft.preview!.url, 'https://a.example.com/x', reason: 'the removal belonged to the earlier typing');
    });

    testWidgets('the send takes the card that was showing and leaves the composer clean', (tester) async {
      text.text = 'https://a.example.com/x';
      await tester.pump(wait);
      await tester.pump();

      final choice = draft.take();

      expect(choice.preview!.url, 'https://a.example.com/x');
      expect(choice.declined, isFalse);
      expect(draft.preview, isNull);
      text.clear();
      await tester.pump(wait * 2);
      expect(draft.take().preview, isNull);
      expect(draft.take().declined, isFalse);
    });

    testWidgets('a send before the card arrived is not blocked and takes nothing', (tester) async {
      text.text = 'https://a.example.com/x';
      await tester.pump(const Duration(milliseconds: 100));

      final choice = draft.take();
      await tester.pump(wait * 2);

      expect(choice.preview, isNull);
      expect(choice.declined, isFalse);
      expect(draft.preview, isNull, reason: 'the answer that came after the send is not shown for a message that is gone');
    });

    testWidgets('a link with no data, a failed request and a thrown error all show nothing', (tester) async {
      answers['https://nodata.example.com/'] = null;
      text.text = 'https://nodata.example.com/';
      await tester.pump(wait);
      await tester.pump();
      expect(draft.preview, isNull);

      final failing = LinkPreviewDraft(wait: wait, fetch: (_) async => throw const SocketException('offline'))..bind(text);
      addTearDown(failing.dispose);
      text.text = 'https://c.example.com/';
      await tester.pump(wait);
      await tester.pump();

      expect(failing.preview, isNull);
      expect(failing.take().declined, isFalse);
    });

    testWidgets('a link that has a card of its own (an invitation) is left alone', (tester) async {
      text.text = 'https://invite.example.com/join/abc';
      await tester.pump(wait * 2);

      expect(asked, isEmpty);
      expect(draft.preview, isNull);
    });

    testWidgets('an older answer never replaces the card of the newer link', (tester) async {
      final slow = Completer<LinkPreview?>();
      final both = LinkPreviewDraft(
        wait: wait,
        fetch: (url) => url.contains('slow') ? slow.future : Future.value(cardOf(url)),
      )..bind(text);
      addTearDown(both.dispose);

      text.text = 'https://slow.example.com/';
      await tester.pump(wait);
      text.text = 'https://fast.example.com/';
      await tester.pump(wait);
      await tester.pump();
      expect(both.preview!.url, 'https://fast.example.com/');

      slow.complete(cardOf('https://slow.example.com/'));
      await tester.pump();

      expect(both.preview!.url, 'https://fast.example.com/');
    });
  });

  group('the card in the chat database', () {
    late AppDatabase db;
    late FakeRealtimeHttp http;
    const me = 100;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      http = FakeRealtimeHttp();
    });

    tearDown(() async => db.close());

    ChatRepository makeRepo() => ChatRepository(
          roomsDao: db.roomsDao,
          messagesDao: db.messagesDao,
          outboxDao: db.outboxDao,
          mediaUploadsDao: db.mediaUploadsDao,
          syncEngine: SyncEngine(
            http: http,
            messagesDao: db.messagesDao,
            roomsDao: db.roomsDao,
            syncStateDao: db.syncStateDao,
            sinceSeqUrl: (roomId, sinceSeq) => '/rooms/$roomId/messages?since_seq=$sinceSeq',
          ),
          currentUserId: () => me,
        );

    OutboxWorker makeWorker() => OutboxWorker(
          http: http,
          outboxDao: db.outboxDao,
          messagesDao: db.messagesDao,
          mediaUploadsDao: db.mediaUploadsDao,
          sendMessagePath: '/Chat-Message',
          clock: () => 1000000,
        );

    Future<int> room() => db.roomsDao.insertRoom(RoomsCompanion.insert(type: RoomType.dm, serverRoomId: const Value(1)));

    Response<dynamic> answer(Map<String, dynamic> message) => Response<dynamic>(
          requestOptions: RequestOptions(path: '/Chat-Message'),
          statusCode: 200,
          data: {'message': message},
        );

    test('a message of mine shows the card the composer showed while it waits, and the request says nothing about declining', () async {
      final localId = await room();
      final sent = await makeRepo().send(roomLocalId: localId, peerUserId: 7, body: 'https://news.example.com/story', linkPreview: LinkPreview.fromWire(_card));

      final row = (await db.messagesDao.findByClientKey(sent.clientKey))!;
      expect(LinkPreview.fromWire(row.linkPreviewJson)!.title, 'Big story');
      final payload = jsonDecode((await db.outboxDao.findByClientKey(sent.clientKey))!.payloadJson) as Map<String, dynamic>;
      expect(payload.containsKey('no_link_preview'), isFalse);
      expect(payload.containsKey('link_preview'), isFalse, reason: 'the app never sends a card, the server writes its own');
    });

    test('removing the card sends no_link_preview and keeps no card on the row, in a private chat and in a group', () async {
      final localId = await room();
      final dm = await makeRepo().send(roomLocalId: localId, peerUserId: 7, body: 'https://news.example.com/story', linkPreview: LinkPreview.fromWire(_card), noLinkPreview: true);
      final group = await makeRepo().sendGroup(roomLocalId: localId, serverGroupId: 3, sendPath: '/groups/3/messages', body: 'https://news.example.com/story', noLinkPreview: true);

      for (final key in [dm.clientKey, group.clientKey]) {
        expect((await db.messagesDao.findByClientKey(key))!.linkPreviewJson, isNull);
        final payload = jsonDecode((await db.outboxDao.findByClientKey(key))!.payloadJson) as Map<String, dynamic>;
        expect(payload['no_link_preview'], true);
      }
    });

    test('a group message carries the card too', () async {
      final localId = await room();
      final sent = await makeRepo().sendGroup(roomLocalId: localId, serverGroupId: 3, sendPath: '/groups/3/messages', body: 'x https://news.example.com/story', linkPreview: LinkPreview.fromWire(_card));

      expect(LinkPreview.fromWire((await db.messagesDao.findByClientKey(sent.clientKey))!.linkPreviewJson)!.domain, 'news.example.com');
    });

    test('the answer of the server decides: its card replaces the composer one, and no card yet keeps it for the event that follows', () async {
      final localId = await room();
      final repo = makeRepo();
      final withCard = await repo.send(roomLocalId: localId, peerUserId: 7, body: 'https://a.example.com/', linkPreview: LinkPreview.fromWire(_card));
      final noCard = await repo.send(roomLocalId: localId, peerUserId: 7, body: 'https://b.example.com/', linkPreview: LinkPreview.fromWire(_card));
      var n = 0;
      http.onPost = (path, data, headers) async {
        n++;
        return answer(n == 1
            ? {'id': 11, 'server_seq': 1, 'link_preview': {..._card, 'title': 'The server title'}}
            : {'id': 12, 'server_seq': 2, 'link_preview': null});
      };

      await makeWorker().drainOnce();

      expect(LinkPreview.fromWire((await db.messagesDao.findByClientKey(withCard.clientKey))!.linkPreviewJson)!.title, 'The server title');
      expect(LinkPreview.fromWire((await db.messagesDao.findByClientKey(noCard.clientKey))!.linkPreviewJson), isNotNull, reason: 'a null answer is not final: the server may still be fetching');
    });

    test('an older server that does not know cards leaves the card of the composer', () async {
      final localId = await room();
      final sent = await makeRepo().send(roomLocalId: localId, peerUserId: 7, body: 'https://a.example.com/', linkPreview: LinkPreview.fromWire(_card));
      http.onPost = (path, data, headers) async => answer({'id': 11, 'server_seq': 1});

      await makeWorker().drainOnce();

      expect(LinkPreview.fromWire((await db.messagesDao.findByClientKey(sent.clientKey))!.linkPreviewJson), isNotNull);
    });

    test('what the realtime and the history carry is kept and shown the same on the other side', () async {
      final localId = await room();
      final companion = const RealtimeMessageMapper().toCompanion(
        {'id': 50, 'client_key': 'k-in', 'sender_id': 7, 'type': 'text', 'message': 'https://news.example.com/story', 'link_preview': _card, 'server_seq': 1, 'created_at': '2026-11-03T10:00:00Z'},
        roomLocalId: localId,
        myUserId: me,
      )!;
      await db.messagesDao.insertPending(companion);

      final row = (await db.messagesDao.findByClientKey('k-in'))!;
      final entity = DriftMessageMapper.toEntity(row, currentUserId: me);

      expect(entity.linkPreview!.title, 'Big story');
      expect(entity.linkPreview!.image, 'chat/link-previews/ab/abc.jpg');
    });

    test('a message with no card, or with a card that is not a card, has none', () async {
      final localId = await room();
      for (final (key, value) in [('k-none', null), ('k-bad', {'url': 'javascript:alert(1)', 'title': 'x'}), ('k-str', 'garbage')]) {
        await db.messagesDao.insertPending(const RealtimeMessageMapper().toCompanion(
          {'id': key.hashCode.abs() % 1000 + 1, 'client_key': key, 'sender_id': 7, 'type': 'text', 'message': 'hi', 'link_preview': value, 'server_seq': 1, 'created_at': '2026-11-03T10:00:00Z'},
          roomLocalId: localId,
          myUserId: me,
        )!);
        final row = (await db.messagesDao.findByClientKey(key))!;
        expect(DriftMessageMapper.toEntity(row, currentUserId: me).linkPreview, isNull, reason: key);
      }
    });
  });

  group('schema 14 -> 15 upgrade (messages.link_preview_json)', () {
    test('a v14 database learns the column and loses nothing', () async {
      final dir = Directory.systemTemp.createTempSync('chat_v14_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/chat.sqlite');
      final fresh = AppDatabase.forTesting(NativeDatabase(file));
      await fresh.customSelect('SELECT 1').get();
      await fresh.close();
      final raw = sqlite.sqlite3.open(file.path);
      raw.execute('ALTER TABLE messages DROP COLUMN link_preview_json');
      raw.execute("INSERT INTO rooms (local_id, server_room_id, type, title, member_count, updated_at) VALUES (1, 11, 2, 'News', 0, 1234)");
      raw.execute('PRAGMA user_version = 14');
      raw.dispose();

      final upgraded = AppDatabase.forTesting(NativeDatabase(file));
      addTearDown(() async => upgraded.close());

      final columns = (await upgraded.customSelect('PRAGMA table_info(messages)').get()).map((r) => r.read<String>('name')).toSet();
      expect(columns, contains('link_preview_json'));
      expect((await upgraded.roomsDao.findByLocalId(1))!.title, 'News');
    });
  });
}
