// A voice note the way WhatsApp plays it: when one ends the voice note right after it starts by itself; the speed chip goes 1x, 1.5x, 2x
// and the choice stays for every conversation; a note from someone else carries his picture with the small microphone, a note of mine
// carries none.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/ui/app_voice_player.dart';
import 'package:general/src/core/utils/cache/keys_manager.dart';
import 'package:general/src/features/chats/common/messages_parameter.dart';
import 'package:general/src/features/chats/common/voice_playback.dart';
import 'package:general/src/features/messages/domain/entities/messages_entity.dart';
import 'package:general/src/features/messages/presentation/messages/view/messages_page.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;

Widget _host(Widget child) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: Center(child: child))),
    );

MessagesEntity _voice(int id, int from, {String file = 'chat/a.m4a', bool local = false}) => MessagesEntity(
      id: id,
      userId: from,
      type: 'voice',
      createdAt: DateTime.now().toUtc().toIso8601String(),
      albums: AlbumsEntity(file: file, isLocal: local, duration: '12'),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('en');
    Hive.init(Directory.systemTemp.createTempSync('voice_chain_hive_').path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  setUp(() async {
    await Hive.box(KeysManager.USER_BOX).clear();
    VoicePlaybackPrefs.reset();
    MyDataModel.fromJson({'id': 7});
  });

  group('the speed', () {
    test('starts at 1x, goes 1 then 1.5 then 2 then back to 1', () {
      expect(VoicePlaybackPrefs.speed.value, 1);
      expect(AppVoicePlayer.nextSpeed(1), 1.5);
      expect(AppVoicePlayer.nextSpeed(1.5), 2);
      expect(AppVoicePlayer.nextSpeed(2), 1);
    });

    test('is kept for every conversation and comes back after the app restarts', () async {
      await VoicePlaybackPrefs.setSpeed(2);
      expect(VoicePlaybackPrefs.speed.value, 2);

      VoicePlaybackPrefs.reset();
      expect(VoicePlaybackPrefs.speed.value, 2);
    });

    test('a speed that is not one of the three is taken as 1x', () async {
      await VoicePlaybackPrefs.setSpeed(1.25);
      expect(VoicePlaybackPrefs.speed.value, 1);
    });
  });

  group('the note that follows', () {
    String same(String? f) => 'https://x/$f';

    test('a voice note right after is the next one; its url is resolved like the player does', () {
      final next = VoiceRef.of(_voice(2, 9), same);
      expect(next?.url, 'https://x/chat/a.m4a');
      expect(next?.isLocal, false);
      expect(next?.seconds, 12);
    });

    test('a local note keeps its path as it is', () {
      expect(VoiceRef.of(_voice(2, 9, file: '/data/a.m4a', local: true), same)?.url, '/data/a.m4a');
    });

    test('anything that is not a voice note is not chained', () {
      expect(VoiceRef.of(null, same), isNull);
      expect(VoiceRef.of(MessagesEntity(id: 3, userId: 9, type: 'text', message: 'hi'), same), isNull);
      expect(VoiceRef.of(MessagesEntity(id: 4, userId: 9, type: 'voice'), same), isNull);
    });

    test('when a note ends, the manager hands over to the one chained after it, and to none when there is none', () {
      final manager = VoicePlayerManager();
      final started = <String>[];
      manager.onAutoplay = (next) => started.add(next.url);
      addTearDown(() => manager.onAutoplay = null);

      manager.chainTo('first', const VoiceRef(url: 'second', isLocal: false));
      manager.playNextAfter('first');
      manager.playNextAfter('second');

      expect(started, ['second']);
    });

    test('a note that was taken off the list no longer hands over', () {
      final manager = VoicePlayerManager();
      final started = <String>[];
      manager.onAutoplay = (next) => started.add(next.url);
      addTearDown(() => manager.onAutoplay = null);

      manager.chainTo('first', const VoiceRef(url: 'second', isLocal: false));
      manager.chainTo('first', null);
      manager.playNextAfter('first');

      expect(started, isEmpty);
    });

    test('the controller the manager builds for a note starts the chained one when it completes', () {
      final manager = VoicePlayerManager();
      final started = <String>[];
      manager.onAutoplay = (next) => started.add(next.url);
      addTearDown(() {
        manager.onAutoplay = null;
        manager.disposeCtrl('https://x/chain-a.m4a');
      });

      final first = manager.voiceCtrl('https://x/chain-a.m4a', false, next: const VoiceRef(url: 'https://x/chain-b.m4a', isLocal: false));
      first.onComplete();

      expect(started, ['https://x/chain-b.m4a']);
    });

    test('a note with nothing chained after it starts nothing when it completes', () {
      final manager = VoicePlayerManager();
      final started = <String>[];
      manager.onAutoplay = (next) => started.add(next.url);
      addTearDown(() {
        manager.onAutoplay = null;
        manager.disposeCtrl('https://x/last.m4a');
      });

      manager.voiceCtrl('https://x/last.m4a', false).onComplete();

      expect(started, isEmpty);
    });
  });

  group('the speed on the player', () {
    test('a player made after 2x was chosen starts at 2x', () async {
      final manager = VoicePlayerManager();
      addTearDown(() => manager.disposeCtrl('https://x/fast.m4a'));
      await VoicePlaybackPrefs.setSpeed(2);

      expect(manager.voiceCtrl('https://x/fast.m4a', false).speed.name, 'x2');
    });

    test('a player made at the default speed starts at 1x', () {
      final manager = VoicePlayerManager();
      addTearDown(() => manager.disposeCtrl('https://x/normal.m4a'));

      expect(manager.voiceCtrl('https://x/normal.m4a', false).speed.name, 'x1');
    });

    test('changing the speed reaches the players that already exist', () {
      final manager = VoicePlayerManager();
      addTearDown(() => manager.disposeCtrl('https://x/live.m4a'));
      final c = manager.voiceCtrl('https://x/live.m4a', false);

      manager.changeSpeed(1.5);

      expect(c.speed.name, 'x1_5');
    });
  });

  group('the bubble', () {
    const params = MessagesParameter(name: 'Peer', image: 'img/peer.png', userId: '9', hasColorName: false);

    testWidgets('a note from someone else has his picture with the microphone and the speed chip', (tester) async {
      await tester.pumpWidget(_host(MessageMediaBody(entity: _voice(1, 9), name: 'Peer', senderAvatar: 'img/peer.png')));
      await tester.pump();

      expect(find.byKey(const ValueKey('voice_avatar')), findsOneWidget);
      expect(find.byKey(const ValueKey('voice_mic')), findsOneWidget);
      expect(find.byKey(const ValueKey('voice_speed')), findsOneWidget);
      expect(find.text('1x'), findsOneWidget);
      expect(params.image, isNotEmpty);
    });

    testWidgets('a note of mine has no picture', (tester) async {
      await tester.pumpWidget(_host(MessageMediaBody(entity: _voice(1, 7), name: 'Peer', senderAvatar: 'img/me.png')));
      await tester.pump();

      expect(find.byKey(const ValueKey('voice_avatar')), findsNothing);
      expect(find.byKey(const ValueKey('voice_speed')), findsOneWidget);
    });

    testWidgets('the chip goes 1x, 1.5x, 2x, and a second note shows the same choice', (tester) async {
      await tester.pumpWidget(_host(Column(mainAxisSize: MainAxisSize.min, children: [
        MessageMediaBody(entity: _voice(1, 9, file: 'chat/a.m4a'), name: 'Peer'),
        MessageMediaBody(entity: _voice(2, 9, file: 'chat/b.m4a'), name: 'Peer'),
      ])));
      await tester.pump();
      expect(find.text('1x'), findsNWidgets(2));

      await tester.tap(find.byKey(const ValueKey('voice_speed')).first);
      await tester.pump();
      expect(find.text('1.5x'), findsNWidgets(2));

      await tester.tap(find.byKey(const ValueKey('voice_speed')).first);
      await tester.pump();
      expect(find.text('2x'), findsNWidgets(2));
      expect(Hive.box(KeysManager.USER_BOX).get('voice_playback_speed'), 2);
    });
  });
}
