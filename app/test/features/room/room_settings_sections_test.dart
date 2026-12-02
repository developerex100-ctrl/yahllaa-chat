import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/slot_registry.dart';
import 'package:general/src/features/room/room_slots.dart';
import 'package:general/src/features/room_medals/room_medals_module.dart';
import 'package:general/src/features/room/presentation/setting/view/widgets/room_settings_sections.dart';
import 'package:get_it/get_it.dart';

/// The room information screen draws what features put into the slot `room.settings_section` and names none of them: with a section
/// registered it is drawn (in order, for the right room and owner), with the registry empty the screen draws nothing extra.
RoomSettingsSection _section(String id, int order, {String? feature, String? text}) => RoomSettingsSection(
      id: id,
      order: order,
      feature: feature,
      builder: (context, subject) => subject.row(
        key: Key('section_$id'),
        icon: Icons.star,
        title: text ?? '$id/${subject.roomId}/${subject.isOwner}',
      ),
    );

Widget _host(SlotRegistry<RoomSettingsSection> registry, {int roomId = 7, bool isOwner = true}) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                const Text('the screen own rows'),
                RoomSettingsSections(roomId: roomId, isOwner: isOwner, registry: registry),
              ],
            ),
          ),
        ),
      ),
    );

void main() {
  tearDown(AppFeatures.reset);

  testWidgets('a registered section is drawn, in order, with the room and the owner flag', (tester) async {
    final registry = SlotRegistry<RoomSettingsSection>('test')
      ..register(_section('second', 20))
      ..register(_section('first', 10));

    await tester.pumpWidget(_host(registry, roomId: 9, isOwner: false));

    expect(find.text('first/9/false'), findsOneWidget);
    expect(find.text('second/9/false'), findsOneWidget);
    expect(tester.getTopLeft(find.byKey(const Key('section_first'))).dy,
        lessThan(tester.getTopLeft(find.byKey(const Key('section_second'))).dy));
  });

  testWidgets('an empty registry draws nothing extra and the screen still builds', (tester) async {
    await tester.pumpWidget(_host(SlotRegistry<RoomSettingsSection>('empty')));

    expect(find.text('the screen own rows'), findsOneWidget);
    expect(find.byType(RoomSettingsSections), findsOneWidget);
    expect(tester.getSize(find.byType(RoomSettingsSections)), Size.zero);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a section whose feature the server closed is not drawn', (tester) async {
    AppFeatures.applyFromJson({'room_medals': {'enabled': false}});
    final registry = SlotRegistry<RoomSettingsSection>('closed')..register(_section('medals', 20, feature: 'room_medals'));

    await tester.pumpWidget(_host(registry));

    expect(find.byKey(const Key('section_medals')), findsNothing);
  });

  test('the room medals module puts its section into the real slot, and the room page names no medals file', () {
    final di = GetIt.asNewInstance();
    RoomMedalsModule().registerDependencies(di);

    expect(roomSettingsSections.all.map((e) => e.id), contains('medals'));
    expect(roomSettingsSections.all.firstWhere((e) => e.id == 'medals').feature, 'room_medals');
    final page = File('lib/src/features/room/presentation/setting/view/setting_page.dart').readAsStringSync();
    expect(page, isNot(contains('medals')));
    expect(page, contains('RoomSettingsSections'));
  });
}
