// The mico look keeps Mico's geometry: the rect of every tappable of its four sections (the avatar, the four
// counters, the two big buttons (broadcaster centre, coins), the VIP banner, the tiles) equals the one the look had on the tego-live branch, where it was drawn
// from a hand-written list. The reference (mico_rects_tego.json) was dumped there by the same harness (the four slices in a scroll view, a
// 390 x 3000 view, design size 375 x 812). The colours changed on purpose (the panel's roles), so this compares rects, not pixels.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/index.dart' show MyDataModel;
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/profile/me_looks/mico/mico_actions.dart';
import 'package:general/src/features/profile/me_looks/mico/mico_spec.dart';

class _A implements FetchMyDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _B implements FetchUserDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() async {
    Places.clear();
    profileMenuEntries.clear();
    await GetIt.instance.reset();
  });

  testWidgets('the rects of the tappables are the ones of the tego-live look', (tester) async {
    final data = MyDataModel.fromJson(const {
      'id': 3,
      'name': 'Sara Ahmed',
      'uid': '1234567',
      'followers': 120,
      'following': 45,
      'friends': 12,
      'visitors': 9,
    });
    GetIt.instance.registerSingleton<FetchUserDataBloc>(FetchUserDataBloc(_A(), _B()));
    // the places the look asks: the counters' lists (the profile's own social part), and the rows the features register
    Places.register('social.relations', PlaceEntry(id: 'relations', feature: 'profile', data: {'open': (Map<String, Object?> a) async => null}));
    var order = 1;
    for (final id in const ['wallet', 'agency', 'vip', 'levels', 'daily_prize', 'mall', 'bag', 'family', 'medals', 'badges', 'customer_service']) {
      profileMenuEntries.register(ProfileMenuEntry(
        id: id,
        order: order++,
        feature: 'fake',
        titleKey: 'Row $id',
        iconBuilder: (_) => const Icon(Icons.circle),
        onTap: (_) {},
      ));
    }
    tester.view.physicalSize = const Size(390, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final prev = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exceptionAsString().contains('overflowed')) return;
      prev?.call(d);
    };
    addTearDown(() => FlutterError.onError = prev);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Scaffold(
          body: Builder(builder: (context) {
            final slices = micoMeSpec.buildSlices(context, data);
            return SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (var i = 0; i < slices.length; i++) ...[slices[i], SizedBox(height: i == slices.length - 1 ? 30 : 16)],
              ]),
            );
          }),
        ),
      ),
    ));
    await tester.pump();
    final got = <List<double>>[];
    for (final e in find.byType(InkWell).evaluate()) {
      final r = tester.getRect(find.byElementPredicate((x) => x == e));
      got.add([r.left, r.top, r.width, r.height].map((v) => (v * 10).round() / 10).toList());
    }
    final want = (jsonDecode(File('test/features/profile/me_looks/mico_rects_tego.json').readAsStringSync()) as List)
        .map((r) => (r as List).map((v) => (v as num).toDouble()).toList())
        .toList();
    expect(got, want);
  });

  testWidgets('without the wallet row the coins button is not drawn, nor the broadcaster button without the agency row, and without the VIP row neither is the banner', (tester) async {
    tester.view.physicalSize = const Size(390, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget host(Widget w) => ScreenUtilInit(designSize: const Size(375, 812), builder: (_, __) => MaterialApp(home: Scaffold(body: w)));
    for (final id in const ['levels', 'mall']) {
      profileMenuEntries.register(ProfileMenuEntry(id: id, order: 1, feature: 'fake', titleKey: id, iconBuilder: (_) => const Icon(Icons.circle), onTap: (_) {}));
    }
    await tester.pumpWidget(host(const Column(children: [MicoBigButtons(), MicoBanner()])));
    expect(find.byType(InkWell), findsNothing);
    expect(find.byType(SizedBox), findsWidgets);

    profileMenuEntries.register(ProfileMenuEntry(id: 'wallet', order: 2, feature: 'fake', titleKey: 'wallet', iconBuilder: (_) => const Icon(Icons.circle), onTap: (_) {}));
    await tester.pumpWidget(host(const Column(children: [MicoBigButtons(), MicoBanner()])));
    expect(find.byType(InkWell), findsNWidgets(1), reason: 'the coins button alone (no agency row, no broadcaster button), and no banner without a VIP row');

    profileMenuEntries.register(ProfileMenuEntry(id: 'agency', order: 3, feature: 'fake', titleKey: 'agency', iconBuilder: (_) => const Icon(Icons.circle), onTap: (_) {}));
    await tester.pumpWidget(host(const Column(children: [MicoBigButtons(), MicoBanner()])));
    expect(find.byType(InkWell), findsNWidgets(2), reason: 'the broadcaster centre and the coins recharge, and no banner without a VIP row');
  });
}
