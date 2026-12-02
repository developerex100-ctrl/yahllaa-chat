import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The asri visitor profile draws what features register in
/// userProfileSections (cp section, reels tab) and no longer imports them.
void main() {
  const base = 'lib/src/features/profile/presentation/visitor_profile/';
  String read(String p) => File('$base$p').readAsStringSync();

  test('profile page builds its extra tabs from userProfileSections', () {
    final src = read('screens/visitor_profile_page.dart');
    expect(src, contains('userProfileSections'));
    expect(src, isNot(contains('features/reels/')));
    expect(src, isNot(contains('GetReelsBloc')));
    expect(src, isNot(contains('_ReelsTab')));
    expect(src, isNot(contains('_MomentsTab')));
    expect(src, isNot(contains('features/moment/')));
    expect(src, isNot(contains('UserOnlineBloc')));
    expect(src, contains('chats.presence'));
  });

  test('header reads presence from the port, not the chat bloc', () {
    final src = read('widgets/visitor_profile_header.dart');
    expect(src, isNot(contains('UserOnlineBloc')));
    expect(src, isNot(contains('features/messages/')));
    expect(src, isNot(contains('features/cp/')));
    expect(src, contains('ProfileAvatarMarks'));
  });

  test('relation tab draws registered sections, not the cp card', () {
    final src = read('widgets/visitor_relation_tab.dart');
    expect(src, contains('userProfileSections'));
    expect(src, isNot(contains('features/cp/')));
    expect(src, isNot(contains('VisitorCpCard')));
    expect(File('${base}widgets/visitor_cp_card.dart').existsSync(),
        isFalse);
  });

  test('action bar opens the chat through the chats.open place', () {
    final src = read('widgets/visitor_action_bar.dart');
    expect(src, contains("'chats.open'"));
    expect(src, isNot(contains('features/chats/')));
  });
}
