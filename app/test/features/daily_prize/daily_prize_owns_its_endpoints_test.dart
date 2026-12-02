import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The check-in names its two endpoints itself; the base's EndPoints and the
/// home repository no longer know the daily prize.
void main() {
  String read(String p) => File(p).readAsStringSync();

  test('the feature data source calls current-day and receive-daily-prize', () {
    final s = read(
        'lib/src/features/daily_prize/data/data_source/daily_prize_remote_data_source.dart');
    expect(s, contains("/current-day'"));
    expect(s, contains("/receive-daily-prize'"));
  });

  test('the base and home name no daily prize', () {
    for (final p in [
      'lib/src/core/constants/end_points.dart',
      'lib/src/core/constants/asset_manager.dart',
      'lib/src/features/user_search/data/data_source/user_search_remote_data_source.dart',
      'lib/src/features/user_search/data/repository_imp/user_search_repository_imp.dart',
      'lib/src/features/user_search/domain/repository/user_search_repository.dart',
      'lib/src/features/user_search/user_search.dart',
    ]) {
      final s = read(p);
      expect(s.contains(RegExp('DailyPrize|dailyPrize|daily_prize|receiveDailyPrize|currentDayPrize')), isFalse, reason: p);
    }
  });

  test('the picture belongs to the feature: its dialog reads DailyPrizeAssets and the file is there', () {
    final dialog = read('lib/src/features/daily_prize/presentation/view/daily_prize_dialog.dart');
    expect(dialog, contains('DailyPrizeAssets.dailyPrize'));
    expect(dialog, isNot(contains('AssetsManager.dailyPrize')));
    expect(read('lib/src/features/daily_prize/daily_prize_assets.dart'), contains('"lib/src/features/daily_prize/assets/icons/daily_prize.webp"'));
    expect(File('lib/src/features/daily_prize/assets/icons/daily_prize.webp').existsSync(), isTrue);
  });

  test('the words belong to the feature: the base keeps no check-in word and no check-in colour', () {
    final strings = read('lib/src/core/constants/string_manager.dart');
    expect(strings, isNot(contains('static const String checkIn ')));
    expect(strings, isNot(contains('static const String noGift ')));
    expect(read('lib/src/core/ui/color_manager.dart'), isNot(contains('dailyPrizeBackground')));
    final own = read('lib/src/features/daily_prize/daily_prize_strings.dart');
    expect(own, contains("checkIn = 'Daily check-in'"));
    expect(own, contains("'There is no gift available now, please try again later.'"));
  });

  test('the feature imports no other feature but the profile (a base component) and the ones its feature.yaml requires', () {
    final requires = RegExp(r'^requires:\s*\[([^\]]*)\]', multiLine: true)
        .firstMatch(File('lib/src/features/daily_prize/feature.yaml').readAsStringSync())!
        .group(1)!
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet();
    final offenders = <String>[];
    for (final f in Directory('lib/src/features/daily_prize').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      for (final line in f.readAsLinesSync()) {
        final m = RegExp(r"^import 'package:general/src/features/([a-z_0-9]+)/").firstMatch(line);
        if (m != null && m.group(1) != 'daily_prize' && m.group(1) != 'profile' && !requires.contains(m.group(1))) offenders.add('${f.path}: $line');
      }
    }
    expect(offenders, isEmpty);
  });
}
