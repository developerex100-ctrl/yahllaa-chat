import 'package:general/src/features/agency/agency_keys.dart';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/agency_kit/host_agency_visibility.dart';
import 'package:general/src/core/base/payload_keys.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/agency/agency_module.dart';

/// The panel's host-agency switch reaches the screens only through the agency module: it registers for
/// `host_agency_status`, feeds HostAgencyVisibility and remembers the answer; the cold start puts it back
/// before the first app-check answers.
void main() {
  late Directory tmp;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('appgo_agency_visibility_test');
    Hive.init(tmp.path);
    await Hive.openBox(KeysManager.USER_BOX);
  });

  tearDownAll(() async {
    await Hive.close();
    await tmp.delete(recursive: true);
  });

  setUp(() async {
    await Hive.box(KeysManager.USER_BOX).clear();
    HostAgencyVisibility.clear();
    PayloadKeys.clear();
    AgencyModule().registerDependencies(GetIt.asNewInstance());
  });
  tearDown(PayloadKeys.clear);

  bool? stored() => Hive.box(KeysManager.USER_BOX).get(AgencyKeys.hostVisibleKey) as bool?;

  for (final value in [true, false]) {
    test('an answer with host_agency_status=$value sets the flag and stores it', () async {
      HostAgencyVisibility.set(!value);

      PayloadKeys.deliver({'host_agency_status': value});
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(HostAgencyVisibility.visible, value);
      expect(stored(), value);
    });
  }

  test('an answer without the key shuts the doors, as the panel not offering them', () {
    HostAgencyVisibility.set(true);
    PayloadKeys.deliver({});
    expect(HostAgencyVisibility.visible, isFalse);
  });

  test('the cold start restores the stored answer', () async {
    await Hive.box(KeysManager.USER_BOX).put(AgencyKeys.hostVisibleKey, true);
    PayloadKeys.replayKept();
    expect(HostAgencyVisibility.visible, isTrue);
  });

  test('the cold start with nothing stored leaves the doors shut', () {
    HostAgencyVisibility.set(true);
    PayloadKeys.replayKept();
    expect(HostAgencyVisibility.visible, isFalse);
  });
}
