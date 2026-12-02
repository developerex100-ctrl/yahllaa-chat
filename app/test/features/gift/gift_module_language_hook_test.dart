import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_hooks.dart';
import 'package:general/src/features/gift/gift_module.dart';
import 'package:general/src/features/gift/presentation/bloc/fetch_gift_bloc/fetch_gift_bloc.dart';
import 'package:general/src/features/gift/presentation/bloc/fetch_gift_bloc/fetch_gift_events.dart';
import 'package:general/src/features/gift/data/gift_data.dart';
import 'package:get_it/get_it.dart';

class _Uc1 implements FetchGiftsUC {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Uc2 implements FetchGiftCategoryUC {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Bloc extends FetchGiftBloc {
  _Bloc() : super(_Uc1(), _Uc2());
  final added = <Object?>[];

  @override
  void add(FetchGiftEvent event) => added.add(event);
}

/// A language change reaches the gifts through the shell hook, not through a
/// line in the settings screen (app E3b).
void main() {
  tearDown(() => GetIt.instance.reset());

  test('the gift module reacts to a language change', () {
    expect(GiftModule(), isA<LanguageAware>());
  });

  test('a language change asks for the gift categories again', () async {
    final bloc = _Bloc();
    GetIt.instance.registerSingleton<FetchGiftBloc>(bloc);

    await FeatureHooks.languageChanged([GiftModule()], 'ar');

    expect(bloc.added.single, isA<FetchGiftCategoryEvent>());
  });
}
