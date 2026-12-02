// The supporters of a profile belong to the gift feature: pictures only on the profile with a «>» to the full list; the full list never
// draws a white screen before its answer is here; the block sits between the family card (30) and the couple card (40).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/features/gift/data/gift_supporters_remote.dart';
import 'package:general/src/features/gift/data/model/gift_supporter.dart';
import 'package:general/src/features/gift/presentation/supporters/supporters_bloc.dart';
import 'package:general/src/features/gift/presentation/supporters/supporters_profile_section.dart';
import 'package:general/src/features/gift/presentation/supporters/supporters_screen.dart';
import 'package:general/src/features/gift/presentation/supporters/supporters_section.dart';

class _NoRemote extends Fake implements GiftSupportersRemote {}

void main() {
  const supporters = [
    GiftSupporter(id: 1, name: 'A', image: '', total: '2600'),
    GiftSupporter(id: 2, name: 'B', image: '', total: '869500'),
  ];

  Future<void> pump(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(home: Scaffold(body: child)),
    ));
  }

  testWidgets('one avatar per supporter and no numeric text in the block', (tester) async {
    await pump(tester, SupportersBlock(supporters: supporters, onOpenAll: () {}, onOpenSupporter: (_) {}));
    expect(find.byKey(const ValueKey('supporter-avatar-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('supporter-avatar-1')), findsOneWidget);
    final texts = tester.widgetList<Text>(find.byType(Text)).map((t) => t.data ?? '').toList();
    expect(texts.where((t) => RegExp(r'\d').hasMatch(t)), isEmpty, reason: 'amounts belong to the full list');
    expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget);
  });

  testWidgets('the arrow opens the full list', (tester) async {
    var opened = 0;
    await pump(tester, SupportersBlock(supporters: supporters, onOpenAll: () => opened++, onOpenSupporter: (_) {}));
    await tester.tap(find.byIcon(Icons.chevron_right_rounded));
    expect(opened, 1);
  });

  testWidgets('the full list before its answer is here draws without an error (the white screen)', (tester) async {
    final bloc = GiftSupportersBloc(remote: _NoRemote());
    addTearDown(bloc.close);
    await pump(tester, SupportersScreen(bloc: bloc));
    expect(tester.takeException(), isNull);
    expect(find.byType(SupportersScreen), findsOneWidget);
  });

  test('the section is registered by gift between the family (30) and the couple (40) cards', () {
    expect(giftSupportersProfileSection.feature, 'gift');
    expect(giftSupportersProfileSection.order, 35);
    expect(giftSupportersProfileSection.placement, UserProfilePlacement.section);
  });

  test('the profile feature holds no supporters code any more', () {
    final tab = File('lib/src/features/profile/presentation/visitor_profile/widgets/visitor_relation_tab.dart').readAsStringSync();
    expect(tab.toLowerCase(), isNot(contains('supporter')));
    expect(Directory('lib/src/features/profile/presentation/support_people').existsSync(), isFalse);
    expect(File('lib/src/features/profile/data/model/top_support.dart').existsSync(), isFalse);
  });
}
