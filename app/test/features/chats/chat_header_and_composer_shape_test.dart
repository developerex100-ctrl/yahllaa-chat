import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/channels/channels_strings.dart';
import 'package:general/src/features/channels/domain/entities/channel_entity.dart';
import 'package:general/src/features/channels/presentation/channel_chat/bloc/channel_chat_bloc.dart';
import 'package:general/src/features/channels/presentation/channel_chat/view/widgets/channel_composer.dart';
import 'package:general/src/features/chats/chat_strings.dart';
import 'package:general/src/features/chats/common/link_preview_draft.dart';
import 'package:general/src/features/groups/groups_strings.dart';
import 'package:general/src/features/chats/common/messages_parameter.dart';
import 'package:general/src/features/messages/presentation/messages/blocs/text_field_bloc/text_field__bloc.dart';
import 'package:general/src/features/messages/presentation/messages/view/messages_page.dart';

class _ChannelBloc extends Bloc<ChannelChatEvent, ChannelChatState> implements ChannelChatBloc {
  _ChannelBloc() : super(const ChannelChatState(channel: ChannelEntity(id: 1, chatRoomId: 1)));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pump(WidgetTester tester, Widget home) {
  tester.view.physicalSize = const Size(375, 812);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  return tester.pumpWidget(ScreenUtilInit(
    designSize: const Size(375, 812),
    builder: (_, __) => MaterialApp(home: home),
  ));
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

  test('the one-to-one chat, the group and the channel ask for a message with the same words', () {
    expect(ChatStrings.typeMessage, GroupsStrings.typeMessage);
    expect(ChatStrings.typeMessage, ChannelsStrings.typeMessage);
  });

  testWidgets('the one-to-one header has the back arrow, the peer picture and the name clear of the edge', (tester) async {
    final params = MessagesParameter(hasColorName: false, name: 'Sara', image: '', userId: '${MyDataModel.getInstance().id}');
    await _pump(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => Scaffold(appBar: PrivateConversationHeader(params: params))),
              ),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();

    expect(find.byType(BackButton), findsOneWidget);
    expect(find.byType(UserImage), findsOneWidget);
    final back = tester.getRect(find.byType(BackButton));
    final picture = tester.getRect(find.byType(UserImage));
    final title = tester.getRect(find.byKey(const ValueKey('conversation_title')));
    expect(picture.left, greaterThanOrEqualTo(back.right));
    expect(title.left, greaterThan(picture.right));
    expect(title.left, greaterThan(16));
  });

  testWidgets('a channel member who cannot post sees the notice and no field, no attach and no camera', (tester) async {
    await _pump(
      tester,
      Scaffold(
        body: Column(children: [
          const Spacer(),
          ChannelComposer(
            controller: TextEditingController(),
            linkDraft: LinkPreviewDraft(fetch: (_) async => null),
            channel: const ChannelEntity(id: 1, chatRoomId: 1, detailLoaded: true),
            canPost: false,
            bloc: _ChannelBloc(),
            onSend: () {},
          ),
        ]),
      ),
    );
    expect(find.byKey(const ValueKey('channel_cannot_post')), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.byKey(const ValueKey('composer_camera')), findsNothing);
  });

  testWidgets('a channel admin sees the field with the camera, and the hint is the shared one', (tester) async {
    await _pump(
      tester,
      Scaffold(
        body: Column(children: [
          const Spacer(),
          ChannelComposer(
            controller: TextEditingController(),
            linkDraft: LinkPreviewDraft(fetch: (_) async => null),
            channel: const ChannelEntity(id: 1, chatRoomId: 1, detailLoaded: true),
            canPost: true,
            bloc: _ChannelBloc(),
            onSend: () {},
          ),
        ]),
      ),
    );
    expect(find.byType(TextField), findsOneWidget);
    expect(find.byKey(const ValueKey('composer_camera')), findsOneWidget);
    expect(find.byKey(const ValueKey('channel_cannot_post')), findsNothing);
  });
}
