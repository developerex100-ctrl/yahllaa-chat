
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/constants/constants_manager.dart';
import 'package:general/src/core/constants/end_points.dart';
import 'package:general/src/features/chats/data/invite_share.dart';

void main() {
  group('InviteShare.buildInviteLink', () {
    final savedAppUrl = ConstantsManager.appURL;

    tearDown(() => ConstantsManager.appURL = savedAppUrl);

    test('without an inviter falls back to the NEUTRAL build-configured URL',
        () {
      const neutralFallback = String.fromEnvironment(
        'APP_STORE_URL',
        defaultValue: EndPoints.domainURL,
      );

      ConstantsManager.appURL = '';
      final link = InviteShare.buildInviteLink();

      expect(link, neutralFallback);
      expect(link, isNot(contains('play.google.com')),
          reason: 'a per-client store listing must not live in the source');
      expect(link, isNot(contains('deeplink')));
    });

    test('without an inviter uses the admin-configured appURL when set', () {
      ConstantsManager.appURL = 'https://store.example/app';
      expect(InviteShare.buildInviteLink(), 'https://store.example/app');
    });

    test('with an inviter builds the verified profile deep link', () {
      final link = InviteShare.buildInviteLink(inviterUserId: '123');
      expect(link, '${EndPoints.domainURL}/deeplink?data=profile_123');
    });

    test('with an inviter the deep link ignores appURL so it opens the app', () {
      ConstantsManager.appURL = 'https://store.example/app';
      final link = InviteShare.buildInviteLink(inviterUserId: '99');
      expect(link, '${EndPoints.domainURL}/deeplink?data=profile_99');
    });

    test('a blank inviter id is treated as no inviter', () {
      ConstantsManager.appURL = 'https://store.example/app';
      expect(
        InviteShare.buildInviteLink(inviterUserId: '   '),
        'https://store.example/app',
      );
    });
  });

}
