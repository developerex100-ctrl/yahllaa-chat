import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/features/room/presentation/component/room_header/number_of_visitor/visitors_room_screen/visitors_room_screen.dart';

/// App wave5e #351 follow-up (E14): the visitors screen needs the user ids and nothing of the audio kit's participant,
/// so the live header (which only has the live kit's participants) opens it with ids and imports no audio kit.
void main() {
  test('the screen is built from ids', () {
    final screen = VisitorsRoomScreen(roomData: EnterRoomModel.fromJson(const {}), visitorIds: const ['4', '9']);
    expect(screen.visitorIds, ['4', '9']);
  });

  test('neither the screen nor the live header names the audio kit', () {
    for (final f in [
      'lib/src/features/room/presentation/component/room_header/number_of_visitor/visitors_room_screen/visitors_room_screen.dart',
      'lib/src/features/live/presentation/widgets/live_room_header.dart',
    ]) {
      expect(File(f).readAsStringSync().contains('utd_audio_room_kit'), isFalse, reason: f);
    }
  });
}
