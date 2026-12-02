import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/base_repository.dart';
import 'package:general/src/core/base/base_response.dart';
import 'package:general/src/core/constants/enums.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/levels/bloc/levels_bloc/levels_bloc.dart';
import 'package:general/src/features/levels/bloc/levels_bloc/levels_event.dart';
import 'package:general/src/features/levels/bloc/levels_bloc/levels_state.dart';
import 'package:general/src/features/levels/data/level_model.dart';
import 'package:general/src/features/levels/data/levels_badges_model.dart';
import 'package:general/src/features/levels/data/user_levels_model.dart';
import 'package:general/src/features/levels/domain/level_badges_entity.dart';
import 'package:general/src/features/levels/domain/levels_badges_uc.dart';
import 'package:general/src/features/levels/domain/user_levels_uc.dart';
import 'package:general/src/features/levels/view/level_page.dart';
import 'package:get_it/get_it.dart';
import 'package:hive/hive.dart';

class _FailBadges implements LevelsBadgesUc {
  _FailBadges(this.error);
  final NetworkExceptions error;
  @override
  dynamic noSuchMethod(Invocation i) => null;
  @override
  ResultFuture<BaseResponse<BadgesModel>> call() async => Left(error);
}

class _FailUser implements UserLevelsUc {
  _FailUser(this.error);
  final NetworkExceptions error;
  @override
  dynamic noSuchMethod(Invocation i) => null;
  @override
  ResultFuture<BaseResponse<UserLevelsModel>> call() async => Left(error);
}


/// Keeps the events the page sends and answers none of them (no network).
class _RecordingBloc extends LevelBloc {
  _RecordingBloc()
      : super(
          levelsBadgesUc: _FailBadges(const UnexpectedError()),
          userLevelUc: _FailUser(const UnexpectedError()),
        );
  final events = <LevelsEvent>[];
  void show(AllLevelsState s) => emit(s);
  @override
  void add(LevelsEvent event) => events.add(event);
}

void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('levels_net').path));
  tearDown(() async => GetIt.instance.reset());

  for (final error in <NetworkExceptions>[const NoInternetConnection(), const UnexpectedError()]) {
    test('a failed levels request ends the loading state (${error.runtimeType}), it never spins forever', () async {
      final bloc = LevelBloc(
        levelsBadgesUc: _FailBadges(error),
        userLevelUc: _FailUser(error),
      );
      expect(bloc.state.levelsBadgesRequest, RequestState.loading);
      bloc.add(const GetLevelsBadges());
      bloc.add(GetUserLevels());
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final expected = error is NoInternetConnection ? RequestState.offline : RequestState.error;
      expect(bloc.state.levelsBadgesRequest, expected);
      expect(bloc.state.userLevelsRequest, expected);
      await bloc.close();
    });
  }

  testWidgets('a saved session with old level data: opening the page asks the server again and a failed answer does not leave it loading',
      (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 760);
    addTearDown(t.view.reset);
    final bloc = _RecordingBloc();
    GetIt.instance.registerSingleton<LevelBloc>(bloc);
    // The old session left a loaded state with last week's badges.
    bloc.show(const AllLevelsState(
      levelsBadgesRequest: RequestState.loaded,
      levelsBadges: BadgesEntity(sender: [LevelBadgesEntity(minlevel: 1, maxlevel: 3, badge: '')]),
    ));
    await t.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => const MaterialApp(home: LevelPage()),
    ));
    await t.pump(const Duration(milliseconds: 300));
    expect(bloc.events.whereType<GetLevelsBadges>(), isNotEmpty, reason: 'the page must refetch, not trust the saved data');
    expect(bloc.events.whereType<GetUserLevels>(), isNotEmpty);
    // The refetch fails: the page leaves loading (error) and does not throw.
    bloc.show(bloc.state.copyWith(levelsBadgesRequest: RequestState.error));
    await t.pump(const Duration(milliseconds: 300));
    expect(t.takeException(), isNull);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  test('the two ladders (wealth and charm) read exactly the keys the server sends, with the same meaning', () {
    // Keys and values as GET user-levels (Modules/Levels/Support/LevelCenter.php) returns them; the page reads the levels and what is left, not the next step's exp.
    final m = LevelModel.fromJson(const {
      'sender_num': 250,
      'sender_level': 3,
      'next_sender_num': 300,
      'next_sender_level': 4,
      'sender_per': 0.5,
      'sender_rem': 50,
      'sender_img': 'https://x/s.png',
      'remaining_to_next_level': 50.0,
      'receiver_num': 90,
      'receiver_level': 2,
      'next_receiver_num': 120,
      'next_receiver_level': 3,
      'receiver_per': 0.75,
      'receiver_rem': 30,
      'receiver_img': 'https://x/r.png',
    });
    expect([m.senderNum, m.senderLevel, m.nextSenderLevel, m.senderPer, m.remSenderLevel, m.senderRemining],
        [250, 3, 4, 0.5, 50, 50.0]);
    expect([m.reciverNum, m.reciverLevel, m.nextReciverLevel, m.reciverPer, m.remReceiverLevel],
        [90, 2, 3, 0.75, 30]);
    expect([m.senderImage, m.receiverImage], ['https://x/s.png', 'https://x/r.png']);
  });

  test('the gift_level object of the user-levels answer is the wealth and charm model', () {
    final u = UserLevelsModel.fromJson(const {
      'gift_level': {'sender_level': 5, 'receiver_level': 6, 'sender_per': 1.0, 'receiver_per': 0.0},
    });
    expect(u.level!.senderLevel, 5);
    expect(u.level!.reciverLevel, 6);
    expect(u.level!.senderPer, 1.0);
    expect(u.level!.reciverPer, 0.0);
  });

  test('an answer of an old server that still sends room_level is read without it (the card has no room ladder)', () {
    final u = UserLevelsModel.fromJson(const {
      'room_level': {
        'current_level': 3,
        'current_exp': 1200,
        'current_img': 'https://x/r3.png',
        'next_level': 4,
        'next_exp': 2000,
        'next_img': 'https://x/r4.png',
        'remaining': 800,
        'progress': 40,
      },
    });
    expect(u.props, [null, null]);
  });
}
