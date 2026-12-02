import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_hooks.dart';
import 'package:get_it/get_it.dart';
import 'package:general/src/features/mall/mall_module.dart';
import 'package:general/src/features/mall/presentation/mall/bloc/get_mall_data_bloc/mall_bloc.dart';

class _MallSpy extends Fake implements MallBloc {
  final events = <Object>[];
  @override
  void add(event) => events.add(event);
}


/// The module reacts to the base's app-check signal (split out of core/app_hooks_test).
void main() {
  final di = GetIt.instance;

  tearDown(() async => di.reset());

  test('the mall refreshes intros and frames on their own signals', () async {
    final mall = _MallSpy();
    di.registerSingleton<MallBloc>(mall);
    await MallModule().onAppConfig(const AppConfigSnapshot(refresh: {'intro'}));
    expect(mall.events.single, isA<GetCarMallEvent>());
    await MallModule().onAppConfig(const AppConfigSnapshot(refresh: {'mall_frames'}));
    expect(mall.events, hasLength(2));
    expect(mall.events.last, isA<GetFramesMallEvent>());
    await MallModule().onAppConfig(const AppConfigSnapshot());
    expect(mall.events, hasLength(2));
  });
}
