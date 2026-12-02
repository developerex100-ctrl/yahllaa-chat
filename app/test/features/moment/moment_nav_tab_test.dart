import 'package:general/src/features/moment/moment_config.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/nav_tab.dart';
import 'package:general/src/core/constants/constants_manager.dart';
import 'package:general/src/features/moment/moment_module.dart';
import 'package:general/src/core/base/payload_keys.dart';
import 'package:get_it/get_it.dart';

void main() {
  late GetIt di;

  setUp(() {
    navTabs.clear();
    PayloadKeys.clear();
    di = GetIt.asNewInstance();
    momentEnabled.value = false;
  });

  tearDown(() {
    navTabs.clear();
    momentEnabled.value = false;
  });

  test('moment module registers its own tab at order 5', () {
    MomentModule().registerDependencies(di);
    final t = navTabs.all.singleWhere((t) => t.id == 'moment');
    expect(t.order, 5);
    expect(t.feature, 'moments');
    expect(t.onEntered, isNotNull);
  });

  test('the bar names the tab in the plural, like its neighbours', () {
    MomentModule().registerDependencies(di);
    expect(navTabs.all.singleWhere((t) => t.id == 'moment').labelKey, 'Moments');
  });

  test('tab follows the panel moments switch', () {
    MomentModule().registerDependencies(di);
    expect(visibleNavTabs().map((t) => t.id), isNot(contains('moment')));
    momentEnabled.value = true;
    expect(visibleNavTabs().map((t) => t.id), contains('moment'));
  });

  test('the moments switch comes from the app-check answer, through the module', () {
    MomentModule().registerDependencies(di);
    PayloadKeys.deliver({'moment_status': true});
    expect(visibleNavTabs().map((t) => t.id), contains('moment'));
    PayloadKeys.deliver({});
    expect(visibleNavTabs().map((t) => t.id), isNot(contains('moment')), reason: 'a server without the key: off');
  });

  test('registering twice does not double the tab', () {
    MomentModule().registerDependencies(di);
    MomentModule().registerDependencies(GetIt.asNewInstance());
    expect(navTabs.all.where((t) => t.id == 'moment'), hasLength(1));
  });
}
