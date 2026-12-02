import 'package:flutter/foundation.dart';
import 'package:general/src/core/index.dart';
import 'package:flutter_test/flutter_test.dart' show Fake;
import 'package:general/src/features/gift/domain/gift_transport.dart';
import 'package:general/src/features/gift/domain/use_case/fetch_gift_category_uc.dart';
import 'package:general/src/features/gift/domain/use_case/get_gifts_uc.dart';
import 'package:general/src/features/gift/presentation/bloc/fetch_gift_bloc/fetch_gift_bloc.dart';
import 'package:general/src/features/gift/presentation/bloc/fetch_gift_bloc/fetch_gift_events.dart';
import 'package:general/src/features/gift/presentation/bloc/fetch_gift_bloc/fetch_gift_states.dart';
import 'package:general/src/features/lucky_gift/domain/use_case/send_lucky_gift_uc.dart';
import 'package:general/src/features/lucky_gift/presentation/banner_managers/manger_lucky_gift_banner/lucky_gift_banner_bloc.dart';
import 'package:general/src/features/gift/presentation/bloc/gift_bloc/gift_bloc.dart';
import 'package:general/src/features/gift/presentation/send/gift_send_bloc.dart';

void registerGiftSheetDependencies() {
  di.registerSingleton<GiftBloc>(GiftBloc());
  di.registerSingleton<FetchGiftBloc>(SilentFetchGiftBloc());
  di.registerSingleton<GiftSendBloc>(GiftSendBloc());
  di.registerSingleton<LuckyGiftBannerBloc>(
    LuckyGiftBannerBloc(sendLuckyGiftUc: _FakeUc()),
  );
}

class _FakeUc extends Fake implements SendLuckyGiftUC {}

class FixedRecipientTransport implements GiftTransport {
  @override
  GiftSender? get customSend => send;
  ResultFuture<GiftSendReceipt> send(GiftSendRequest request) async =>
      const Right(GiftSendReceipt('ok'));
  @override
  bool get serverPublishesGiftFrame => false;
  @override
  String get placeId => '1';
  @override
  String get ownerId => '7';
  @override
  bool get supportsLuckyGifts => false;
  @override
  bool get hasFixedRecipient => true;
  @override
  int? get luckyWinAnnounceThreshold => null;
  @override
  Listenable get recipientsListenable => noRecipientUpdates;
  @override
  List<GiftRecipient> currentRecipients() => const [];
  @override
  int? seatOf(String userId) => null;
  @override
  void creditLocalSend(GiftSendRequest request) {}
}

class _FetchGiftsUc extends Fake implements FetchGiftsUC {}

class _FetchCategoryUc extends Fake implements FetchGiftCategoryUC {}

/// A gift-list bloc that never reaches the network.
class SilentFetchGiftBloc extends FetchGiftBloc {
  SilentFetchGiftBloc() : super(_FetchGiftsUc(), _FetchCategoryUc());

  @override
  void add(FetchGiftEvent event) {}
}

/// A transport with no fixed recipient: the sheet draws its own recipient bar.
class OpenRecipientTransport extends FixedRecipientTransport {
  @override
  bool get hasFixedRecipient => false;
}

/// A gift-list bloc that starts on [seed] and never reaches the network.
class SeededFetchGiftBloc extends SilentFetchGiftBloc {
  SeededFetchGiftBloc(FetchGiftsStates seed) {
    emit(seed);
  }
}
