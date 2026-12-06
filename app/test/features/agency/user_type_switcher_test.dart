import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/constants/string_manager.dart';
import 'package:general/src/components/agency_kit/user_type_switcher.dart';

void main() {
  testWidgets('tapping a tab moves the selected type', (tester) async {
    final type = ValueNotifier<int>(0);
    await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
            home: Scaffold(body: UserTypeSwitcherWidget(userType: type, firstLabel: 'Shipping Agents')))));
    await tester.tap(find.text(StringManager.user.tr()));
    expect(type.value, 1);
    await tester.tap(find.text('Shipping Agents'.tr()));
    expect(type.value, 0);
  });
}
