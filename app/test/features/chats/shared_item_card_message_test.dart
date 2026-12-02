// A reel shared into a one-to-one chat arrives as a photo whose words are the share wire: it is drawn as the feature's card, not as the photo and the raw text.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/chats/common/message_state.dart';
import 'package:general/src/features/chats/common/messages_parameter.dart';
import 'package:general/src/features/messages/domain/entities/messages_entity.dart';
import 'package:general/src/features/messages/presentation/messages/blocs/toggle_app_bar/toggle_app_bar_bloc.dart';
import 'package:general/src/features/messages/presentation/messages/view/messages_page.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;

const _params = MessagesParameter(name: 'Peer', image: '', userId: '7', hasColorName: false);

MessagesEntity _entity({String type = 'img', String? words = 'share_reel:k:desc\n:3:Reel', String? cover = 'x.jpg'}) => MessagesEntity(
      id: 1,
      clientKey: 'k1',
      userId: 7,
      type: type,
      message: words,
      createdAt: DateTime.now().toUtc().toIso8601String(),
      messageState: MessageState.sent,
      albums: cover == null ? null : AlbumsEntity(isLocal: false, file: cover),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('en'));

  late List<String> opened;
  late List<String?> covers;

  setUp(() {
    opened = [];
    covers = [];
    Places.clear();
    Places.register(
      'chat.shared_item',
      PlaceEntry(id: 'Reel', feature: 'reel', data: {
        'prefix': 'share_reel:',
        'label': () => 'Reels',
        'open': (BuildContext context, String id) async => opened.add(id),
        'card': (String title, String? cover, VoidCallback? onTap) {
          covers.add(cover);
          return GestureDetector(key: const ValueKey('test_reel_card'), onTap: onTap, child: Text('CARD $title'));
        },
      }),
    );
  });
  tearDown(() async {
    Places.clear();
    if (di.isRegistered<ToggleAppBarBloc>()) await di.unregister<ToggleAppBarBloc>();
  });

  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: child)),
    ));
    await tester.pump();
  }

  testWidgets('a photo whose words are a reel share is the reel card, and its tap opens the reel by id', (tester) async {
    final card = SharedItemCardMessage.of(_entity(), _params);
    expect(card, isNotNull);
    await pump(tester, card!);
    expect(find.text('CARD desc'), findsOneWidget);
    expect(find.textContaining('share_reel'), findsNothing);
    expect(covers, ['x.jpg']);
    await tester.tap(find.byKey(const ValueKey('test_reel_card')));
    expect(opened, ['3']);
  });

  Future<void> pumpBody(WidgetTester tester, MessagesEntity entity) async {
    MyDataModel.fromJson(const {'id': 1});
    di.registerSingleton<ToggleAppBarBloc>(ToggleAppBarBloc());
    await pump(tester, CardMessageBody(entity: entity, params: _params, isLastMessage: true));
  }

  testWidgets('the one-to-one bubble draws the card, not the photo and the raw words, for a photo whose words are a reel share', (tester) async {
    await pumpBody(tester, _entity());
    expect(find.byKey(const ValueKey('test_reel_card')), findsOneWidget);
    expect(find.text('CARD desc'), findsOneWidget);
    expect(find.byType(MessageImageAndTextWidget), findsNothing);
    expect(find.textContaining('share_reel', findRichText: true), findsNothing);
  });

  testWidgets('a kind registered without a card draws the plain words, no crash', (tester) async {
    Places.clear();
    Places.register(
      'chat.shared_item',
      PlaceEntry(id: 'Reel', feature: 'reel', data: {
        'prefix': 'share_reel:',
        'label': () => 'Reels',
        'open': (BuildContext context, String id) async => opened.add(id),
      }),
    );
    expect(SharedItemCardMessage.of(_entity(), _params), isNull);
    await pumpBody(tester, _entity(type: 'text', cover: null));
    expect(find.byKey(const ValueKey('test_reel_card')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the card is chosen by the kind at the end of the wire', (tester) async {
    Places.register(
      'chat.shared_item',
      PlaceEntry(id: 'Moment', feature: 'moment', data: {
        'prefix': 'share_moment:',
        'label': () => 'Moments',
        'open': (BuildContext context, String id) async => opened.add('moment $id'),
        'card': (String title, String? cover, VoidCallback? onTap) =>
            GestureDetector(key: const ValueKey('test_moment_card'), onTap: onTap, child: Text('MOMENT $title')),
      }),
    );
    await pumpBody(tester, _entity(words: 'share_moment:k:clip\n:9:Moment'));
    expect(find.text('MOMENT clip'), findsOneWidget);
    expect(find.byKey(const ValueKey('test_reel_card')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('test_moment_card')));
    expect(opened, ['moment 9']);
  });

  test('an old message (plain text, no cover) is covered by the same card', () {
    expect(SharedItemCardMessage.of(_entity(type: 'text', cover: null), _params), isNotNull);
  });

  test('ordinary words, or a kind no installed feature draws, stay as they are', () {
    expect(SharedItemCardMessage.of(_entity(words: 'hello'), _params), isNull);
    Places.clear();
    expect(SharedItemCardMessage.of(_entity(), _params), isNull);
  });

  test('the one-to-one bubble asks for the shared item card before drawing a photo', () {
    final src = File('lib/src/features/messages/presentation/messages/view/components/messages/card_message_body.dart').readAsStringSync();
    final bubble = src.substring(src.indexOf('Widget _bubble()'));
    expect(bubble.indexOf('SharedItemCardMessage.of(entity, params)'), inInclusiveRange(0, 80));
  });
}
