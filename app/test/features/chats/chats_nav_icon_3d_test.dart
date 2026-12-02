// The chat tab draws its own fixed 3D image through the kit's fixedImageAsset, untinted, and no widget of its own.

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/widgets/nav_bar_icon.dart';
import 'package:general/src/features/chats/presentation/chats_nav_tab.dart';

void main() {
  Future<NavBarIcon> pumpTab(WidgetTester t, {required bool active}) async {
    await t.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(home: Builder(builder: (c) => chatsNavTab.iconBuilder(c, active: active))),
      ),
    );
    return t.widget<NavBarIcon>(find.byType(NavBarIcon));
  }

  testWidgets('the chat tab hands the kit its 3D webp, untinted, with no fallbackWidget', (t) async {
    final icon = await pumpTab(t, active: false);
    expect(icon.fixedImageAsset, 'lib/src/features/chats/assets/icons/chats.webp');
    expect(icon.fallbackWidget, isNull);
    final img = t.widget<Image>(find.byType(Image));
    expect((img.image as AssetImage).assetName, 'lib/src/features/chats/assets/icons/chats.webp');
    expect(img.color, isNull);
    expect(t.widget<Opacity>(find.byType(Opacity)).opacity, lessThan(1));
    await pumpTab(t, active: true);
    expect(t.widget<Opacity>(find.byType(Opacity)).opacity, 1);
  });
}
