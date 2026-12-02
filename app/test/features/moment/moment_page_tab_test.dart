import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/app_features.dart';
import 'package:general/src/features/moment/moment_page_tab.dart';

void main() {
  tearDown(() {
    momentPageTabs.clear();
    AppFeatures.reset();
  });

  Widget page(BuildContext _) => const SizedBox();

  test('no tab registered: the moments page has only its own tab', () {
    expect(momentPageTabs.visible(), isEmpty);
  });

  test('tabs come in order, and a closed feature loses its tab', () {
    momentPageTabs
      ..register(MomentPageTab(
          id: 'later', order: 20, labelKey: 'b', pageBuilder: page, feature: 'games'))
      ..register(MomentPageTab(id: 'first', order: 10, labelKey: 'a', pageBuilder: page));
    expect(momentPageTabs.visible().map((t) => t.id), ['first', 'later']);
    AppFeatures.applyFromJson({'games': {'enabled': false}});
    expect(momentPageTabs.visible().map((t) => t.id), ['first']);
  });

  test('onEntered reaches the feature that owns the tab', () {
    var entered = 0;
    momentPageTabs.register(MomentPageTab(
        id: 'meet', order: 1, labelKey: 'x', pageBuilder: page, onEntered: () => entered++));
    momentPageTabs.visible().single.onEntered?.call();
    expect(entered, 1);
  });
}
