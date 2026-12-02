// The paperclip of the group, the channel and the support chat opens the one kit attach panel with named rows; the old option sheets
// and the private chat's floating round buttons are gone.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/channels/channels_strings.dart';
import 'package:general/src/features/channels/domain/entities/channel_entity.dart';
import 'package:general/src/features/channels/presentation/channel_chat/bloc/channel_chat_bloc.dart';
import 'package:general/src/features/channels/presentation/channel_chat/view/widgets/channel_composer.dart';
import 'package:general/src/features/chats/chat_strings.dart';
import 'package:general/src/features/customer_service/customer_service_strings.dart';
import 'package:general/src/features/customer_service/support/widgets/support_composer.dart';
import 'package:general/src/features/chats/common/link_preview_draft.dart';
import 'package:general/src/features/groups/domain/entities/group_entity.dart';
import 'package:general/src/features/groups/groups_strings.dart';
import 'package:general/src/features/groups/presentation/group_chat/bloc/group_chat_bloc.dart';
import 'package:general/src/features/groups/presentation/group_chat/view/widgets/group_composer.dart';
import 'package:general/src/features/messages/presentation/messages/blocs/text_field_bloc/text_field__bloc.dart';

class _ChannelBloc extends Bloc<ChannelChatEvent, ChannelChatState> implements ChannelChatBloc {
  _ChannelBloc() : super(const ChannelChatState(channel: ChannelEntity(id: 1, chatRoomId: 1)));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _GroupBloc extends Bloc<GroupChatEvent, GroupChatState> implements GroupChatBloc {
  _GroupBloc() : super(const GroupChatState(group: GroupEntity(id: 1, chatRoomId: 1)));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pump(WidgetTester tester, Widget bar) {
  tester.view.physicalSize = const Size(375, 812);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  return tester.pumpWidget(ScreenUtilInit(
    designSize: const Size(375, 812),
    builder: (_, __) => MaterialApp(
      home: Scaffold(body: Column(children: [const Spacer(), bar])),
    ),
  ));
}

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('composer_attach')));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await di.reset();
    di.registerSingleton<TextFieldBloc>(TextFieldBloc());
  });

  tearDown(() async {
    await di.reset();
  });

  Finder row(String name) => find.byKey(ValueKey('attach_item_$name'));

  testWidgets('group: the paperclip opens the panel with the gallery, camera and video rows by name', (tester) async {
    await _pump(
      tester,
      GroupComposer(controller: TextEditingController(), linkDraft: LinkPreviewDraft(fetch: (_) async => null), group: const GroupEntity(id: 1, chatRoomId: 1), canPost: true, bloc: _GroupBloc(), onSend: () {}),
    );
    await _open(tester);
    for (final name in ['gallery', 'camera', 'video']) {
      expect(row(name), findsOneWidget, reason: name);
    }
    expect(find.text(GroupsStrings.attachFromGallery), findsOneWidget);
    expect(find.text(GroupsStrings.attachTakePhoto), findsOneWidget);
    expect(find.text(GroupsStrings.attachVideo), findsOneWidget);
    expect(find.text(GroupsStrings.attach), findsNothing, reason: 'the old sheet title is gone');
  });

  testWidgets('channel: the same panel with its own names', (tester) async {
    await _pump(
      tester,
      ChannelComposer(
        controller: TextEditingController(),
        linkDraft: LinkPreviewDraft(fetch: (_) async => null),
        channel: const ChannelEntity(id: 1, chatRoomId: 1, detailLoaded: true),
        canPost: true,
        bloc: _ChannelBloc(),
        onSend: () {},
      ),
    );
    await _open(tester);
    for (final name in ['gallery', 'camera', 'video']) {
      expect(row(name), findsOneWidget, reason: name);
    }
    expect(find.text(ChannelsStrings.attachFromGallery), findsOneWidget);
    expect(find.text(ChannelsStrings.attachTakePhoto), findsOneWidget);
    expect(find.text(ChannelsStrings.attachVideo), findsOneWidget);
  });

  testWidgets('support chat: the panel has the camera and the gallery rows', (tester) async {
    await _pump(tester, SupportComposer(onText: (_) {}, onImage: (File _) {}, onVoice: (File _, int __) {}));
    await _open(tester);
    expect(row('camera'), findsOneWidget);
    expect(row('gallery'), findsOneWidget);
    expect(row('video'), findsNothing);
    expect(find.text(CustomerServiceStrings.chatCamera), findsOneWidget);
    expect(find.text(CustomerServiceStrings.chatGallery), findsOneWidget);
  });

  test('the private chat names its rows with the same words, and its old round buttons are gone', () {
    expect(ChatStrings.attachFromGallery, GroupsStrings.attachFromGallery);
    expect(ChatStrings.attachTakePhoto, GroupsStrings.attachTakePhoto);
    expect(ChatStrings.attachVideo, GroupsStrings.attachVideo);
    const dir = 'lib/src/features/messages/presentation/messages/view';
    final page = File('$dir/messages_page.dart').readAsStringSync();
    expect(page, contains('attachItems: rec.isRecording ? null : _attachItems()'));
    expect(page, isNot(contains('_AttachDialogBody')));
    expect(File('$dir/components/messages/attach_dialog_body.dart').existsSync(), isFalse);
    expect(File('$dir/widgets/select_media_widget.dart').existsSync(), isFalse);
  });
}
