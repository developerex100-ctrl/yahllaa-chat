import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/moment/moment.dart';

import 'moment_walk_harness.dart';

// An accepted gift adds its number to the moment wherever the bloc keeps it (the feed, the search results, a profile's moments), and the
// kit's post card draws an end action even when the post has no like, comment, share or views.
class _Bloc extends MomentBloc {
  _Bloc()
      : super(
          feedSource: di<MomentBloc>().feedSource,
          fetchMomentUseCase: di<MomentBloc>().fetchMomentUseCase,
          addMomentUseCase: di<MomentBloc>().addMomentUseCase,
          deleteMomentUseCase: di<MomentBloc>().deleteMomentUseCase,
          likeMomentUseCase: di<MomentBloc>().likeMomentUseCase,
          reportMomentUC: di<MomentBloc>().reportMomentUC,
        );
  void seed(MomentStates s) => emit(s);
}

void main() {
  setUp(walkSetUp);
  tearDown(walkTearDown);

  MomentEntity moment(int id) => MomentModel.fromJson(serverMoment(id: id));

  test('the number lands on the moment in the feed, the search results and my moments, and on no other moment', () async {
    final bloc = _Bloc();
    bloc.seed(bloc.state.copyWith(moments: [moment(5), moment(6)], searchMoments: [moment(5), moment(6)], myMoments: [moment(5), moment(6)]));
    bloc.add(const UpdateGiftsCountEvent(momentId: 5, giftsCount: 4));
    await Future<void>.delayed(Duration.zero);
    for (final list in [bloc.state.moments, bloc.state.searchMoments, bloc.state.myMoments]) {
      expect(list.firstWhere((m) => m.momentId == 5).giftsCount, 4);
      expect(list.firstWhere((m) => m.momentId == 6).giftsCount, 0);
    }
  });

  testWidgets('a post with only an end action still draws it', (tester) async {
    await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(
            home: Scaffold(
                body: SingleChildScrollView(
                    child: const AppFeedPostCard(publisherName: 'Ahmed', endAction: Text('END', key: ValueKey('only_end'))))))));
    expect(find.byKey(const ValueKey('only_end')), findsOneWidget);
    expect(find.byKey(const ValueKey('feed_post_like')), findsOneWidget);
  });
}
