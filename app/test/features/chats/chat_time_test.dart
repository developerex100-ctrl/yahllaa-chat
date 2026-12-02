// The chat is fetched with the `tz` header: the server's labels and stamps are already on the device clock. They must reach the
// screen as they are, not shifted by the device offset a second time (the old reader took them for UTC).
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:general/src/core/utils/methods.dart';
import 'package:general/src/features/chats/common/relative_time.dart';

void main() {
  setUpAll(() => initializeDateFormatting('en'));

  test('a zoneless stamp of the notifications list keeps its wall clock', () {
    expect(ChatTime.label('2026-11-02 13:00:15', format: 'HH:mm'), '13:00');
  });

  test('the old reader moved the same stamp by the device offset (so this test sees a non-UTC zone)', () {
    final shifted = Methods.utcToLocal('2026-11-02 13:00:15', format: 'HH:mm');
    if (DateTime.now().timeZoneOffset != Duration.zero) {
      expect(shifted, isNot('13:00'));
    }
  });

  test('a stamp with a zone mark is moved to local', () {
    final local = DateTime.utc(2026, 11, 2, 12, 0).toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    expect(ChatTime.label('2026-11-02T12:00:00.000000Z', format: 'HH:mm'), '$hh:00');
  });

  test('the labels the server already wrote stay as they are', () {
    expect(ChatTime.label('2:47:35 PM'), '2:47:35 PM');
    expect(ChatTime.label('Yesterday'), 'Yesterday');
    expect(ChatTime.label('2026-10-25'), '2026-10-25');
    expect(ChatTime.label(''), '');
  });
}
