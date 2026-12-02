import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/ui/app_tokens.dart';
import 'package:general/src/core/ui/app_text.dart';
import 'package:general/src/features/channels/domain/entities/channel_entity.dart';
import 'package:general/src/features/channels/presentation/channels_list/view/widgets/channel_list_card.dart';
import 'package:general/src/features/chats/presentation/chats/view/widgets/chat_row_parts.dart';
import 'package:general/src/features/chats/presentation/chats/view/widgets/synthetic_chat_card.dart';
import 'package:general/src/features/groups/domain/entities/group_entity.dart';
import 'package:general/src/features/groups/presentation/groups_list/view/widgets/group_list_card.dart';

double _lum(Color c) {
  double f(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
}

double _contrast(Color a, Color b) {
  final l1 = _lum(a), l2 = _lum(b);
  return (math.max(l1, l2) + 0.05) / (math.min(l1, l2) + 0.05);
}

Future<void> _pump(WidgetTester tester, Widget row) {
  tester.view.physicalSize = const Size(375, 812);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  return tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: row)),
    ));
}

FontWeight? _weightOf(WidgetTester tester, String text) {
  final t = tester.widget<Text>(find.text(text));
  return t.style?.fontWeight;
}

void main() {
  group('the unread pill', () {
    testWidgets('says 99+ past 99 and nothing for zero', (tester) async {
      await _pump(tester, const ChatUnreadPill(count: 150));
      expect(find.text('99+'), findsOneWidget);
      await _pump(tester, const ChatUnreadPill(count: 0));
      expect(find.byType(Text), findsNothing);
    });

    testWidgets('the count is never under the kit minimum text size', (tester) async {
      await _pump(tester, const ChatUnreadPill(count: 3));
      expect(tester.widget<Text>(find.text('3')).style!.fontSize, greaterThanOrEqualTo(AppText.minSize));
    });

    testWidgets('is grey when the conversation is muted and the accent otherwise', (tester) async {
      await _pump(tester, const ChatUnreadPill(count: 3));
      final loud = (tester.widget<Container>(find.byType(Container)).decoration as BoxDecoration).color;
      await _pump(tester, const ChatUnreadPill(count: 3, muted: true));
      final quiet = (tester.widget<Container>(find.byType(Container)).decoration as BoxDecoration).color;
      expect(loud, AppRole.accent);
      expect(quiet, AppRole.textSecondary);
      expect(quiet, isNot(loud));
      expect(_contrast(AppRole.surface, AppRole.textSecondary), greaterThan(4.5));
    });
  });

  group('the name is bold for what is unread, not for the kind of conversation', () {
    testWidgets('a group row: bold with unread, regular without', (tester) async {
      await _pump(tester, GroupListCard(group: const GroupEntity(id: 1, chatRoomId: 1, name: 'Uni', unreadCount: 2), onTap: () {}));
      expect(_weightOf(tester, 'Uni'), FontWeight.w700);
      await _pump(tester, GroupListCard(group: const GroupEntity(id: 1, chatRoomId: 1, name: 'Uni'), onTap: () {}));
      expect(_weightOf(tester, 'Uni'), FontWeight.w400);
    });

    testWidgets('a channel row: the name is bold, as in the updates list, with or without unread', (tester) async {
      await _pump(tester, ChannelListCard(channel: const ChannelEntity(id: 1, chatRoomId: 1, name: 'News', unreadCount: 1), onTap: () {}));
      expect(_weightOf(tester, 'News'), FontWeight.w700);
      await _pump(tester, ChannelListCard(channel: const ChannelEntity(id: 1, chatRoomId: 1, name: 'News'), onTap: () {}));
      expect(_weightOf(tester, 'News'), FontWeight.w700);
    });

    testWidgets('the official-team row follows the same rule', (tester) async {
      await _pump(tester, SyntheticChatCard(title: 'Team', subtitle: 'hi', timeLabel: '1h', image: '', circledIcon: true, icon: Icons.chat, unread: 1, onTap: () {}));
      expect(_weightOf(tester, 'Team'), FontWeight.w700);
      await _pump(tester, SyntheticChatCard(title: 'Team', subtitle: 'hi', timeLabel: '1h', image: '', circledIcon: true, icon: Icons.chat, onTap: () {}));
      expect(_weightOf(tester, 'Team'), FontWeight.w400);
    });
  });

  group('a muted conversation', () {
    testWidgets('a muted group draws a grey pill and a quiet time', (tester) async {
      final muted = GroupEntity(id: 1, chatRoomId: 1, name: 'Uni', unreadCount: 4, mutedUntil: DateTime.now().add(const Duration(days: 1)));
      await _pump(tester, GroupListCard(group: muted, timeLabel: '9:00', onTap: () {}));
      expect(tester.widget<ChatUnreadPill>(find.byType(ChatUnreadPill)).muted, isTrue);
      expect(tester.widget<Text>(find.text('9:00')).style?.color, AppRole.textSecondary);
    });

    testWidgets('an unmuted group keeps the accent time', (tester) async {
      await _pump(tester, GroupListCard(group: const GroupEntity(id: 1, chatRoomId: 1, name: 'Uni', unreadCount: 4), timeLabel: '9:00', onTap: () {}));
      expect(tester.widget<ChatUnreadPill>(find.byType(ChatUnreadPill)).muted, isFalse);
      expect(tester.widget<Text>(find.text('9:00')).style?.color, AppRole.accentText);
    });
  });
}
