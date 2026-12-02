import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/presentation/component/profile/widgets/room_profile_identity.dart';
import 'package:general/src/components/utd_stream/user_in_room_model.dart';

void main() {
  test('the small profile\'s identity subject carries the user\'s name and picture (the CP card draws them)', () {
    final user = UserInRoomModel(id: 7, name: 'Mona', image: 'https://c/m.png');

    final subject = roomProfileSubject(user);

    expect(subject.name, 'Mona');
    expect(subject.image, 'https://c/m.png');
  });
}
