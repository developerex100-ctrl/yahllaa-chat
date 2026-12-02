import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/gift/domain/gift_lucky_port.dart';
import 'package:general/src/features/gift/domain/gift_transport.dart';

class _Transport implements GiftTransport {
  _Transport(this.lucky);
  final bool lucky;
  @override
  bool get supportsLuckyGifts => lucky;
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Port implements GiftLuckyPort {
  int started = 0;
  @override
  Widget wrapSendErrors(Widget child) => Padding(padding: EdgeInsets.zero, child: child);
  @override
  Widget candy({required GiftTransport transport, required bool showData, required List<Color> gradientColors}) => const SizedBox();
  @override
  void startCombo(GiftTransport transport) => started++;
  @override
  void endCombo() {}
}

/// The gift sheet offers lucky gifts only when the add-on is installed AND the
/// destination seats someone; without the add-on the sheet is just the child.
void main() {
  tearDown(GiftLucky.reset);

  test('no add-on: nothing is offered anywhere and the wrapper is the child itself', () {
    const child = SizedBox();
    expect(GiftLucky.installed, isFalse);
    expect(GiftLucky.offeredOn(_Transport(true)), isFalse);
    expect(identical(GiftLucky.wrapSendErrors(child), child), isTrue);
  });

  test('with the add-on: offered on a room-like transport, never on a moment or a reel', () {
    final port = _Port();
    GiftLucky.provide(port);

    expect(GiftLucky.offeredOn(_Transport(true)), isTrue);
    expect(GiftLucky.offeredOn(_Transport(false)), isFalse);
    expect(identical(GiftLucky.wrapSendErrors(const SizedBox()), const SizedBox()), isFalse);
  });
}
