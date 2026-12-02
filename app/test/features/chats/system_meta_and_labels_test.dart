import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/channels/channel_system_label.dart';
import 'package:general/src/features/chats/common/system_meta.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/groups/group_system_label.dart';
import 'package:sqlite3/sqlite3.dart';

String live(int id) => const {1: 'Owner', 2: 'Sara', 3: 'Omar', 4: 'Lina'}[id] ?? '';

void main() {
  test('a promotion line names the person promoted, not the owner who did it', () {
    final meta = ChatSystemMeta.parse('{"user_id":2}');
    final s = ChatSystemSubjects.of('member_promoted', meta, authorId: 1, live: live);
    expect(s.name, 'Sara');
    expect(s.name, isNot('Owner'));
  });

  test('a person who left is still named from the snapshot the server wrote', () {
    final meta = ChatSystemMeta.parse('{"user_id":9,"names":[{"id":9,"name":"Gone"}]}');
    expect(ChatSystemSubjects.of('member_kicked', meta, authorId: 1, live: live).name, 'Gone');
  });

  test('joined / left without meta is about the author', () {
    expect(ChatSystemSubjects.of('member_joined', ChatSystemMeta.empty, authorId: 3, live: live).name, 'Omar');
    expect(ChatSystemSubjects.of('member_kicked', ChatSystemMeta.empty, authorId: 3, live: live).name, '');
  });

  test('a blank name the server wrote is no name, and a padded one is trimmed', () {
    final blank = ChatSystemMeta.parse('{"user_id":9,"names":[{"id":9,"name":"   "}]}');
    expect(blank.names, isEmpty);
    expect(ChatSystemSubjects.of('member_kicked', blank, live: live).name, '');
    expect(ChatSystemMeta.parse('{"names":[{"id":9,"name":"  Gone "}]}').names[9], 'Gone');
  });

  test('garbage meta is empty, never a throw', () {
    expect(ChatSystemMeta.parse('not json').userId, isNull);
    expect(ChatSystemMeta.parse(null).userIds, isEmpty);
  });

  test('members_joined writes 1, 2 and 3+ names and never the raw key', () {
    ChatSystemSubjects sub(String j) => ChatSystemSubjects.of('members_joined', ChatSystemMeta.parse(j), live: live);
    final one = groupSystemLabel('members_joined', names: sub('{"user_ids":[2]}').names);
    final two = groupSystemLabel('members_joined', names: sub('{"user_ids":[2,3]}').names);
    final many = groupSystemLabel('members_joined', names: sub('{"user_ids":[2,3,4]}').names);
    expect(one, contains('Sara'));
    expect(two, allOf(contains('Sara'), contains('Omar')));
    expect(many, allOf(contains('Sara'), contains('Omar'), contains('1')));
    for (final t in [one, two, many]) {
      expect(t, isNot(contains('members_joined')));
    }
    expect(groupSystemLabel('members_joined'), '');
  });

  test('unmuted has a line in groups and channels', () {
    expect(groupSystemLabel('member_unmuted', name: 'Sara'), isNotEmpty);
    expect(channelSystemLabel('member_unmuted', name: 'Sara'), isNotEmpty);
  });

  test('schema 17 -> 18 adds messages.system_meta_json and keeps the rows', () async {
    final dir = Directory.systemTemp.createTempSync('chat_v17_');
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
    raw.dispose();
    final db = AppDatabase.forTesting(NativeDatabase(file));
    addTearDown(() async => db.close());
    final m = (await db.messagesDao.findByServerMessageId(77))!;
    expect([m.body, m.systemMetaJson], ['hello', null]);
  });
}
