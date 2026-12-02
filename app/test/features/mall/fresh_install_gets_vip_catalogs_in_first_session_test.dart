// #251: a fresh install of the new APK never drew a VIP's entry banner
// (wabble) or VIP profile card: both are looked up by id in catalogs the app
// downloads only when app-check flags them, and the server answered "nothing
// new" to an install with no stored time.
//
// The server now flags them for a SIGNED-IN install with no time, and only for
// a signed-in one (review B1: a signed-out install cannot call the catalog
// endpoints). That is enough for the FIRST session only because of the flow
// these tests lock:
//   1. splash runs app-check signed out -> no catalog fetch, and the bloc ends
//      in `empty`, NOT `loaded`;
//   2. every login lands on the layout, and the layout re-runs app-check when
//      the bloc is not `loaded` -> this time with the token -> the flagged
//      catalogs are downloaded and stamped.
// If step 1 ever ended in `loaded`, or the layout stopped re-running it, a new
// install would again get no VIP effects until its next cold start.

import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/components/utd_stream/catalog_lookup.dart';
import 'package:general/src/core/base/app_hooks.dart';
import 'package:general/src/features/auth/data/model/colors_model.dart';
import 'package:general/src/features/auth/data/model/config_model.dart';
import 'package:general/src/features/mall/data/model/vip_frames_model.dart';
import 'package:general/src/features/mall/data/model/wabbles_model.dart';
import 'package:general/src/features/mall/mall.dart';
import 'package:general/src/features/mall/mall_module.dart';
import 'package:general/src/features/mall/look_caches.dart';
import 'package:general/src/features/mall/look_catalogs.dart';
import 'package:general/src/features/auth/domain/repository/base_auth_repository.dart';
import 'package:general/src/features/auth/domain/use_cases/config_app_uc.dart';
import 'package:general/src/features/auth/domain/use_cases/fetch_colors_uc.dart';
import 'package:general/src/features/mall/domain/use_case/get_vip_frames_uc.dart';
import 'package:general/src/features/mall/domain/use_case/get_wabbles_uc.dart';
import 'package:general/src/features/mall/domain/repository/bag_repository.dart';
import 'package:general/src/features/auth/presentation/splash/colors_bloc/colors_bloc.dart';
import 'package:general/src/features/auth/presentation/splash/config_app/config_app_bloc.dart';
import 'package:general/src/features/mall/presentation/catalogs/get_vip_frames_bloc/get_vip_frames_bloc.dart';
import 'package:general/src/features/mall/presentation/catalogs/get_wabbles_bloc/get_wabbles_bloc.dart';

class _FakeAuthRepo implements BaseAuthenticationRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('repo must not be called in this test');
}

class _EmptyMallRepo implements BaseMallMyBagRepository {
  @override
  ResultFuture<BaseResponse<List<MallModel>>> fetchMall({required int type}) async =>
      Right(BaseResponse<List<MallModel>>(success: true, message: '', data: const []));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('repo must not be called in this test');
}

class _FakeBagRepo implements BaseBagRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('repo must not be called in this test');
}

/// The server's answer, as measured: flags only reach a signed-in caller.
class _ServerConfigUC extends GetConfigAppUseCase {
  _ServerConfigUC() : super(repo: _FakeAuthRepo());
  int calls = 0;

  @override
  ResultFuture<ConfigModel> call(ConfigModelBody params) async {
    calls++;
    final signedIn = Methods.getUserToken().isNotEmpty;
    return Right(ConfigModel(
      staleCaches: signedIn ? {'wabble', 'profile_frames'} : {},
    ));
  }
}

class _FakeColorsUC extends FetchColorsUc {
  _FakeColorsUC() : super(_FakeAuthRepo());

  @override
  ResultFuture<BaseResponse<ColorsModel>> call(
          {bool forceRefresh = false}) async =>
      const Left(RequestCancelled());
}

class _FakeWabblesUC extends GetWabblesUc {
  _FakeWabblesUC() : super(_FakeBagRepo());
  int calls = 0;

  @override
  ResultFuture<List<WabblesModel>> call() async {
    calls++;
    return const Right([WabblesModel(id: 1019, image: 'files/w.svga', imageType: 'svga')]);
  }
}

class _FakeFramesUC extends GetVipFramesUc {
  _FakeFramesUC() : super(_FakeBagRepo());
  int calls = 0;

  @override
  ResultFuture<BaseResponse<List<VipFramesModel>>> call() async {
    calls++;
    return const Right(BaseResponse(
      success: true,
      message: '',
      data: [VipFramesModel(id: 1053, image: 'files/f.mp4', imageType: 'vap')],
    ));
  }
}

Future<void> _settle<S>(Stream<S> stream, bool Function(S) done) =>
    stream.firstWhere(done).timeout(const Duration(seconds: 5));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late _FakeWabblesUC wabbles;
  late _FakeFramesUC frames;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('fresh_install_vip');
    // The token lives in secure storage (#116); unmocked, the
    // platform channel never answers and every token read hangs.
    FlutterSecureStorage.setMockInitialValues({});
    Hive.init(tempDir.path);
    await Hive.openBox(KeysManager.Last_Time_Cache_Box);
    await Hive.openBox(KeysManager.USER_BOX);
    await LookCaches.open();
    LookCatalogs.register();

    wabbles = _FakeWabblesUC();
    frames = _FakeFramesUC();
    di.registerLazySingleton(() => MallBloc(getMallDataUseCase: GetMallDataUseCase(mallBagBaseRepository: _EmptyMallRepo())));
    di.registerLazySingleton<ColorsBloc>(() => ColorsBloc(_FakeColorsUC()));
    di.registerLazySingleton<GetWabblesBloc>(() => GetWabblesBloc(wabbles));
    di.registerLazySingleton<GetVipFramesBloc>(() => GetVipFramesBloc(frames));
  });

  tearDown(() async {
    await SecureTokenStore.clearPrimaryToken();
    await di.reset();
    await Hive.close();
    await tempDir.delete(recursive: true);
  });

  test('signed out at splash: no catalog call, and the bloc is left un-loaded',
      () async {
    final bloc = ConfigAppBloc(configAppUseCase: _ServerConfigUC());

    bloc.add(const ConfigAppEvent(versionApp: '1', devicePLATFORM: 'Android'));
    await _settle(bloc.stream, (s) => s.requestState == RequestState.empty);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(wabbles.calls, 0);
    expect(frames.calls, 0);
    expect(bloc.state.requestState.isLoaded, isFalse,
        reason: 'the layout re-runs app-check after login only while this is '
            'not loaded');

    await bloc.close();
  });

  test('after login the re-run app-check downloads and stamps both catalogs',
      () async {
    final server = _ServerConfigUC();
    final bloc = ConfigAppBloc(configAppUseCase: server);

    // Splash, signed out.
    bloc.add(const ConfigAppEvent(versionApp: '1', devicePLATFORM: 'Android'));
    await _settle(bloc.stream, (s) => s.requestState == RequestState.empty);

    // Login stores the token and lands on the layout, which re-runs
    // app-check because the bloc is not loaded.
    await SecureTokenStore.savePrimaryToken('tok');
    expect(bloc.state.requestState.isLoaded, isFalse);
    bloc.add(const ConfigAppEvent(versionApp: '1', devicePLATFORM: 'Android'));
    await _settle(bloc.stream, (s) => s.requestState == RequestState.loaded);

    final wb = di<GetWabblesBloc>();
    final fb = di<GetVipFramesBloc>();
    if (!wb.state.requestState.isLoaded) {
      await _settle(wb.stream, (s) => s.requestState.isLoaded);
    }
    if (!fb.state.requestState.isLoaded) {
      await _settle(fb.stream, (s) => s.requestState.isLoaded);
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(server.calls, 2);
    expect(wabbles.calls, 1, reason: 'entry-banner catalog in session one');
    expect(frames.calls, 1, reason: 'VIP profile-card catalog in session one');
    expect(CatalogLookup.find('entrance', 1019)?.image, 'files/w.svga',
        reason: 'a VIP entry with wabbleId 1019 can now be drawn');
    expect(await LookStamp.wabbles.read(), isNotNull);
    expect(await LookStamp.profileFrame.read(), isNotNull);

    await bloc.close();
  });

  test('every layout the login lands on re-runs app-check when not loaded', () {
    // The layout behind Routes.layout (the themed shell has its own copy of
    // this check in test/features/themes). The first-session download depends
    // on this guard; removing it (or turning it into "only if idle") brings
    // #251 back for every new install.
    for (final path in [
      'lib/src/features/layout/view/layout_page.dart',
    ]) {
      final src = File(path).readAsStringSync().replaceAll(RegExp(r'\s+'), ' ');
      expect(
        src.contains('if (!di<ConfigAppBloc>().state.requestState.isLoaded) { '
            'di<ConfigAppBloc>().add( ConfigAppEvent('),
        isTrue,
        reason: '$path must re-run app-check when the splash run was signed out',
      );
    }
  });
}
