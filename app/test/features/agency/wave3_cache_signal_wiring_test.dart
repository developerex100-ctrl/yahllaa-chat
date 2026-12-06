// Wave-3 cache-signal wiring test.
//
// Locks the NEW ConfigAppBloc wiring: a server cache signal that was parsed
// but never consumed (here `badges_agency` → isUpdateAgencyBadges) now
// triggers a refresh of its owning bloc, and the owning bloc stamps the
// client-side time after a successful fetch — so the signal turns itself off
// on the next app-check instead of staying true forever.
//
// The owner is the agency feature: the base only says which cache is stale
// (AppConfigSnapshot) and AgencyModule.onAppConfig starts the refresh.
//
// Uses the real ConfigAppBloc, the real AgencyModule and the real agency
// GetAgencyBadgesBloc over hand-rolled fake use cases (no network, no mocks
// package), with Hive on a temp dir — same style as
// test/features/room/super_boom_draggable_bubble_test.dart.

import 'package:general/src/features/agency/agency_stamp.dart';
import 'package:general/src/features/agency/agency_cache_signals.dart';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/agency/data/model/agency_badge_model.dart';
import 'package:general/src/features/agency/domain/base_repository/agency_base_repository.dart';
import 'package:general/src/features/agency/domain/use_case/get_agency_badges_uc.dart';
import 'package:general/src/features/agency/presentation/badges_sync/get_agency_badges_bloc.dart';
import 'package:general/src/features/auth/data/model/colors_model.dart';
import 'package:general/src/features/auth/data/model/config_model.dart';
import 'package:general/src/features/auth/domain/repository/base_auth_repository.dart';
import 'package:general/src/features/auth/domain/use_cases/config_app_uc.dart';
import 'package:general/src/features/auth/domain/use_cases/fetch_colors_uc.dart';
import 'package:general/src/features/auth/presentation/splash/colors_bloc/colors_bloc.dart';
import 'package:general/src/features/auth/presentation/splash/config_app/config_app_bloc.dart';

/// Construction-only stand-in: the fakes below override `call`, so the repo
/// is never touched.
class _FakeAuthRepo implements BaseAuthenticationRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('repo must not be called in this test');
}

class _FakeConfigUC extends GetConfigAppUseCase {
  _FakeConfigUC(this.config) : super(repo: _FakeAuthRepo());
  final ConfigModel config;

  @override
  ResultFuture<ConfigModel> call(ConfigModelBody params) async => Right(config);
}

class _FakeColorsUC extends FetchColorsUc {
  _FakeColorsUC() : super(_FakeAuthRepo());
  int calls = 0;

  @override
  ResultFuture<BaseResponse<ColorsModel>> call(
      {bool forceRefresh = false}) async {
    calls++;
    return const Left(RequestCancelled());
  }
}

class _FakeAgencyRepo implements AgencyBaseRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('repo must not be called in this test');
}

class _FakeAgencyBadgesUC extends GetAgencyBadgesUc {
  _FakeAgencyBadgesUC() : super(_FakeAgencyRepo());
  int calls = 0;

  @override
  ResultFuture<List<AgencyBadgeModel>> call() async {
    calls++;
    return const Right(<AgencyBadgeModel>[]);
  }
}

/// Polls [read] on the real event loop until it yields a value; the test
/// runner's own timeout is the only limit.
Future<int?> _until(Future<int?> Function() read) async {
  while (true) {
    final v = await read();
    if (v != null) return v;
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late _FakeAgencyBadgesUC badgesUC;

  // ONE Hive folder for the file, closed once at the end. The config flow starts cache work it does not await (the login video, the
  // cache spaces), so a box such as cs_agency__keys can still be opening when a test ends. With a folder per test, the first test's
  // tearDown deleted its folder under that late box, and the next test's Hive.close() failed deleting the lock of a file that was gone
  // (PathNotFoundException in "signal false", the test after "signal true"). Nothing of the agency's code is at fault: the late work
  // is the app's on purpose, only the test removed the floor under it.
  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('wave3_signal_test');
    Hive.init(tempDir.path);
  });

  tearDownAll(() async {
    await Hive.close();
    // scratch space: a handle a late write still holds on a loaded box must not fail the run
    try {
      await tempDir.delete(recursive: true);
    } on FileSystemException {
      // best-effort cleanup only
    }
  });

  setUp(() async {
    // The token lives in secure storage (#116); unmocked, the
    // platform channel never answers and every token read hangs.
    FlutterSecureStorage.setMockInitialValues({});
    // Boxes the flow touches synchronously (Hive.box without open); each test starts from no stamp at all.
    await (await Hive.openBox(KeysManager.Last_Time_Cache_Box)).clear();
    await Hive.openBox(KeysManager.USER_BOX);
    // Signed-in path: the signal fan-out only runs when a token exists.
    await SecureTokenStore.savePrimaryToken('test-token');

    badgesUC = _FakeAgencyBadgesUC();
    di.registerLazySingleton<ColorsBloc>(() => ColorsBloc(_FakeColorsUC()));
    di.registerLazySingleton<GetAgencyBadgesBloc>(
        () => GetAgencyBadgesBloc(badgesUC));
  });

  tearDown(() async {
    await SecureTokenStore.clearPrimaryToken();
    await di.reset();
  });

  test(
      'badges_agency signal true -> GetAgencyBadgesBloc refresh fired '
      'and badges time stamped after success', (() async {
    agencyBadgesStale.value = true;
    const config = ConfigModel();
    final bloc = ConfigAppBloc(configAppUseCase: _FakeConfigUC(config));

    expect(await agencyStamp.read(), isNull,
        reason: 'precondition: no client badges time stored yet');

    bloc.add(const ConfigAppEvent(versionApp: '1', devicePLATFORM: 'Android'));

    // Wait for the config flow to reach `loaded` (the point where signals
    // are fanned out), then let the badges bloc finish its fetch.
    await bloc.stream
        .firstWhere((s) => s.requestState == RequestState.loaded)
        .timeout(const Duration(seconds: 5));
    final badgesBloc = di<GetAgencyBadgesBloc>();
    if (badgesBloc.state.requestState != RequestState.loaded) {
      await badgesBloc.stream
          .firstWhere((s) => s.requestState == RequestState.loaded)
          .timeout(const Duration(seconds: 5));
    }
    // `loaded` is emitted before the handler saves the stamp: wait on the
    // stamp itself (no fixed sleep, so it cannot lose a race on a loaded box).
    final stamp = await _until(agencyStamp.read);

    expect(badgesUC.calls, 1,
        reason: 'signal true must trigger exactly one badges re-fetch');
    expect(stamp, isNotNull,
        reason: 'successful fetch must stamp the client badges time so the '
            'server signal turns off on the next app-check');

    await bloc.close();
  }));

  test('badges_agency signal false -> no badges fetch', (() async {
    agencyBadgesStale.value = false;
    const config = ConfigModel();
    final bloc = ConfigAppBloc(configAppUseCase: _FakeConfigUC(config));

    bloc.add(const ConfigAppEvent(versionApp: '1', devicePLATFORM: 'Android'));
    await bloc.stream
        .firstWhere((s) => s.requestState == RequestState.loaded)
        .timeout(const Duration(seconds: 5));
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(badgesUC.calls, 0,
        reason: 'no signal -> the badges pipeline must stay quiet');

    await bloc.close();
  }));
}
