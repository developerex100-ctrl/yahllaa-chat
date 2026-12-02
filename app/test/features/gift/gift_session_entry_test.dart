import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:general/src/components/utd_stream/user_entry_effect.dart';
import 'package:general/src/features/animated_media/entro_signal.dart';
import 'package:general/src/features/gift/gift_module.dart';
import 'package:general/src/features/gift/presentation/bloc/gift_bloc/gift_bloc.dart';
import 'package:general/src/features/gift/presentation/controller/gift_controller.dart';
import 'package:general/src/features/gift/presentation/gift_session.dart';

/// app#339 gift side: starting a session clears the stale queue, and the gift module plays the
/// user's entrance.
void main() {
  setUpAll(() {
    if (!GetIt.instance.isRegistered<GiftBloc>()) {
      GetIt.instance.registerLazySingleton(() => GiftBloc());
    }
  });

  tearDown(() {
    UserEntryEffect.clear();
    EntroSignal.showEntro.value = null;
    GiftController().normalGiftsToShow.clear();
  });

  test(
    'starting a session empties the queued normal gifts (with or without a price)',
    () {
      GiftController().normalGiftsToShow.add({'id': 1});
      expect(GiftController().normalGiftsToShow, isNotEmpty);
      startGiftSession(null);
      expect(GiftController().normalGiftsToShow, isEmpty);
    },
  );

  test(
    'UserEntryEffect.play reaches the gift entrance with the same message',
    () {
      GiftController().normalGiftsToShow.clear();
      GiftModule().registerDependencies(GetIt.asNewInstance());
      EntroSignal.showEntro.value = null;
      UserEntryEffect.play({
        'messageContent': {
          'userName': 'Zed',
          'userImge': 'zed.png',
          'wabbleId': 0,
          'entroImg': 'e.svga',
          'entroType': 'svga',
          'userVip': 3,
        },
      });
      expect(EntroSignal.showEntro.value?['user_name_intro'], 'Zed');
      expect(EntroSignal.showEntro.value?['user_image_intro'], 'zed.png');
    },
  );
}
