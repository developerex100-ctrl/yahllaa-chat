import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/lucky_gift/lucky_gift_module.dart';
import 'package:general/src/features/lucky_gift/presentation/lucky_bloc/lucky_gift_win_bloc/lucky_gift_win_bloc.dart';
import 'package:get_it/get_it.dart';

/// The lucky-win queue is the lucky gifts add-on's: its module registers it, the
/// room module neither imports nor registers it.
void main() {
  test('the room module no longer registers or imports the lucky-win queue', () {
    final s = File('lib/src/features/room/room_module.dart').readAsStringSync();
    expect(s.contains('LuckyGiftWinBloc'), isFalse);
    expect(s.contains('lucky_gift_win_bloc'), isFalse);
  });

  test('the lucky gifts module alone registers the lucky-win queue, once', () {
    final di = GetIt.asNewInstance();
    expect(di.isRegistered<LuckyGiftWinBloc>(), isFalse);
    LuckyGiftModule().registerDependencies(di);
    expect(di.isRegistered<LuckyGiftWinBloc>(), isTrue);
    expect(di<LuckyGiftWinBloc>(), same(di<LuckyGiftWinBloc>()));
  });
}
