// The opening banner knows no event. The add-on that owns a kind of event says how its banner is laid out (HomeEventCard.artLayers);
// the weekly couple's two avatars and two names were hard-coded in the banners feature and are the weekly CP add-on's now.

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/components/event_card/event_card.dart';
import 'package:general/src/features/banners/data/model/banner_model.dart';
import 'package:general/src/features/banners/presentation/banner/banner_bloc/banner_state.dart';
import 'package:general/src/features/banners/presentation/banner/view/banner_screen.dart';
import 'package:general/src/features/event_weekly_cp/data/weekly_cp_top3.dart';
import 'package:general/src/features/event_weekly_cp/event_weekly_cp_module.dart';
import 'package:general/src/features/event_weekly_cp/view/weekly_cp_banner_layers.dart';
import 'package:get_it/get_it.dart';

void main() {
  tearDown(() {
    homeEventCards.clear();
    AppFeatures.reset();
    if (GetIt.instance.isRegistered<WeeklyCpTop3Port>()) GetIt.instance.unregister<WeeklyCpTop3Port>();
  });

  group('the card lookup', () {
    test('the weekly couple answers to its opening-banner name, and only while its add-on registered it', () {
      expect(homeEventCardForArt('cp_event'), isNull);

      EventWeeklyCpModule().registerDependencies(GetIt.instance);

      expect(homeEventCardForArt('cp_event'), same(weeklyCpCard));
      expect(homeEventCardForArt('weekly_cp'), same(weeklyCpCard), reason: 'its carousel name still finds it');
      expect(homeEventCardFor('cp_event'), isNull, reason: 'the carousel keeps asking by its own name');
      expect(homeEventCardForArt(''), isNull);
      expect(homeEventCardForArt(null), isNull);
    });

    test('a closed add-on switch takes the layout away with the card', () {
      EventWeeklyCpModule().registerDependencies(GetIt.instance);
      AppFeatures.applyFromJson({
        eventWeeklyCpFeature: {'enabled': false}
      });

      expect(homeEventCardForArt('cp_event'), isNull);
    });
  });

  group('the weekly couple layers', () {
    Future<({List<Widget> beneath, List<Widget> above})> layers(WidgetTester tester, HomeEventCardData data) async {
      late ({List<Widget> beneath, List<Widget> above}) out;
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
          home: Builder(builder: (context) {
            out = weeklyCpBannerLayers(context, data);
            return const SizedBox();
          }),
        ),
      ));
      return out;
    }

    testWidgets('two avatars under the image and two names over it', (tester) async {
      final out = await layers(tester, const HomeEventCardData(avatar: 'a.png', secondAvatar: 'b.png', name: 'Amal', secondName: 'Bassem'));

      expect(out.beneath, hasLength(2));
      expect(out.above, hasLength(2));
    });

    testWidgets('a missing member leaves his avatar and name out', (tester) async {
      final out = await layers(tester, const HomeEventCardData(avatar: 'a.png', name: 'Amal'));

      expect(out.beneath, hasLength(1));
      expect(out.above, hasLength(1));

      final none = await layers(tester, const HomeEventCardData());
      expect(none.beneath, isEmpty);
      expect(none.above, isEmpty);
    });
  });

  group('the opening banner screen', () {
    Widget host(BannerState state) => ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, __) => MaterialApp(home: BannerView(state: state)),
        );

    BannerState stateOf(String eventType) => BannerState(
          bannerEntity: BannerModel(
            id: 1,
            title: '',
            buttonText: '',
            imageUrl: '',
            redirectUrl: '',
            isActive: true,
            userEventWinner: '',
            eventType: eventType,
            cpImage1: '',
            cpImage2: '',
            cpName1: 'Amal',
            cpName2: 'Bassem',
          ),
          countdown: 3,
        );

    testWidgets('with the weekly CP add-on the couple is laid out; without it the plain one-avatar banner is', (tester) async {
      EventWeeklyCpModule().registerDependencies(GetIt.instance);
      await tester.pumpWidget(host(stateOf('cp_event')));
      expect(find.text('Amal'), findsOneWidget);
      expect(find.text('Bassem'), findsOneWidget);

      homeEventCards.clear();
      await tester.pumpWidget(host(stateOf('cp_event')));
      expect(find.text('Amal'), findsNothing, reason: 'no add-on, no couple layout: the base draws the plain banner');
    });

    testWidgets('the skip button shows the countdown', (tester) async {
      await tester.pumpWidget(host(stateOf('')));
      expect(find.textContaining('3'), findsOneWidget);
    });
  });
}
