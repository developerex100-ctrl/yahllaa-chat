import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/payment_gateways/agency_wallet/agency_wallet_models.dart';

void main() {
  group('the answers of the agency wallet endpoints', () {
    test('a package keeps every figure as the text the server sent, up to 9e15 coins', () {
      final p = TopupProduct.fromJson({'id': 7, 'coins': '9000000000000000', 'usd': '500.00', 'discount_percent': '10.00', 'usd_due': '450.00'});

      expect(p.coins, '9000000000000000');
      expect(p.usdDue, '450.00');
      expect(p.hasDiscount, isTrue);
      expect(TopupProduct.fromJson({'id': 1, 'coins': '5', 'usd': '1.00', 'discount_percent': null, 'usd_due': '1.00'}).hasDiscount, isFalse);
      expect(TopupProduct.fromJson({'id': 1, 'coins': '5', 'usd': '1.00', 'discount_percent': '0.00', 'usd_due': '1.00'}).hasDiscount, isFalse);
    });

    test('the transfer details are plain text: markup stays as the characters it is', () {
      final m = TopupMethod.fromJson({'id': 1, 'title': 'Bank', 'photo': null, 'description': 'IBAN 123\n<b>x</b>'});

      expect(m.details, 'IBAN 123\n<b>x</b>');
      expect(m.photo, '');
    });

    test('a request reads its state and an unknown state is pending, never approved', () {
      expect(TopupRequest.fromJson({'id': 1, 'coins': '1', 'usd': '1', 'usd_due': '1', 'status': 'approved', 'created_at': 'x'}).status, RequestStatus.approved);
      expect(TopupRequest.fromJson({'id': 1, 'coins': '1', 'usd': '1', 'usd_due': '1', 'status': 'rejected', 'reject_reason': 'no money', 'created_at': 'x'}).rejectReason, 'no money');
      expect(TopupRequest.fromJson({'id': 1, 'coins': '1', 'usd': '1', 'usd_due': '1', 'status': 'surprise', 'created_at': 'x'}).status, RequestStatus.pending);
      expect(TopupRequest.listFrom('not a list'), isEmpty);
    });

    test('a withdraw method carries its fields and limits', () {
      final m = WithdrawMethod.fromJson({
        'id': 3,
        'name': 'Bank',
        'image': null,
        'fee_percent': '10.00',
        'min_amount': '5.00',
        'max_amount': null,
        'instructions': '',
        'fields': [
          {'id': 9, 'name': 'Account', 'type': 'number', 'required': true},
          {'id': 10, 'name': 'Note', 'type': 'text', 'required': false},
        ],
      });

      expect(m.image, isNull);
      expect(m.maxAmount, isNull);
      expect(m.fields.map((f) => f.name), ['Account', 'Note']);
      expect(m.fields.first.isNumber, isTrue);
      expect(m.fields.last.required, isFalse);
    });

    test('a typed ID can be two things: both come back, a person is a circle and an agency a square', () {
      final matches = ResolveMatch.listFrom({
        'kind': 'many',
        'matches': [
          {'kind': 'user', 'name': 'Ahmed', 'image': '', 'ref': '41'},
          {'kind': 'agency', 'name': 'QA agency', 'image': '', 'ref': '7', 'frozen': true},
          {'kind': 'alien', 'name': 'x', 'image': '', 'ref': '1'},
        ],
      });

      expect(matches.map((m) => m.kind), [ResolveKind.user, ResolveKind.agency]);
      expect(matches.first.person, isTrue);
      expect(matches.last.person, isFalse);
      expect(matches.last.frozen, isTrue);
      expect(ResolveMatch.listFrom(null), isEmpty);
    });

    test('the figures of the home and a page of movements', () {
      final stats = AgencyStats.fromJson({
        'transfers': {'count': 2, 'coins': '500'},
        'topups_in': {'count': 1, 'coins': '5000'},
        'pending': {
          'topups': {'count': 3, 'coins': '30'},
          'withdrawals': {'count': 1, 'coins': '10'}
        },
        'withdrawn': {'coins': '77'},
        'series': ['0', '10', '9000000000000000'],
      });
      expect(stats.series, [0, 10, 9000000000000000], reason: 'a slice up to 9e15 is exact');
      expect(stats.transfers.coins, '500');
      expect(stats.pendingTopups.count, 3);
      expect(stats.withdrawn, '77');
      expect(AgencyStats.fromJson(const {}).transfers.count, 0);

      final page = ActivityPage.fromJson({
        'items': [
          {'kind': 'transfer', 'id': 5, 'coins': '10', 'usd': null, 'status': 'approved', 'at': 'x', 'counterparty': {'name': 'Ahmed', 'image': '', 'shape': 'circle'}},
          {'kind': 'withdraw', 'id': 6, 'coins': '20', 'usd': '1.00', 'status': 'pending', 'at': 'y', 'counterparty': {'name': 'Bank', 'image': '', 'shape': 'square'}},
        ],
        'next': 'abc',
      });
      expect(page.items.map((i) => i.kind), [ActivityKind.transfer, ActivityKind.withdraw]);
      expect(page.items.first.square, isFalse);
      expect(page.items.last.square, isTrue);
      expect(page.next, 'abc');
      expect(ActivityPage.fromJson({'items': [], 'next': null}).next, isNull);
    });
  });
}
