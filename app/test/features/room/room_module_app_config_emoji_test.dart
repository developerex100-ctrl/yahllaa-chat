import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:general/src/core/base/app_hooks.dart';
import 'package:general/src/features/room_emoji/presentation/manager/emojie_bloc.dart';
import 'package:general/src/features/room_emoji/presentation/manager/emojie_event.dart';
import 'package:general/src/features/room_emoji/room_emoji_module.dart';

class _SpyEmojieBloc extends Fake implements EmojieBloc {
  final events = <Object>[];

  @override
  void add(EmojieEvents event) => events.add(event);
}

void main() {
  late _SpyEmojieBloc spy;

  setUp(() {
    spy = _SpyEmojieBloc();
    GetIt.instance.registerSingleton<EmojieBloc>(spy);
  });

  tearDown(() => GetIt.instance.unregister<EmojieBloc>());

  test('the emoji signal re-fetches the emoji categories', () async {
    await RoomEmojiModule()
        .onAppConfig(const AppConfigSnapshot(refresh: {'emoji'}));
    expect(spy.events.single, isA<FetchEmojisCategoryEvent>());
  });

  test('other caches and no signal leave the emoji catalog alone', () async {
    await RoomEmojiModule().onAppConfig(const AppConfigSnapshot());
    await RoomEmojiModule()
        .onAppConfig(const AppConfigSnapshot(refresh: {'gifts', 'frame'}));
    expect(spy.events, isEmpty);
  });

  test('the room emoji is an AppConfigAware module', () {
    expect(RoomEmojiModule(), isA<AppConfigAware>());
  });
}
