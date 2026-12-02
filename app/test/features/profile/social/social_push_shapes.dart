// A push about people (a follow, a friend request, a visit) in the two shapes the server sends, built on the shapes of
// test/support/push_shapes.dart: the keys around the data are the server's own, and only the type and the data are the push's.
import '../../../support/push_shapes.dart';

const String _avatar = r'https:\/\/cdn.example.com\/avatars\/sama.png';

/// To one person: the type keeps its quotes (`"follow"`), and `data` is a JSON object inside a string.
Map<String, dynamic> pushToOnePerson(String type) => {
      ...typedOne,
      'message-type': '"$type"',
      'data': '{"image":"$_avatar","user_id":7}',
    };

/// To several people: the bare type, the keys of the data at the top level, and a `type` key that is always there and empty.
Map<String, dynamic> pushToSeveralPeople(String type) => {
      for (final entry in typedMany.entries)
        if (entry.key != 'item_id' && entry.key != 'tag' && entry.key != 'image') entry.key: entry.value,
      'message-type': type,
      'image': 'https://cdn.example.com/avatars/sama.png',
      'user_id': '7',
    };
