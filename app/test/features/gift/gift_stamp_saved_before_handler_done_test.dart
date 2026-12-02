// The gift category handler must not finish before the gift stamp is on disk.
//
// A fire-and-forget `giftStamp.save()` let the handler (and whoever waits on it: a close, a logout teardown) run ahead
// of the Hive write, so the cache was read back empty or stale. The stamps box is left closed on purpose: the save has
// to open it (real file IO), so a handler that does not wait is seen finishing with the box still closed. The check
// runs inside `onDone`, the moment the handler completes, and covers both the in-memory box and the `.hive` file.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/data/gift_data.dart';
import 'package:general/src/features/gift/gift_stamp.dart';
import 'package:general/src/features/gift/presentation/gift.dart';

class _NoGifts implements FetchGiftsUC {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Categories implements FetchGiftCategoryUC {
  @override
  ResultFuture<BaseResponse<List<GiftCategoryModel>>> call() async => const Right(BaseResponse(
        success: true,
        message: '',
        data: [GiftCategoryModel(id: 1, title: 'a', type: 'normal')],
      ));

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Seen {
  bool done = false;
  bool boxOpen = false;
  int? stamp;
  bool onDisk = false;
}

class _ObservedBloc extends FetchGiftBloc {
  _ObservedBloc(this.seen, this.dir) : super(_NoGifts(), _Categories());
  final _Seen seen;
  final Directory dir;

  @override
  void onDone(FetchGiftEvent event, [Object? error, StackTrace? stackTrace]) {
    super.onDone(event, error, stackTrace);
    seen.boxOpen = Hive.isBoxOpen(KeysManager.Last_Time_Cache_Box);
    if (seen.boxOpen) {
      seen.stamp = Hive.box(KeysManager.Last_Time_Cache_Box).get(giftStamp.key) as int?;
    }
    final file = File('${dir.path}/${KeysManager.Last_Time_Cache_Box}.hive');
    seen.onDisk = file.existsSync() && String.fromCharCodes(file.readAsBytesSync()).contains(giftStamp.key);
    seen.done = true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('gift_stamp_await');
    Hive.init(tmp.path);
    expect(Hive.isBoxOpen(KeysManager.Last_Time_Cache_Box), isFalse,
        reason: 'precondition: the save must open the stamps box itself');
  });

  tearDown(() async {
    await Hive.close();
    await tmp.delete(recursive: true);
  });

  test('category handler completes only after the gift stamp is saved', () async {
    final seen = _Seen();
    final bloc = _ObservedBloc(seen, tmp);
    bloc.add(const FetchGiftCategoryEvent());
    while (!seen.done) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(seen.boxOpen, isTrue, reason: 'handler finished before the stamp save opened its box');
    expect(seen.stamp, isNotNull, reason: 'handler finished before the stamp was written');
    expect(seen.onDisk, isTrue, reason: 'the stamp was not in the .hive file when the handler finished');
    await bloc.close();
  });
}
