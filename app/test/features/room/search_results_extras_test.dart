import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/place_view.dart';
import 'package:general/src/features/user_search/data/model/search_model.dart';
import 'package:general/src/features/room/room_stage_places.dart';

void main() {
  test('a search keeps the users and whatever else the server sent, by its own key', () {
    final model = SearchModel.fromJson({
      'user': [
        {'id': 1, 'name': 'Mona'},
      ],
      'rooms': [
        {'id': 9},
      ],
      'other': 3,
    });
    expect(model.users, hasLength(1));
    expect(model.extras.keys, unorderedEquals(['rooms', 'other']));
  });

  test('the rooms section draws nothing when the answer carries no rooms', () {
    final builder = roomSearchResultsEntry.get<PlaceWidgetBuilder>('builder')!;
    // The context is never used on this path.
    final w = builder(_NoContext(), {'extras': const <String, Object?>{'other': 1}});
    expect(w, isA<SizedBox>());
  });
}

class _NoContext implements BuildContext {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}
