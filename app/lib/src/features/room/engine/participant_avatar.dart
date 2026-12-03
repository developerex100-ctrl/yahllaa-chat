import 'package:general/src/components/utd_stream/users_cache.dart';

/// The picture of a person in a room: the room's attribute `avatar`, else the picture the device holds of that user ([UsersCache]); empty when neither.
String participantAvatar(Map<String, String> attributes, String userId) {
  final attr = attributes['avatar'];
  if (attr != null && attr.isNotEmpty) return attr;
  // [userId] is a realtime participant identity and may be empty or non-numeric: never int.parse it.
  final id = int.tryParse(userId);
  if (id == null) return '';
  return UsersCache().getUser(id)?.image ?? '';
}
