import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/internal_slot.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/channels/domain/entities/channel_entity.dart';
import 'package:general/src/features/channels/presentation/channels_list/view/widgets/channel_list_card.dart';
import 'package:general/src/features/chats/api.dart';
import 'package:general/src/features/chats/presentation/chats/view/widgets/chat_room_card.dart';
import 'package:general/src/features/chats/presentation/chats/view/widgets/synthetic_chat_card.dart';
import 'package:general/src/features/groups/domain/entities/group_entity.dart';
import 'package:general/src/features/groups/presentation/groups_list/view/widgets/group_list_card.dart';
import 'package:general/src/features/messages/messages.dart' as messages;

/// Every picture of the chats list is 56 across on the outside: a person with a status ring, a person without one, a group and a channel.
/// The ring (2 line, 2 gap) is inside the 56, the picture inside the ring is 48.
void main() {
  setUp(() {
    chatAvatarStatusSlot.clear();
  });

  tearDown(() => chatAvatarStatusSlot.clear());

  Future<void> pump(WidgetTester tester, Widget row) async {
    // A tall phone: its height scale is not its width scale, which is where a mix of `.h` and `.w` shows.
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: row)),
    ));
    await tester.pump();
  }

  Widget person() => ChatRoomCard(
        isMe: false,
        onTap: () {},
        onLongPress: () {},
        userChatEntity: const messages.UserChatEntity(chatId: 1, userId: 7, unreadMessage: 0, name: 'Dina', image: '', hasColorName: false, lastMessage: messages.LastMessageEntity()),
      );

  double outerOf(WidgetTester tester, {required bool ring}) {
    final finder = ring ? find.byKey(const ValueKey('avatar_ring')) : find.byType(UserImage);
    return tester.getSize(finder.first).width;
  }

  testWidgets('a person without a status, a group and a channel are 56 across', (tester) async {
    await pump(tester, person());
    final want = AppSize.avatarMd.w;
    expect(outerOf(tester, ring: false), closeTo(want, 0.01));
    await pump(tester, GroupListCard(group: const GroupEntity(id: 1, chatRoomId: 1, name: 'Uni'), onTap: () {}));
    expect(outerOf(tester, ring: false), closeTo(want, 0.01));
    await pump(tester, ChannelListCard(channel: const ChannelEntity(id: 1, chatRoomId: 1, name: 'News'), onTap: () {}));
    expect(outerOf(tester, ring: false), closeTo(want, 0.01));
  });

  testWidgets('the official team row (a round icon, a picture, or a logo) is 56 across like the others', (tester) async {
    await pump(tester, SyntheticChatCard(title: 'Team', subtitle: 'hi', timeLabel: '1h', image: '', circledIcon: true, icon: Icons.chat, onTap: () {}));
    final want = AppSize.avatarMd.w;
    expect(tester.getSize(find.byKey(const ValueKey('chat_row_avatar'))).width, closeTo(want, 0.01));
    expect(tester.getSize(find.byKey(const ValueKey('chat_row_avatar'))).height, closeTo(want, 0.01));
    await pump(tester, SyntheticChatCard(title: 'Team', subtitle: 'hi', timeLabel: '1h', image: AssetsManager.logo, onTap: () {}));
    expect(tester.getSize(find.byKey(const ValueKey('chat_row_avatar'))).width, closeTo(want, 0.01));
  });

  testWidgets('a person with a status ring is 56 across with the ring inside, and the picture in it is 48', (tester) async {
    chatAvatarStatusSlot.register(InternalSlot(
      id: 'ring',
      order: 1,
      feature: 'chat_stories',
      builder: ChatAvatarStatus(
        wrap: (context, {required userId, required avatar, required otherwise}) => AppAvatarRing(state: AppRingState.unseen, slim: true, child: avatar),
      ),
    ));
    await pump(tester, person());
    expect(outerOf(tester, ring: true), closeTo(AppSize.avatarMd.w, 0.01));
    expect(tester.getSize(find.byType(UserImage).first).width, closeTo((AppSize.avatarMd - 8).w, 0.01));
  });

  testWidgets('the official team logo is a circle like every other picture of the list, never a square', (tester) async {
    await pump(tester, SyntheticChatCard(title: 'Team', subtitle: 'hi', timeLabel: '1h', image: 'lib/src/features/profile/assets/me_looks/mico/bag.webp', onTap: () {}));
    expect(find.ancestor(of: find.byKey(const ValueKey('chat_row_avatar')), matching: find.byType(ClipOval)), findsOneWidget);
    expect(tester.getSize(find.byKey(const ValueKey('chat_row_avatar'))).width, closeTo(AppSize.avatarMd.w, 0.01));
  });
}
