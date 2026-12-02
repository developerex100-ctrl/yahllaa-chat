import 'dart:io';

import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/look.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/gift/gift_look.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/model/my_data_model.dart';
import 'package:general/src/features/gift/domain/entities/gift_category_entity.dart';
import 'package:general/src/features/gift/presentation/bloc/fetch_gift_bloc/fetch_gift_states.dart';
import 'package:general/src/features/gift/presentation/view/gift_sheet_modern_design.dart';
import 'package:general/src/features/gift/presentation/view/gift_sheet_page.dart';

import 'gift_level_bar_support.dart';

/// The room gift sheet draws the sender's level bar through LevelRefresher.bar
/// (the levels feature draws it; without levels nothing is drawn there).
void main() {
  setUpAll(() {
    for (final r in giftLooks) {
      lookRegistry.register(r);
    }
  });
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('lvbar').path));
  tearDown(() async {
    Places.clear();
    await di.reset();
  });

  Future<void> pumpSheet(WidgetTester tester) async {
    registerGiftSheetDependencies();
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder:
            (_, __) => MaterialApp(
              home: Scaffold(
                body: GiftSheetModernDesign(
                  state: const FetchGiftsStates(),
                  filteredCategories: const <GiftCategoryEntity>[],
                  category: const GiftCategoryEntity(
                    id: 1,
                    title: 'n',
                    type: 'normal',
                  ),
                  giftController: TabController(length: 1, vsync: tester),
                  myDataModel: const MyDataModel(),
                  isSingleUser: true,
                  userId: '7',
                  userImage: '',
                  userName: 'x',
                  transport: FixedRecipientTransport(),
                ),
              ),
            ),
      ),
    );
  }

  testWidgets(
    'the sheet asks the levels.bar place for the bar, with the gold style',
    (tester) async {
      Map<String, Object?>? seen;
      Places.register(
          'levels.bar',
          PlaceEntry(id: 'levels', data: {
            'builder': (BuildContext _, Map<String, Object?> args) {
              seen = args;
              return const SizedBox(key: Key('level-bar'), height: 4);
            },
          }));
      await pumpSheet(tester);
      expect(find.byKey(const Key('level-bar')), findsOneWidget);
      expect(seen!['showDivider'], isTrue);
      expect(seen!['progressBarHeight'], 2);
    },
  );

  testWidgets('without levels the sheet draws no bar', (tester) async {
    await pumpSheet(tester);
    expect(find.byKey(const Key('level-bar')), findsNothing);
  });

  group('opening the sheet', () {
    tearDown(Look.reset);

    Future<int> opened(WidgetTester tester, String variant) async {
      Look.apply({GiftSheetLook.point: variant});
      var refreshed = 0;
      Places.register(
          'levels.refresh',
          PlaceEntry(id: 'levels', data: {
            'call': (Map<String, Object?> args) async {
              if (args['what'] == 'mine') refreshed++;
              return <String, Object?>{};
            },
          }));
      registerGiftSheetDependencies();
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(375, 812),
          builder:
              (_, __) => MaterialApp(
                home: Scaffold(
                  body: GiftScreen(
                    myDataModel: const MyDataModel(),
                    isSingleUser: true,
                    userId: '7',
                    userImage: '',
                    userName: 'x',
                    transport: FixedRecipientTransport(),
                  ),
                ),
              ),
        ),
      );
      return refreshed;
    }

    testWidgets('the modern look refreshes my level once', (tester) async {
      expect(await opened(tester, 'modern'), 1);
    });

    testWidgets('the classic look does not', (tester) async {
      expect(await opened(tester, 'classic'), 0);
    });
  });
}
