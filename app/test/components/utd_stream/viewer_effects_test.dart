import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/components/utd_stream/viewer_effects.dart';
import 'package:general/src/core/index.dart';

void main() {
  tearDown(() => MyDataModel.getInstance().clearInstance());

  test('on when the viewer has no effects settings at all', () {
    MyDataModel.fromJson({'id': 7});
    expect(ViewerEffects.showGift(), isTrue);
    expect(ViewerEffects.showAnnouncement(), isTrue);
  });

  test('off when the viewer switched them off', () {
    MyDataModel.fromJson({
      'id': 7,
      'change_room_effect': {'show_git': false, 'show_announcement': false, 'show_entrance': true},
    });
    expect(ViewerEffects.showGift(), isFalse);
    expect(ViewerEffects.showAnnouncement(), isFalse);
  });

  test('on when the viewer switched them on, each one on its own', () {
    MyDataModel.fromJson({
      'id': 7,
      'change_room_effect': {'show_git': true, 'show_announcement': false},
    });
    expect(ViewerEffects.showGift(), isTrue);
    expect(ViewerEffects.showAnnouncement(), isFalse);
  });
}
