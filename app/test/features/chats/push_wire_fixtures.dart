/// The `data` of the FCM message a person taps on, as the phone is handed it: every value a string, written the way the server writes it.
///
/// One token goes to Firebase at once (`FirebaseNotificationService::send_firebase_notification`): the `message-type` is a JSON string
/// (its quotes are part of it), and `data` and `user` are JSON strings too. More than one token in a chunk go through
/// `SendFirebaseNotificationJob`: the type as it is, and every key of `data` at the top level. The maps of one token are the bodies the
/// server tests pin (`ChatPushWireTest`, `GroupPushWireTest`, `ChannelPushWireTest`); a change of the server's shape is a change here.
library;

/// A private message for one person.
const Map<String, String> directMessageWire = {
  'click_action': 'FLUTTER_NOTIFICATION_CLICK',
  'message-type': '"chat-message"',
  'data': '{"chat_room_id":"5","tag":"chat_user_1","notification_type":"chat.message"}',
  'notification_type': 'chat.message',
  'user': '{"user_id":1,"name":"Sama","uid":"1","image":null}',
};

/// A group message for a chunk of one member: no sender, `user` is an empty list.
const Map<String, String> groupMessageToOneWire = {
  'click_action': 'FLUTTER_NOTIFICATION_CLICK',
  'message-type': '"chat-group-message"',
  'data': '{"chat_room_id":"12","group_id":"7"}',
  'user': '[]',
};

/// A group message for a chunk of several members.
const Map<String, String> groupMessageToManyWire = {
  'click_action': 'FLUTTER_NOTIFICATION_CLICK',
  'message-type': 'chat-group-message',
  'action': '',
  'type': '',
  'id': '',
  'notification_type': 'user_notification',
  'chat_room_id': '12',
  'group_id': '7',
};

/// A channel message for a chunk of one follower.
const Map<String, String> channelMessageToOneWire = {
  'click_action': 'FLUTTER_NOTIFICATION_CLICK',
  'message-type': '"chat-channel-message"',
  'data': '{"chat_room_id":"34","channel_id":"3"}',
  'user': '[]',
};

/// A channel message for a chunk of several followers.
const Map<String, String> channelMessageToManyWire = {
  'click_action': 'FLUTTER_NOTIFICATION_CLICK',
  'message-type': 'chat-channel-message',
  'action': '',
  'type': '',
  'id': '',
  'notification_type': 'user_notification',
  'chat_room_id': '34',
  'channel_id': '3',
};

/// What a server sent before it named the conversation: the alert names the kind of the message and nothing opens by it.
const Map<String, String> aKindOfMessageWire = {
  'click_action': 'FLUTTER_NOTIFICATION_CLICK',
  'message-type': '"text"',
  'data': '{"chat_room_id":"5","tag":"chat_user_1"}',
  'user': '{"user_id":1,"name":"Sama","uid":"1","image":null}',
};
