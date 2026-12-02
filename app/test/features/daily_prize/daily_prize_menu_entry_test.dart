import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/features/daily_prize/domain/use_case/daily_prizes_use_case.dart';
import 'package:general/src/features/daily_prize/domain/use_case/open_daily_prizes_use_case.dart';
import 'package:general/src/features/daily_prize/presentation/bloc/daily_prizes_bloc.dart';
import 'package:general/src/features/daily_prize/daily_prize_module.dart';
import 'package:get_it/get_it.dart';

/// The daily check-in row reaches every skin's profile menu only through
/// DailyPrizeModule -> profileMenuEntries; no skin imports the daily prize.
void main() {
  late GetIt di;

  setUp(() {
    di = GetIt.asNewInstance();
    profileMenuEntries.clear();
    homeShownHooks.clear();
  });

  tearDown(() {
    profileMenuEntries.clear();
    homeShownHooks.clear();
    AppFeatures.reset();
  });

  ProfileMenuEntry? row() {
    for (final e in profileMenuEntries.visible()) {
      if (e.id == dailyPrizeMenuEntryId) return e;
    }
    return null;
  }

  test('before the module registers, the menu has no check-in row', () {
    expect(row(), isNull);
  });

  test('the module puts a check-in row with the dot in the menu', () {
    DailyPrizeModule().registerDependencies(di);
    final e = row()!;
    expect(e.placement, ProfileMenuPlacement.menu);
    expect(e.hasDot, isTrue);
    expect(e.feature, 'daily_prize');
    expect(e.iconKey, 'daily_prize.menu.icon', reason: 'the key the panel lists the picture under');
    expect(e.titleKey, isNotEmpty);
    expect(e.order, 10);
  });

  test('the check-in row comes before the medals/badges rows (order 20/30)',
      () {
    DailyPrizeModule().registerDependencies(di);
    expect(dailyPrizeMenuEntry.order, lessThan(20));
  });

  test('registering twice does not double the row', () {
    final module = DailyPrizeModule();
    module.registerDependencies(di);
    module.registerDependencies(GetIt.asNewInstance());
    expect(
        profileMenuEntries
            .visible()
            .where((e) => e.id == dailyPrizeMenuEntryId),
        hasLength(1));
  });

  test('the server closing daily_prize removes the row', () {
    DailyPrizeModule().registerDependencies(di);
    AppFeatures.applyFromJson({'daily_prize': {'enabled': false}});
    expect(row(), isNull);
  });

  test('the module registers its bloc and use cases itself', () {
    DailyPrizeModule().registerDependencies(di);
    expect(di.isRegistered<DailyPrizesBloc>(), isTrue);
    expect(di.isRegistered<DailyPrizesUseCase>(), isTrue);
    expect(di.isRegistered<OpenDailyPrizeUC>(), isTrue);
  });

  test('the module puts the preload hook on the home-shown slot', () {
    expect(homeShownHooks.visible(), isEmpty);
    DailyPrizeModule().registerDependencies(di);
    final h = homeShownHooks.visible().single;
    expect(h.id, dailyPrizeHomeHookId);
    expect(h.feature, 'daily_prize');
    AppFeatures.applyFromJson({'daily_prize': {'enabled': false}});
    expect(homeShownHooks.visible(), isEmpty);
  });
}
