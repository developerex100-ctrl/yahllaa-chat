// Not a regression test: a SCREENSHOT TOOL for the three things the owner saw on his phone (a link card with its picture, a channel
// invitation inside a conversation, the reply bar on a status). Does nothing unless OWNER_SHOTS names a folder; CHAT_I18N_ROOT gives the real Arabic.

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/cache/image_cache_manager.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/core/theme/app_theme_mode.dart';
import 'package:general/src/features/channels/channels_chat_slots.dart';
import 'package:general/src/features/channels/domain/entities/channel_entity.dart';
import 'package:general/src/features/channels/domain/repository/channels_repository.dart';
import 'package:general/src/features/chat_stories/data/stories_api.dart';
import 'package:general/src/features/chat_stories/data/story_models.dart';
import 'package:general/src/features/chat_stories/presentation/stories_cubit.dart';
import 'package:general/src/features/chat_stories/presentation/story_viewer_screen.dart';
import 'package:general/src/features/chats/api.dart';
import 'package:general/src/features/chats/data/local/app_database.dart';
import 'package:general/src/features/chats/data/local/tables/chat_tables.dart';
import 'package:general/src/features/messages/presentation/messages/view/messages_page.dart';

import '../../support/shot_arabic.dart';

const _link = 'https://appgo-test.utdsoftware.com/deeplink?data=channel_5_Ab12Cd';
const _wrongCard = '{"url":"$_link","title":"App Go - Download App","description":"","domain":"appgo-test.utdsoftware.com"}';
const _youtubeCard =
    '{"url":"https://youtu.be/-M0I899DRAs?si=WfbjvUojRjo0hrBa","title":"الدحيح | كيف تعاقب أمريكا العالم؟","description":"AJ+ كبريت","image":"chat/link-previews/d3/d3e8b7686634d731a2a10f33c8007457f6af34f9.jpg","domain":"youtu.be"}';

class _Repo extends Fake implements ChannelsRepository {
  @override
  ResultFuture<BaseResponse<ChannelEntity>> fetchChannelDetail(int channelId, {String? token}) async => Right(BaseResponse<ChannelEntity>(
        success: true,
        message: 'ok',
        data: ChannelEntity(id: 5, chatRoomId: 50, name: 'أخبار اليوم', ownerName: 'دينا', membersCount: 40, isMember: false),
      ));
}

class _Api implements StoriesApi {
  @override
  Future<List<StoryItem>> storiesOf(int userId) async => [
        StoryItem.fromJson({
          'id': 1,
          'user_id': 7,
          'type': 'text',
          'text': 'حالة من load2 — S4 — 11:30:36',
          'media_url': null,
          'background': 'primary',
          'created_at': '2026-11-02T10:00:00Z',
          'expires_at': '2099-11-03T10:00:00Z',
          'seen': false,
          'mine': false,
        }),
      ];

  @override
  Future<void> markViewed(int id) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

Message _message(String body, String card) => Message(
      localId: 1,
      clientKey: 'k1',
      serverMessageId: 100,
      roomId: 8,
      serverSeq: 5,
      senderId: 77,
      kind: MessageKind.user,
      type: MessageContentType.text,
      body: body,
      linkPreviewJson: card,
      createdAtClient: DateTime.now().millisecondsSinceEpoch,
      state: MessageState.sent,
      deleteState: MessageDeleteState.none,
      forwarded: false,
    );

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  await l.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final out = Platform.environment['OWNER_SHOTS'];
  final picture = Platform.environment['OWNER_SHOTS_PICTURE'];
  final enabled = out != null && out.isNotEmpty;
  late Directory tmp;

  setUpAll(() async {
    if (!enabled) return;
    await _font('AppFont', 'C:/Windows/Fonts/arial.ttf');
    await _font('Roboto', 'C:/Windows/Fonts/arial.ttf');
    await _font('MaterialIcons', 'E:/DevTools/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
    Directory(out!).createSync(recursive: true);
    tmp = Directory.systemTemp.createTempSync('hana_owner_shots');
    final docs = Directory('${tmp.path}/docs')..createSync();
    Hive.init('${tmp.path}/hive');
    await Hive.openBox(KeysManager.USER_BOX);
    EndPoints.androidPath = docs.path;
    EndPoints.iosPath = docs.path;
    EndPoints.setStorageBaseUrl('https://cdn.invalid/storage/');
    MyDataModel.fromJson({'id': 77});
    if (shotArabicRoot != null) await useRealArabic(shotArabicRoot!);
    if (picture != null && File(picture).existsSync()) {
      final cache = AssetCacheManager();
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await cache.keepLocalFile('https://cdn.invalid/storage/chat/link-previews/d3/d3e8b7686634d731a2a10f33c8007457f6af34f9.jpg', File(picture));
    }
  });

  tearDownAll(() async {
    if (!enabled) return;
    await Hive.close();
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {}
  });

  tearDown(() {
    AppThemeMode.setForTest(null);
  });

  Future<void> shoot(WidgetTester tester, String name, ThemeChoice look, Widget body, {bool fullScreen = false}) async {
    AppThemeMode.setForTest(look);
    tester.view.physicalSize = fullScreen ? const Size(390, 780) : const Size(390, 520);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'AppFont', brightness: look == ThemeChoice.dark ? Brightness.dark : Brightness.light),
          builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
          home: Scaffold(backgroundColor: AppRole.surface, body: body),
        ),
      ),
    ));
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pump(const Duration(milliseconds: 150));
    }
    await tester.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await boundary.toImage(pixelRatio: 2);
      final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
      File('$out/$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
    });
    await tester.pumpWidget(const SizedBox());
  }

  Widget bubble(String body, String card) => Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.only(top: 24),
          child: ConversationMessageBubble(
            message: _message(body, card),
            isMe: true,
            showSender: false,
            senderName: 'ليلى',
            senderAvatar: '',
            memberName: (_) => 'ليلى',
            showReadReceipt: false,
            readByText: null,
            onRetry: () {},
            replyLabel: 'Reply',
            deleteLabel: 'Delete',
          ),
        ),
      );

  for (final look in [ThemeChoice.light, ThemeChoice.dark]) {
    final tag = look == ThemeChoice.dark ? 'dark' : 'light';

    testWidgets('link card with its picture, $tag', (tester) async {
      if (!enabled) return;
      await shoot(tester, 'link_card_picture_ar_$tag', look, bubble('https://youtu.be/-M0I899DRAs?si=WfbjvUojRjo0hrBa', _youtubeCard));
    });

    testWidgets('channel invitation in a group, $tag', (tester) async {
      if (!enabled) return;
      await di.reset();
      di.registerSingleton<ChannelsRepository>(_Repo());
      Places.clear();
      chatLinkSlot.clear();
      registerChannelsChatSlots();
      await shoot(tester, 'channel_invite_in_group_ar_$tag', look, bubble('دعوة لمتابعة القناة\n$_link', _wrongCard));
      chatLinkSlot.clear();
      await di.reset();
    });

    testWidgets('reply bar on a status, $tag', (tester) async {
      if (!enabled) return;
      final cubit = StoriesCubit(_Api());
      await shoot(
        tester,
        'status_reply_bar_ar_$tag',
        look,
        StoryViewerScreen(
          args: StoryViewerArgs(
            groups: [
              StoryGroup.fromJson({
                'user': {'id': 7, 'uid': 'u7', 'name': 'تجربة 2', 'avatar': null},
                'unseen': 1,
                'count': 1,
                'muted': false,
                'latest': {
                  'id': 1, 'user_id': 7, 'type': 'text', 'text': 'x', 'media_url': null, 'background': 'primary',
                  'created_at': '2026-11-02T10:00:00Z', 'expires_at': '2099-11-03T10:00:00Z', 'seen': false, 'mine': false,
                },
              }),
            ],
            index: 0,
          ),
          api: _Api(),
          cubit: cubit,
          imageLoader: (_, __) async {},
        ),
        fullScreen: true,
      );
      await cubit.close();
    });
  }
}
