// The bag fills what the profile reads (profile.avatar_overlay, profile.name_look) from the worn keys of the user, as plain maps.
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/user_fields.dart';
import 'package:general/src/features/mall/worn_look.dart';

typedef _Read = Map<String, Object?>? Function(UserExtras);

void main() {
  final frame = wornFrameEntry.get<_Read>('read')!;
  final name = wornNameLookEntry.get<_Read>('read')!;

  test('a worn frame is read as url and type', () {
    expect(frame(const UserExtras({'frame': 'f.svga', 'frame_type': 'svga'})), {'url': 'f.svga', 'type': 'svga'});
    expect(frame(const UserExtras({'frame': 'f.png'}))!['type'], '');
  });

  test('no frame worn reads nothing', () {
    expect(frame(const UserExtras({'frame': '  '})), isNull);
    expect(frame(UserExtras.none), isNull);
  });

  test('a worn coloured name is read as nameColor with no emblem and no grade', () {
    expect(name(const UserExtras({'has_color_name': true, 'color_name': '#FF0000'})),
        {'emblem': '', 'nameColor': '#FF0000', 'grade': 0});
  });

  test('a colour without the worn flag, or a flag without a colour, reads nothing', () {
    expect(name(const UserExtras({'has_color_name': false, 'color_name': '#FF0000'})), isNull);
    expect(name(const UserExtras({'has_color_name': true})), isNull);
  });
}
