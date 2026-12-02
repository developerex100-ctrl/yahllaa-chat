import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/place_view.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/room/presentation/component/profile/component/second_card_body.dart';

PlaceEntry _row(String id, int order, [Map<String, Object?>? data]) => PlaceEntry(
      id: id,
      order: order,
      data: data ??
          {
            'builder': ((BuildContext c, Map<String, Object?> a) =>
                Text('$id:${a['userId']}:${(a['data'] as Map)['k']}')) as PlaceWidgetBuilder,
          },
    );

Future<List<Widget>> _read(WidgetTester t) async {
  late List<Widget> out;
  await t.pumpWidget(MaterialApp(
    home: Builder(builder: (c) {
      out = roomProfileRowWidgets(c, '7', const {'k': 'v'});
      return const SizedBox();
    }),
  ));
  return out;
}

void main() {
  setUp(() {
    Places.clearPlace(roomProfileRowPlace);
  });
  tearDown(() {
    Places.clearPlace(roomProfileRowPlace);
  });

  testWidgets('nobody fills the place: no rows', (t) async {
    expect(await _read(t), isEmpty);
  });

  testWidgets('place rows are built with plain args and ordered, ties by id', (t) async {
    Places.register(roomProfileRowPlace, _row('b', 20));
    Places.register(roomProfileRowPlace, _row('z', 10));
    Places.register(roomProfileRowPlace, _row('a', 20));
    final w = await _read(t);
    expect(w.map((e) => (e as Text).data), ['z:7:v', 'a:7:v', 'b:7:v']);
  });

  testWidgets('title/value row draws the text, empty value draws nothing', (t) async {
    Places.register(roomProfileRowPlace, _row('t', 1, {'title': 'Family', 'value': 'Lions'}));
    Places.register(roomProfileRowPlace, _row('e', 2, {'title': 'Family', 'value': ''}));
    final w = await _read(t);
    expect(w.length, 2);
    expect(w[1], isA<SizedBox>());
  });
}
