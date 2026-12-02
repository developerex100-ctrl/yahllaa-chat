import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/ranking/presentation/rank_boards.dart';

PlaceEntry reg(String id, int order, {String? feature}) => PlaceEntry(
  id: id,
  order: order,
  feature: feature,
  data: {
    'titleKey': 'title_$id',
    'builder': (BuildContext _, Map<String, Object?> __) => const SizedBox(),
  },
);

/// The `ranking.tab` place, as these tests register into it.
class _Tabs {
  _Tabs register(PlaceEntry e) {
    Places.register('ranking.tab', e);
    return this;
  }

  void clear() => Places.clear();
}

final rankingTabs = _Tabs();

List<String> ids({bool withShared = true}) =>
    resolveRankBoards(withShared: withShared).map((b) => b.id).toList();

void main() {
  tearDown(() {
    rankingTabs.clear();
    AppFeatures.reset();
  });

  test('nothing registered: only the four boards this feature owns', () {
    expect(ids(), ['wealth', 'charm', 'games', 'lucky']);
  });

  test('agency and another board registered: the board of another feature comes last with no style slot of its own', () {
    rankingTabs
      ..register(reg('extra', 100))
      ..register(reg('agency', 50));
    expect(ids(), ['wealth', 'charm', 'games', 'agency', 'lucky', 'extra']);
    expect(resolveRankBoards().map((b) => b.legacyIndex), [1, 2, 3, 4, 5, -1]);
  });

  test('old theme never drew the boards other features register', () {
    rankingTabs
      ..register(reg('extra', 100))
      ..register(reg('agency', 50));
    expect(ids(withShared: false), ['wealth', 'charm', 'games', 'agency', 'lucky']);
  });

  test('a registered board replaces the built-in one, once, with its body', () {
    rankingTabs.register(reg('extra', 100, feature: 'extra'));
    final boards = resolveRankBoards();
    expect(boards.where((b) => b.id == 'extra'), hasLength(1));
    expect(boards.last.id, 'extra');
    expect(boards.last.registered, isNotNull);
    expect(boards.last.titleKey, 'title_extra');
  });

  test('a registered board whose feature the server closed disappears', () {
    rankingTabs
      ..register(reg('extra', 100, feature: 'extra'))
      ..register(reg('agency', 50, feature: 'agencies'));
    AppFeatures.applyFromJson({
      'extra': {'enabled': false},
    });
    expect(ids(), isNot(contains('extra')));
    expect(ids(), contains('agency'));
  });

  test('a board with no built-in style is added with no style slot', () {
    rankingTabs.register(reg('family', 80, feature: 'family'));
    final boards = resolveRankBoards();
    expect(
      boards.map((b) => b.id).toList().indexOf('family'),
      boards.length - 1,
    );
    expect(boards.last.legacyIndex, -1);
  });
}
