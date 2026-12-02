import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart' show di;
import 'package:general/src/features/moment/moment.dart';
import 'package:general/src/features/moment/presentation/moment_share.dart';
// ignore: depend_on_referenced_packages
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';

import 'moment_walk_harness.dart';

/// A share is told to the server (POST moment/{id}/share) only when the person really shared. The sheet is stood in for by the platform
/// the share button talks to, which answers with the status the test names.
class _Sheet extends SharePlatform {
  ShareResultStatus status = ShareResultStatus.success;
  int opened = 0;

  @override
  Future<ShareResult> share(ShareParams params) async {
    opened++;
    return ShareResult('', status);
  }
}

void main() {
  // SharePlus keeps the platform it first met, so the one stand-in is put in once and told what to answer in each test
  final sheet = _Sheet();
  setUpAll(() => SharePlatform.instance = sheet);
  setUp(() {
    walkSetUp();
    sheet
      ..status = ShareResultStatus.success
      ..opened = 0;
  });
  tearDown(walkTearDown);

  List<String> shares() => sent.where((s) => s.method == 'POST' && s.path.endsWith('/share')).map((s) => s.path).toList();

  Future<bool> share(int id) => shareMoment(source: di<MomentBloc>().feedSource, momentId: id, link: Uri.parse('https://example.test/m'), subject: 'x');

  test('the share goes to moment/{id}/share, with the moment\'s own id', () async {
    di<MomentBloc>().feedSource.recordShare(41);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(shares(), ['/moment/41/share']);
    expect(sent.single.method, 'POST');
  });

  test('a share that went out is told to the server once', () async {
    sheet.status = ShareResultStatus.success;

    expect(await share(7), isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(sheet.opened, 1);
    expect(shares(), ['/moment/7/share']);
  });

  test('a sheet closed with nothing shared (dismissed) is not a share: nothing is sent', () async {
    sheet.status = ShareResultStatus.dismissed;

    expect(await share(7), isFalse);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(sheet.opened, 1, reason: 'the sheet did open');
    expect(shares(), isEmpty);
  });

  test('a share whose result the platform cannot tell (unavailable) still counts, as the person did open the sheet to share', () async {
    sheet.status = ShareResultStatus.unavailable;

    expect(await share(9), isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(shares(), ['/moment/9/share']);
  });

  // the three share buttons (the feed card, the profile list's card, the moment screen) all go through shareMoment: none opens the sheet or tells the server by itself,
  // so none can count a dismissed sheet; and each hands it the id of the moment it is on (the card's own moment, not another and not 0)
  for (final (file, id) in [
    ('lib/src/features/moment/presentation/view/widgets/moment_feed_card.dart', 'widget.moment.momentId'),
    ('lib/src/features/moment/presentation/view/widgets/moment_item.dart', 'moment.momentId'),
    ('lib/src/features/moment/presentation/view/component/moment_content/moment_content_screen.dart', 'widget.momentId'),
  ]) {
    test('${file.split('/').last} shares through shareMoment and nothing else', () {
      final text = File(file).readAsStringSync();

      expect(text, contains('shareMoment('));
      expect(text, isNot(contains('SharePlus')));
      expect(text, isNot(contains('recordShare')));
      expect(text, isNot(contains('ShareResultStatus')));
    });

    test('${file.split('/').last} hands shareMoment the id of its own moment ($id)', () {
      final text = File(file).readAsStringSync();
      final call = RegExp(r'await shareMoment\((.*?)\);', dotAll: true).firstMatch(text)?.group(1);

      expect(call, isNotNull, reason: 'the share call');
      expect(RegExp(r'momentId:\s*([^,]+),').firstMatch(call!)?.group(1)?.trim(), id);
      expect(RegExp(r'shareMoment\(').allMatches(text), hasLength(1), reason: 'one share call in the file');
    });
  }
}
