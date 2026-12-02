import 'package:general/src/components/utd_stream/room_hive.dart';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:general/src/core/utils/cache/keys_manager.dart';
import 'package:general/src/features/gift/domain/gift_minimize_pref.dart';

void main() {
  late Directory tmp;
  late Box box;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('gift_minimize_pref');
    Hive.init(tmp.path);
    box = await Hive.openBox(RoomHive.prefsBox);
    // the viewer chose the small famous-gift animation in an earlier session
    await box.put(GiftMinimizePref.storeKey, true);
  });

  tearDownAll(() async {
    await Hive.close();
    await tmp.delete(recursive: true);
  });

  test('the stored choice is what the gift views start with', () {
    expect(GiftMinimizePref.minimized.value, isTrue);
  });

  test('toggling flips the value, tells listeners and persists it for the next session', () async {
    var heard = 0;
    GiftMinimizePref.minimized.addListener(() => heard++);

    await GiftMinimizePref.toggle();
    expect(GiftMinimizePref.minimized.value, isFalse);
    expect(box.get(GiftMinimizePref.storeKey), isFalse);
    expect(heard, 1);

    await GiftMinimizePref.toggle();
    expect(GiftMinimizePref.minimized.value, isTrue);
    expect(box.get(GiftMinimizePref.storeKey), isTrue);
    expect(heard, 2);
  });
}
