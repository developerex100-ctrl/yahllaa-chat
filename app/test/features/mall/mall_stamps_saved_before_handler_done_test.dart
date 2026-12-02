// A mall/catalog handler must not finish before its LookStamp is on disk.
//
// A fire-and-forget `LookStamp.x.save()` let the handler (and whoever waits on
// it: a close, a logout teardown, a test tearDown) run ahead of the Hive write.
//
// The stamps box is left closed on purpose: the save then has to open it (real
// file IO), so a handler that does not wait for the save is seen finishing
// with the box still closed. The check runs inside `onDone`, the moment the
// handler completes, and covers both the in-memory box and the `.hive` file.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/mall/data/model/vip_frames_model.dart';
import 'package:general/src/features/mall/data/model/wabbles_model.dart';
import 'package:general/src/features/mall/domain/repository/bag_repository.dart';
import 'package:general/src/features/mall/domain/use_case/get_vip_frames_uc.dart';
import 'package:general/src/features/mall/domain/use_case/get_wabbles_uc.dart';
import 'package:general/src/features/mall/look_caches.dart';
import 'package:general/src/features/mall/mall.dart';
import 'package:general/src/features/mall/presentation/catalogs/get_vip_frames_bloc/get_vip_frames_bloc.dart';
import 'package:general/src/features/mall/presentation/catalogs/get_wabbles_bloc/get_wabbles_bloc.dart';

class _FakeBagRepo implements BaseBagRepository {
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

class _WabblesUC extends GetWabblesUc {
  _WabblesUC() : super(_FakeBagRepo());
  @override
  ResultFuture<List<WabblesModel>> call() async =>
      const Right([WabblesModel(id: 1019, image: 'files/w.svga', imageType: 'svga')]);
}

class _FramesUC extends GetVipFramesUc {
  _FramesUC() : super(_FakeBagRepo());
  @override
  ResultFuture<BaseResponse<List<VipFramesModel>>> call() async => const Right(BaseResponse(
        success: true,
        message: '',
        data: [VipFramesModel(id: 1053, image: 'files/f.mp4', imageType: 'vap')],
      ));
}

/// What was on the stamps box at the instant the handler completed.
class _Seen {
  bool done = false;
  Object? error;
  bool boxOpen = false;
  int? stamp;
  bool onDisk = false;
}

late Directory _dir;

void _observe(_Seen seen, String key, Object? error) {
  seen
    ..done = true
    ..error = error
    ..boxOpen = Hive.isBoxOpen(KeysManager.Last_Time_Cache_Box)
    ..stamp = seen.boxOpen ? Hive.box(KeysManager.Last_Time_Cache_Box).get(key) as int? : null;
  final file = File('${_dir.path}/${KeysManager.Last_Time_Cache_Box}.hive');
  seen.onDisk = file.existsSync() && String.fromCharCodes(file.readAsBytesSync()).contains(key);
}

class _VipFramesBloc extends GetVipFramesBloc {
  _VipFramesBloc(super.uc, this.seen);
  final _Seen seen;
  @override
  void onDone(BaseGetVipFrameEvent event, [Object? error, StackTrace? stackTrace]) {
    super.onDone(event, error, stackTrace);
    _observe(seen, LookStamp.profileFrame.key, error);
  }
}

class _WabblesBloc extends GetWabblesBloc {
  _WabblesBloc(super.uc, this.seen);
  final _Seen seen;
  @override
  void onDone(BaseWabblesEvent event, [Object? error, StackTrace? stackTrace]) {
    super.onDone(event, error, stackTrace);
    _observe(seen, LookStamp.wabbles.key, error);
  }
}

class _ObservedMallBloc extends MallBloc {
  _ObservedMallBloc(this.seen, this.key)
      : super(getMallDataUseCase: GetMallDataUseCase(mallBagBaseRepository: _EmptyMallRepo()));
  final _Seen seen;
  final String key;
  @override
  void onDone(MallEvent event, [Object? error, StackTrace? stackTrace]) {
    super.onDone(event, error, stackTrace);
    _observe(seen, key, error);
  }
}

Future<void> _untilDone(_Seen seen) async {
  while (!seen.done) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

void _expectSaved(_Seen seen, int before) {
  expect(seen.error, isNull);
  expect(seen.boxOpen, isTrue, reason: 'the handler finished before the stamp save opened its box');
  expect(seen.stamp, isNotNull, reason: 'the handler finished before the stamp was written');
  expect(seen.stamp, greaterThanOrEqualTo(before));
  expect(seen.onDisk, isTrue, reason: 'the stamp is in the .hive file when the handler ends');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late int before;

  setUp(() async {
    _dir = await Directory.systemTemp.createTemp('mall_stamp_await');
    Hive.init(_dir.path);
    await LookCaches.open();
    expect(Hive.isBoxOpen(KeysManager.Last_Time_Cache_Box), isFalse,
        reason: 'precondition: the save must open the stamps box itself');
    before = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
  });

  tearDown(() async {
    await Hive.close();
    await _dir.delete(recursive: true);
  });

  test('VIP frames handler completes only after the profileFrame stamp is saved', () async {
    final seen = _Seen();
    final bloc = _VipFramesBloc(_FramesUC(), seen);
    bloc.add(GetVipFramesEvent());
    await _untilDone(seen).timeout(const Duration(seconds: 10));
    _expectSaved(seen, before);
    await bloc.close();
  });

  test('wabbles handler completes only after the wabbles stamp is saved', () async {
    final seen = _Seen();
    final bloc = _WabblesBloc(_WabblesUC(), seen);
    bloc.add(GetWabblesEvent());
    await _untilDone(seen).timeout(const Duration(seconds: 10));
    _expectSaved(seen, before);
    await bloc.close();
  });

  for (final (wareType, stamp) in [(6, LookStamp.intro), (4, LookStamp.mallFrame)]) {
    test('mall tab $wareType completes only after the ${stamp.name} stamp is saved', () async {
      final seen = _Seen();
      final bloc = _ObservedMallBloc(seen, stamp.key);
      bloc.add(GetMallTabEvent(wareType: wareType));
      await _untilDone(seen).timeout(const Duration(seconds: 10));
      _expectSaved(seen, before);
      await bloc.close();
    });
  }
}
