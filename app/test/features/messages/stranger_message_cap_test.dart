import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/remote_settings_listeners.dart';
import 'package:general/src/features/messages/messages_module.dart';
import 'package:general/src/features/messages/stranger_message_cap.dart';
import 'package:get_it/get_it.dart';

/// The number of messages a person may send to someone who is not a friend is the administrator's (panel: Chat settings), not a number
/// in the app: the app settings carry it, the module listens, the page stops the sender at it.
void main() {
  tearDown(() {
    StrangerMessageCap.resetForTest();
    RemoteSettings.clear();
  });

  test('until the app settings are read the app stops nobody: the server holds the number and answers when it is reached', () {
    expect(StrangerMessageCap.reached(0), isFalse);
    expect(StrangerMessageCap.reached(3), isFalse);
    expect(StrangerMessageCap.reached(500), isFalse);

    StrangerMessageCap.apply({'limit_chat_message_unlimited': false});
    expect(StrangerMessageCap.reached(500), isFalse, reason: 'a switch without the number is not the number');

    StrangerMessageCap.apply({'limit_chat_message': 'many'});
    expect(StrangerMessageCap.reached(500), isFalse, reason: 'an answer that is not a number is not read');

    StrangerMessageCap.apply({'limit_chat_message': 3});
    expect([StrangerMessageCap.reached(2), StrangerMessageCap.reached(3)], [false, true]);
  });

  test('a limit of zero stops every message to a stranger', () {
    StrangerMessageCap.apply({'limit_chat_message': 0, 'limit_chat_message_unlimited': false});

    expect(StrangerMessageCap.reached(0), isTrue);
  });

  test('the number and the no-limit switch of the app settings are the cap, and a bad answer changes nothing', () {
    StrangerMessageCap.apply({'limit_chat_message': 10, 'limit_chat_message_unlimited': false});
    expect([StrangerMessageCap.reached(9), StrangerMessageCap.reached(10)], [false, true]);

    StrangerMessageCap.apply({'limit_chat_message': 'many', 'limit_chat_message_unlimited': 'yes'});
    expect(StrangerMessageCap.max, 10);
    expect(StrangerMessageCap.unlimited, isFalse);

    StrangerMessageCap.apply({'limit_chat_message': 1});
    expect([StrangerMessageCap.reached(0), StrangerMessageCap.reached(1)], [false, true]);

    StrangerMessageCap.apply({'limit_chat_message_unlimited': true});
    expect(StrangerMessageCap.reached(500), isFalse, reason: 'no limit: the administrator turned the cap off');
  });

  test('the messages module follows the answer of the app settings', () {
    MessagesModule().registerDependencies(GetIt.asNewInstance());

    RemoteSettings.apply({'limit_chat_message': 7});

    expect(StrangerMessageCap.max, 7);
  });
}
