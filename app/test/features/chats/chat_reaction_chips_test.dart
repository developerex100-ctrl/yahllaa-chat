// The chips under a message draw the same pictures the long-press picker offers (the reaction_askany assets), not system emoji;
// a chip is "mine" only when I made it.

import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/messages/domain/entities/messages_entity.dart';
import 'package:general/src/features/messages/presentation/messages/blocs/make_react/react_controller.dart';
import 'package:reaction_askany/models/emotions.dart';

void main() {
  UserReactEntity user(int id) => UserReactEntity(userId: id, userName: 'u', userImage: '');

  test('like and love chips carry their own asset picture', () {
    final e = MessagesEntity(reacts: [
      ReactEntity(react: 'like', userReact: user(1)),
      ReactEntity(react: 'love', userReact: user(2)),
    ]);
    final chips = ReactController.reactionsFor(e);
    expect(chips.map((c) => c.emoji), ['like', 'love']);
    final assets = chips.map((c) => ((c.glyph! as Image).image as AssetImage).assetName).toList();
    expect(assets, [Emotions.like.assetImage, Emotions.love.assetImage]);
    expect(assets[0], isNot(assets[1]));
  });

  test('the same reaction from two people is one chip with a count; mine only when I made it', () {
    final e = MessagesEntity(reacts: [
      ReactEntity(react: 'haha', userReact: user(1)),
      ReactEntity(react: 'haha', userReact: user(2)),
      ReactEntity(react: 'wow', userReact: user(3)),
    ]);
    final chips = ReactController.reactionsFor(e, myId: 2);
    expect(chips.length, 2);
    expect(chips[0].count, 2);
    expect(chips[0].mine, isTrue);
    expect(chips[1].mine, isFalse);
    expect(ReactController.reactionsFor(e).any((c) => c.mine), isFalse);
  });

  test('the shell no longer keeps a system-emoji table', () {
    final src = File('lib/src/features/messages/presentation/messages/view/widgets/message_shell.dart').readAsStringSync();
    expect(src, isNot(contains('_reactionGlyphs')));
    expect(src, contains('ReactController.reactionsFor'));
  });
}
