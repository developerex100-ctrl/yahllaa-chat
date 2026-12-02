import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/presentation/component/seat_config/seat_presence_guard.dart';

/// Owner order 12-02: whoever left (the owner on seat 0 too) must come off the seat at once. The viewers list drops them from the connection
/// event; the seat came only from the server's seat push, so a late or lost push left the leaver's picture on the seat.
void main() {
  Widget host(StreamController<Iterable<String>> c, List<String> now, String user, {String? self}) => Directionality(
        textDirection: TextDirection.ltr,
        child: SeatPresenceGuard(
          userId: user,
          selfId: self,
          participants: () => now,
          changes: c.stream,
          occupied: () => const Text('OCCUPIED'),
          empty: () => const Text('EMPTY'),
        ),
      );

  testWidgets('the seat empties the moment its occupant leaves the participant list, with no seat push', (t) async {
    final c = StreamController<Iterable<String>>.broadcast();
    await t.pumpWidget(host(c, ['1', '2', '9'], '1', self: '9'));
    expect(find.text('OCCUPIED'), findsOneWidget);
    c.add(['2', '9']);
    await t.runAsync(() => Future<void>.delayed(Duration.zero));
    await t.pump();
    expect(find.text('EMPTY'), findsOneWidget);
    expect(find.text('OCCUPIED'), findsNothing);
    await c.close();
  });

  testWidgets('a seat still stays for someone who is in the list, and for me', (t) async {
    final c = StreamController<Iterable<String>>.broadcast();
    await t.pumpWidget(host(c, ['1', '2'], '2', self: '9'));
    expect(find.text('OCCUPIED'), findsOneWidget);
    await t.pumpWidget(host(c, ['1'], '9', self: '9'));
    expect(find.text('OCCUPIED'), findsOneWidget);
    await c.close();
  });

  testWidgets('a list not read yet hides nobody', (t) async {
    final c = StreamController<Iterable<String>>.broadcast();
    await t.pumpWidget(host(c, [], '1', self: '9'));
    expect(find.text('OCCUPIED'), findsOneWidget);
    await c.close();
  });
}
