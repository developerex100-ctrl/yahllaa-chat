import 'package:general/src/features/gift/gift_types.dart';
import 'package:general/src/core/base/place_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/gift/domain/gift_transport.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/gift/presentation/alpha_gift_manager/alpha_gift_manager_bloc.dart';
import 'package:general/src/features/gift/presentation/bloc/gift_bloc/gift_bloc.dart';
import 'package:general/src/features/gift/presentation/controller/gift_controller.dart';
import 'package:general/src/features/gift/presentation/gift_overlays.dart';
import 'package:general/src/features/gift/presentation/gift_surface_impl.dart';
import 'package:general/src/features/gift/presentation/send/gift_send_bloc.dart';
import 'package:general/src/features/wallet/domain/use_case/my_store_use_case.dart';
import 'package:general/src/features/wallet/presentation/bloc/my_store/my_store_bloc.dart';

/// A ROOM LEARNS THAT A GIFT WAS SENT, AND WHETHER IT CAME OUT OF THE BAG,
/// THROUGH THE GIFT SURFACE - not by reading the send bloc and the bottom bar's
/// static tab. `wasBag` rides on the confirmed send itself, so it is the tab
/// the gift was actually sent from, not whichever tab the sheet shows when the
/// listener happens to run.
void main() {
  group('the confirmed send carries where the gift came from', () {
    setUp(() {
      di.registerSingleton<MyStoreBloc>(_SilentStoreBloc());
      di.registerSingleton<GiftBloc>(GiftBloc());
      di.registerSingleton<AlphaGiftManagerBloc>(AlphaGiftManagerBloc());
    });
    tearDown(() => GiftController().normalGiftsToShow.clear());
    tearDown(() async => di.reset());

    Future<GiftSendSuccess> sendOnce(String giftType) async {
      final bloc = GiftSendBloc();
      final done = bloc.stream.firstWhere((s) => s is GiftSendSuccess);
      bloc.add(SendGiftRequested(
        transport: _FeedTransport(),
        request: GiftSendRequest(
          giftId: '77',
          gift: null,
          count: '1',
          unitPrice: 500,
          pickedCount: 1,
          recipientIds: const ['7'],
          recipientNames: const ['someone'],
          giftType: giftType,
          myCoins: 9000,
        ),
      ));
      final s = await done as GiftSendSuccess;
      await Future<void>.delayed(Duration.zero);
      await bloc.close();
      return s;
    }

    test('a bag success and a coin success with the same text are different states', () {
      expect(const GiftSendSuccess('x', wasBag: true), isNot(const GiftSendSuccess('x')));
    });

    test('a confirmed send refreshes my level exactly once', () async {
      var refreshed = 0;
      Places.register(
          'levels.refresh',
          PlaceEntry(id: 'levels', data: {
            'call': (Map<String, Object?> args) async {
              if (args['what'] == 'mine') refreshed++;
              return <String, Object?>{};
            },
          }));
      addTearDown(Places.clear);

      await sendOnce(TypeGift.normal.value);

      expect(refreshed, 1);
    });

    test('a bag send is wasBag, a coin send is not', () async {
      expect((await sendOnce(TypeGift.bag.value)).wasBag, isTrue);
      expect((await sendOnce(TypeGift.normal.value)).wasBag, isFalse);
    });
  });

  group('GiftSurface.listenSends', () {
    late _SendBloc bloc;
    const surface = GiftSurfaceImpl();

    setUp(() {
      bloc = _SendBloc();
      di.registerSingleton<GiftSendBloc>(bloc);
    });
    tearDown(() async => di.reset());

    Future<void> pump(
      WidgetTester tester, {
      required List<Map<String, Object?>> sent,
      List<String>? failed,
    }) =>
        tester.pumpWidget(MaterialApp(
          home: surface.listenSends(
            child: const Text('room'),
            onSent: sent.add,
            onFailed: failed?.add,
          ),
        ));

    testWidgets('each confirmed send reaches onSent once with message and wasBag',
        (tester) async {
      final sent = <Map<String, Object?>>[];
      await pump(tester, sent: sent);

      bloc.push(const GiftSendSuccess('a sent b', wasBag: true));
      await tester.pump();
      bloc.push(const GiftSendInProgress());
      bloc.push(const GiftSendSuccess('a sent c'));
      await tester.pump();

      expect(sent.map((e) => e['message']), ['a sent b', 'a sent c']);
      expect(sent.map((e) => e['wasBag']), [true, false]);
      expect(find.text('room'), findsOneWidget);
      // listening only: the room draws its own gift layer
      expect(find.byType(GiftDisplayStack), findsNothing);
    });

    testWidgets('a failure reaches onFailed with the error and never onSent',
        (tester) async {
      final sent = <Map<String, Object?>>[];
      final failed = <String>[];
      await pump(tester, sent: sent, failed: failed);

      bloc.push(const GiftSendFailure('not enough coins'));
      await tester.pump();

      expect(failed, ['not enough coins']);
      expect(sent, isEmpty);
    });

    testWidgets('no onFailed is fine', (tester) async {
      final sent = <Map<String, Object?>>[];
      await pump(tester, sent: sent);
      bloc.push(const GiftSendFailure('x'));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('with no gift feature the listener is just the child', (tester) async {
    var called = false;
    await tester.pumpWidget(MaterialApp(
      home: Places.entry('gift.listen', 'gift') == null
          ? const Text('room')
          : PlaceView('gift.listen', id: 'gift', args: {
              'child': const Text('room'),
              'onSent': (Map<String, Object?> _) => called = true,
            }),
    ));
    expect(find.text('room'), findsOneWidget);
    expect(called, isFalse);
  });
}

class _SendBloc extends GiftSendBloc {
  void push(GiftSendState s) => emit(s);
}

class _FeedTransport implements GiftTransport {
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

class _SilentStoreBloc extends MyStoreBloc {
  _SilentStoreBloc() : super(getMyStoreUseCase: _UnusedStoreUC());
  @override
  void add(BaseMyStoreEvent event) {}
}

class _UnusedStoreUC implements MyStoreUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}
