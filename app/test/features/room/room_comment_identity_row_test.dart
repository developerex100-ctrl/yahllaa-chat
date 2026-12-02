// The VIP mark and the level pictures of a comment are what the features that own them READ for the sender (identityDataSources, one batch),
// drawn by the identity row each in the shape of its picture; what the comment itself carries (plate, level keys) is not used. The row is dense
// (20 high), has no ID and no flag.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/widgets/identity/identity_directory.dart';
import 'package:general/src/core/widgets/identity/identity_mark_box.dart';
import 'package:general/src/core/widgets/identity/identity_row.dart';
import 'package:general/src/core/widgets/identity/identity_slots.dart';
import 'package:general/src/features/room/presentation/component/messages/messages_view.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart';

UTDChatMessage _msg(Map<String, Object?> extra) => UTDChatMessage(
      senderUserId: '9',
      senderIdentity: '9',
      senderName: 'Nour',
      text: 'hello room',
      timestamp: DateTime(2026, 11, 16),
      messageID: 'm-9',
      userData: {'type': 'message', 'img': '', 'c': '', 'buId': '-1', 'id': 9, ...extra},
    );

IdentitySubject? _seen;
IdentityMarkStyle? _seenStyle;
final List<List<String>> _asked = [];

Future<void> _pump(WidgetTester tester, UTDChatMessage m) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ScreenUtilInit(
    designSize: const Size(390, 844),
    builder: (_, __) => MaterialApp(home: Scaffold(body: MessagesView(message: m))),
  ));
  await tester.pump();
}

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('comment_identity').path));
  setUp(() {
    _seen = null;
    _seenStyle = null;
    _asked.clear();
    IdentityDirectory.instance.reset();
    IdentityDirectory.window = const Duration(milliseconds: 10);
    // the owners of the marks, registered the way a feature registers them: a data source (the batched read) and a mark entry that draws from it
    identityDataSources.register(IdentityDataSource(
      id: 'vip',
      order: 0,
      load: (ids) async {
        _asked.add(ids);
        return {for (final i in ids) if (i == '9') i: <String, Object?>{'vip_img': 'p.png'}};
      },
    ));
    identityDataSources.register(IdentityDataSource(
      id: 'levels',
      order: 1,
      load: (ids) async => {for (final i in ids) if (i == '9') i: <String, Object?>{'sender_level_img': 'l.png'}},
    ));
    identityMarks.register(IdentityMarkEntry(
      id: 'vip',
      order: 0,
      builder: (context, subject, style) {
        _seen = subject;
        _seenStyle = style;
        if (subject.loaded['vip'] == null) return null;
        // a wide badge (4:1) and a tall level picture (1:1.4): each box has its own shape
        return [IdentityMarkBox(key: const ValueKey('vip_mark'), height: style.height, aspect: 4, child: const SizedBox(width: 10, height: 10))];
      },
    ));
    identityMarks.register(IdentityMarkEntry(
      id: 'levels',
      order: 10,
      builder: (context, subject, style) => subject.loaded['levels'] == null
          ? null
          : [IdentityMarkBox(key: const ValueKey('level_mark'), height: style.height, aspect: 1 / 1.4, child: const SizedBox(width: 10, height: 10))],
    ));
    Places.register(
      'user.flag',
      PlaceEntry(id: 'test_flag', data: {'builder': (BuildContext c, Map<String, Object?> a) => const SizedBox(key: ValueKey('flag_drawn'), width: 10, height: 10)}),
    );
  });
  tearDown(() {
    identityMarks.clear();
    identityDataSources.clear();
    Places.clear();
    IdentityDirectory.instance.reset();
  });

  Future<void> settle(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
  }

  testWidgets('the marks of a comment come from what the owners read (one batch), each in its own shape', (tester) async {
    await _pump(tester, _msg({}));
    expect(find.byKey(const ValueKey('vip_mark')), findsNothing, reason: 'nothing before the batch lands');
    await settle(tester);

    expect(find.byType(IdentityRow), findsOneWidget);
    expect(_asked.length, 1);
    expect(_asked.single, ['9']);
    final vip = tester.getSize(find.byKey(const ValueKey('vip_mark')));
    final level = tester.getSize(find.byKey(const ValueKey('level_mark')));
    expect(vip.width / vip.height, closeTo(4, 0.05), reason: 'the badge keeps its shape, not a fixed 35 x 16');
    expect(level.width / level.height, closeTo(1 / 1.4, 0.05), reason: 'the level keeps its shape, not a fixed 35 x 25');
  });

  testWidgets('what the comment carries (plate, level pictures) draws nothing: only the read does', (tester) async {
    identityDataSources.clear();
    await _pump(tester, _msg({'plate': 'x.png', 'sender_level_img': 'a.png', 'receiver_level_img': 'b.png'}));
    await settle(tester);

    expect(find.byKey(const ValueKey('vip_mark')), findsNothing);
    expect(find.byKey(const ValueKey('level_mark')), findsNothing);
    expect(_seen!.extras.object('vip'), isNull);
    expect(_seen!.extras.object('level'), isNull);
  });

  testWidgets('a comment of a sender with no id asks for nothing and draws no mark', (tester) async {
    await _pump(tester, _msg({'id': null}));
    await settle(tester);

    expect(_asked, isEmpty);
    expect(find.byKey(const ValueKey('vip_mark')), findsNothing);
    expect(find.byKey(const ValueKey('level_mark')), findsNothing);
  });

  testWidgets('the comment row is dense (20 high at most) and the flag is hidden', (tester) async {
    await _pump(tester, _msg({'country_iso': 'EG', 'flag': 'x'}));
    await settle(tester);

    expect(_seen!.flagHidden, isTrue);
    expect(_seenStyle!.dense, isTrue);
    expect(find.byKey(const ValueKey('flag_drawn')), findsNothing);
    final row = tester.getSize(find.byType(IdentityRow));
    expect(row.height, lessThanOrEqualTo(20));
    expect(row.height, greaterThan(0));
  });
}
