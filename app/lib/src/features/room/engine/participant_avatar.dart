import 'package:general/src/components/utd_stream/users_cache.dart';

/// The picture of a person in a room: the room's attribute `avatar`, else the picture the device holds of that user ([UsersCache]); empty when neither.
/// The store frame of a person on a seat: the attribute `fr`, or null. The server writes "0" (or nothing) for a user who wears none, and that is no frame.
String? participantFrame(Map<String, String> attributes) {
  final frame = attributes['fr'];
  return frame == null || frame.isEmpty || frame == '0' ? null : frame;
}

String participantAvatar(Map<String, String> attributes, String userId) {
  final attr = attributes['avatar'];
  if (attr != null && attr.isNotEmpty) return attr;
  // [userId] is a realtime participant identity and may be empty or non-numeric: never int.parse it.
  final id = int.tryParse(userId);
  if (id == null) return '';
  return UsersCache().getUser(id)?.image ?? '';
}
