// The product card of the store keeps its size and its price place when it is picked: the pick frame is on every card (clear when not picked).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/mall/bag_types.dart';
import 'package:general/src/features/mall/data/model/mall_model.dart';
import 'package:general/src/features/mall/mall.dart';

void main() {
  setUpAll(() async {
    Hive.init(Directory.systemTemp.createTempSync('mall_card_pick').path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  Widget card({required bool picked}) => ScreenUtilInit(
    designSize: const Size(375, 812),
    builder:
        (_, __) => MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: MallProductItem(
                data: MallModel.fromJson({
                  'id': 1,
                  'name': 'Rose',
                  'title': 'Rose',
                  'price': 1234,
                }),
                tabType: MallOrBagType.kind,
                wareType: 5,
                isSelected: picked,
              ),
            ),
          ),
        ),
  );

  testWidgets(
    'a picked card is the same size and the price stays where it was',
    (tester) async {
      await tester.pumpWidget(card(picked: false));
      await tester.pump();
      final plainSize = tester.getSize(find.byType(MallProductItem));
      final plainPrice = tester.getTopLeft(find.text('1234'));

      await tester.pumpWidget(card(picked: true));
      await tester.pump();

      expect(tester.getSize(find.byType(MallProductItem)), plainSize);
      expect(tester.getTopLeft(find.text('1234')), plainPrice);
    },
  );
}
