import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/chats/common/message_content_type.dart';
import 'package:general/src/features/gift/api.dart';
import 'package:general/src/features/gift/data/gift_data.dart';
import 'package:general/src/features/gift/data/model/send_gift_model.dart';
import 'package:general/src/features/gift/domain/gift_repository.dart';
import 'package:general/src/features/gift/gift_send_parameter.dart';
import 'package:general/src/features/gift/presentation/gift_surface_impl.dart';
import 'package:general/src/features/gift/presentation/messages/gift_card_message.dart';

/// A gift in a one-to-one conversation: the server writes a card of type `gift`, the chat draws it through the renderer the gifts
/// registered, and a place that knows no gift type sends through `gift.send_at`.
class _Repo extends Fake implements GiftRepository {}

class _Uc extends SendGiftUC {
  _Uc(this.answer) : super(_Repo());
  final ResultFuture<BaseResponse<SendGiftModel>> Function(GiftParameter) answer;
  final calls = <GiftParameter>[];
  @override
  ResultFuture<BaseResponse<SendGiftModel>> call(GiftParameter params) {
    calls.add(params);
    return answer(params);
  }
}

void main() {
  tearDown(() async {
    Places.clear();
    await di.reset();
  });

  Widget app(Widget child) => ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(home: Scaffold(body: child)),
      );

  group('the card', () {
    testWidgets('shows the gift name and how many were sent', (tester) async {
      await tester.pumpWidget(app(GiftCardMessage(view: {
        'isMine': true,
        'body': '{"gift_id":7,"name":"Rose","img":"","num":3}',
      })));

      expect(find.byKey(const ValueKey('gift_card_message')), findsOneWidget);
      expect(find.text('Rose  x3'), findsOneWidget);
    });

    testWidgets('a payload it cannot read draws a card instead of throwing', (tester) async {
      await tester.pumpWidget(app(GiftCardMessage(view: {'isMine': false, 'body': 'not json'})));

      expect(find.byKey(const ValueKey('gift_card_message')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('parse reads the name, picture and count; a missing count is one', () {
      final d = GiftCardMessage.parse('{"name":"Rose","img":"a.png"}');
      expect([d.name, d.image, d.count], ['Rose', 'a.png', 1]);
    });

    test('the renderer is the one the chat looks up for type gift and is stored under its own number', () {
      Places.register('chat.message_renderers', giftCardRenderer);

      expect(Places.entry('chat.message_renderers', 'gift'), isNotNull);
      final type = MessageContentType.fromWire('gift');
      expect(type, isNot(MessageContentType.unsupported));
      expect(type.id, GiftCardMessage.dbId);
      expect(type.listWire, 'gift');
      expect(type.bodyIsPayload, isTrue);
    });
  });

  group('gift.send_at', () {
    test('a send for a place names the place and the receiver, as the general send', () async {
      final uc = _Uc((_) async => const Right(BaseResponse<SendGiftModel>(success: true, message: 'sent', data: null)));
      di.registerSingleton<SendGiftUC>(uc);
      GiftSurfaceImpl.register();

      final answer = await sendGiftAtAnswer({'place': 'chat', 'placeId': '31', 'giftId': '77', 'count': '2', 'toUid': '5', 'isBag': true});

      expect(answer, {'message': 'sent'});
      final p = uc.calls.single;
      expect([p.place, p.placeId, p.id, p.num, p.toUid, p.giftType], ['chat', '31', '77', '2', '5', 'bag']);
    });

    test('a refusal comes back as a failure and never throws', () async {
      di.registerSingleton<SendGiftUC>(_Uc((_) async => const Left(NetworkExceptions())));
      GiftSurfaceImpl.register();

      final answer = await sendGiftAtAnswer({'place': 'chat', 'placeId': '31', 'giftId': '77', 'count': '1', 'toUid': '5'});

      expect(answer['failure'], isA<NetworkExceptions>());
    });

    test('without the gifts installed nothing is sent', () async {
      final uc = _Uc((_) async => const Right(BaseResponse<SendGiftModel>(success: true, message: 'sent', data: null)));
      di.registerSingleton<SendGiftUC>(uc);

      final answer = await sendGiftAtAnswer({'place': 'chat', 'placeId': '31', 'giftId': '77', 'count': '1', 'toUid': '5'});

      expect(answer['failure'], isNotNull);
      expect(uc.calls, isEmpty);
    });
  });
}
