import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The chat, its groups, channels and status know no voice room (owner 2026-11-06): no kind, feature id, share prefix or sentence of the
/// rooms feature, in the code or in the tests. "room" as a conversation (`RoomsDao`, `chat_room_id`, `/sync/rooms`) is the chat's own word.
void main() {
  test('no file of the chat features names a voice room', () {
    final words = RegExp(
      r"voice_rooms|VoiceRooms?\b|voice[ _-]?room|share_room|features/room/|now_room_uid|room_boom|room_target|room_level|inviteRoom|enter my room|غرفتي|غرفة صوتية",
      caseSensitive: false,
    );
    final here = 'chats_know_no_voice_room_test.dart';
    final hits = <String>[];
    for (final root in const [
      'lib/src/features/chats', 'lib/src/features/messages', 'lib/src/features/groups', 'lib/src/features/channels', 'lib/src/features/chat_stories',
      'test/features/chats', 'test/features/messages', 'test/features/groups', 'test/features/channels', 'test/features/chat_stories',
    ]) {
      final dir = Directory(root);
      if (!dir.existsSync()) continue;
      for (final f in dir.listSync(recursive: true).whereType<File>()) {
        final path = f.path.replaceAll(Platform.pathSeparator, '/');
        if (!path.endsWith('.dart') || path.endsWith(here) || path.endsWith('.g.dart')) continue;
        final lines = f.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final m = words.firstMatch(lines[i]);
          if (m != null) hits.add('$path:${i + 1} [${m.group(0)}]');
        }
      }
    }
    expect(hits, isEmpty, reason: 'the chat names a voice room:\n${hits.join('\n')}');
  });
}
