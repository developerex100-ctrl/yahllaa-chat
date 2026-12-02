// The moments tab draws its own fixed 3D image through the kit's fixedImageAsset, untinted.

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/widgets/nav_bar_icon.dart';
import 'package:general/src/features/moment/moment_assets.dart';
import 'package:general/src/features/moment/presentation/moment_nav_tab.dart';

void main() {
  testWidgets('the moments tab hands the kit its 3D image, and the selected state only changes the opacity', (t) async {
    Future<NavBarIcon> pump({required bool active}) async {
      await t.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, __) => MaterialApp(home: Builder(builder: (c) => momentNavTab.iconBuilder(c, active: active))),
        ),
      );
      return t.widget<NavBarIcon>(find.byType(NavBarIcon));
    }

    final icon = await pump(active: false);
    expect(icon.fixedImageAsset, MomentAssets.moment);
    expect(icon.fallbackWidget, isNull);
    expect(t.widget<Opacity>(find.byType(Opacity)).opacity, lessThan(1));
    await pump(active: true);
    expect(t.widget<Opacity>(find.byType(Opacity)).opacity, 1);
  });
}
