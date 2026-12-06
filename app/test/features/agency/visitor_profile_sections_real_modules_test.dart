import 'package:general/src/components/person_look/profile_avatar_mark.dart';
import 'dart:io';
import 'package:hive/hive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/app_modules.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/features/agency/agency_module.dart';
import 'package:general/src/features/payment_gateways/charge_agency_module.dart';
import 'package:general/src/features/cp/cp_module.dart';
import 'package:general/src/features/moment/moment_module.dart';
import 'package:general/src/features/reels/reels_module.dart';
import 'package:get_it/get_it.dart';

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('feat_hive').path));

  tearDown(() async {
    userProfileSections.clear();
    profileAvatarMarks.clear();
    AppFeatures.reset();
    await GetIt.instance.reset();
  });

  test(
    'the real appModules give the visitor profile its cp section and reels tab',
    () {
      expect(appModules.whereType<CpModule>(), hasLength(1));
      expect(appModules.whereType<ReelsModule>(), hasLength(1));
      for (final m in appModules.where(
        (m) => m is CpModule || m is ReelsModule || m is MomentModule || m is AgencyModule || m is ChargeAgencyModule,
      )) {
        m.registerDependencies(GetIt.instance);
      }

      // The same two filters asri's visitor profile applies.
      final all = userProfileSections.visible();
      final sections = all
          .where((e) => e.placement == UserProfilePlacement.section)
          .map((e) => e.id);
      final tabs = all
          .where((e) => e.placement == UserProfilePlacement.tab)
          .map((e) => e.id);

      expect(sections, containsAll(['agency', 'shipping_agency', 'cp']));
      expect(tabs, containsAll(['moment', 'reels']));
      expect(
        profileAvatarMarks.visible().map((e) => e.id),
        contains('cp_partner'),
      );
    },
  );

  test('without the cp and reels modules the profile has neither', () {
    expect(userProfileSections.visible(), isEmpty);
  });
}
