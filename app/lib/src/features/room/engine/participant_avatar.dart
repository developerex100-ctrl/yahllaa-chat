import 'package:general/src/components/utd_stream/users_cache.dart';

/// The picture of a person in a room: the room's attribute `avatar`, else the picture the device holds of that user ([UsersCache]); empty when neither.
/// The store frame of a person on a seat: the attribute `fr`, or null. The server writes "0" (or nothing) for a user who wears none, and that is no frame.
String? participantFrame(Map<String, String> attributes, [String? userId]) {
  final frame = attributes['fr'];
  if (frame != null && frame.isNotEmpty && frame != '0') return frame;
  // The engine drops `fr` when a person moves to another seat, so the frame
  // vanished on the move. Fall back to the frame the device holds for that
  // user, exactly as [participantAvatar] does for the picture.
  final id = int.tryParse(userId ?? '');
  if (id == null) return null;
  final cached = UsersCache().getUser(id)?.frame;
  return cached == null || cached.isEmpty || cached == '0' ? null : cached;
}

/// The type of the frame on a seat (`frt`: svga, pag, image), or the one the
/// device holds for that user when the engine sent none after a seat move.
String? participantFrameType(Map<String, String> attributes, [String? userId]) {
  final type = attributes['frt'];
  if (type != null && type.isNotEmpty) return type;
  final id = int.tryParse(userId ?? '');
  return id == null ? null : UsersCache().getUser(id)?.frameType;
}

String participantAvatar(Map<String, String> attributes, String userId) {
  final attr = attributes['avatar'];
  if (attr != null && attr.isNotEmpty) return attr;
  // [userId] is a realtime participant identity and may be empty or non-numeric: never int.parse it.
  final id = int.tryParse(userId);
  if (id == null) return '';
  return UsersCache().getUser(id)?.image ?? '';
}
