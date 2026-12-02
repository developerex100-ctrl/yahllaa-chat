import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart' show di;
import 'package:general/src/features/gift/presentation/send/gift_send_bloc.dart';
import 'package:general/src/features/moment/moment.dart';
import 'package:general/src/features/moment/domain/entities/moment_requests.dart';
import 'package:general/src/features/moment/presentation/moment_nav_tab.dart';
import 'package:general/src/features/moment/presentation/view/component/moment_content/moment_content_screen.dart';
import 'package:general/src/features/moment/presentation/view/component/moment_details/moment_details_screen.dart';
import 'package:general/src/features/moment/presentation/view/moment_page.dart';
import 'package:general/src/features/moment/presentation/view/widgets/moment_feed_card.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'moment_walk_harness.dart';

class _SendBloc extends GiftSendBloc {
  void push(GiftSendState s) => emit(s);
}

// Every mounted gift.host hears the one GiftSendBloc. A send must close the sheet once, and the screen that opened it (the viewer, the comments)
// must stay open over the feed. The fake host below listens exactly as GiftSurfaceImpl.host does (gift_surface_impl.dart).
void main() {
  setUpAll(loadWalkFonts);
  setUp(() {
    walkSetUp();
    MomentFeedCard.forgetSeen();
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
  });
  tearDown(walkTearDown);

  late _SendBloc bloc;
  final opened = <Map<String, Object?>>[];
  void install() {
    opened.clear();
    bloc = _SendBloc();
    di.registerSingleton<GiftSendBloc>(bloc);
    Places.register(
        'gift.open',
        PlaceEntry(id: 'gift', data: {
          'call': (Map<String, Object?> args) async {
            opened.add(args);
            await Navigator.of(args['context']! as BuildContext).push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('SHEET'))));
            return <String, Object?>{};
          },
        }));
    Places.register(
        'gift.host',
        PlaceEntry(id: 'gift', data: {
          'builder': (BuildContext context, Map<String, Object?> args) {
            final onSent = args['onSent'] as void Function(String)?;
            return Stack(children: [
              args['child'] as Widget,
              BlocListener<GiftSendBloc, GiftSendState>(
                bloc: bloc,
                listenWhen: (p, c) => p != c,
                listener: (context, state) {
                  if (state is GiftSendSuccess) onSent?.call(state.message);
                },
                child: const SizedBox(),
              ),
            ]);
          },
        }));
  }

  Future<void> pump3(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
  }

  Future<void> openFeed(WidgetTester tester, {int userId = 9}) async {
    answers['GET /moments/feed'] = feedAnswer([serverMoment(userId: userId, images: const ['a.jpg'])]);
    await pumpWalk(tester, const MomentPage());
    enterMomentTab();
    await settle(tester);
  }

  Future<void> openViewer(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('feed_post_media')));
    await tester.pump();
    await pump3(tester);
    expect(find.byType(MomentDetailstScreen), findsOneWidget);
  }

  testWidgets('a gift from the card closes the sheet and the feed stays', (tester) async {
    install();
    await openFeed(tester);
    await tester.tap(find.byKey(const ValueKey('moment_gift_button')));
    await pump3(tester);
    expect(find.text('SHEET'), findsOneWidget);
    bloc.push(const GiftSendSuccess('sent'));
    await pump3(tester);
    expect(find.text('SHEET'), findsNothing);
    expect(find.byType(MomentFeedCard), findsOneWidget);
  });

  testWidgets('a gift from the viewer over the feed closes the sheet only: the viewer stays open', (tester) async {
    install();
    await openFeed(tester);
    await openViewer(tester);
    await tester.tap(find.byKey(const ValueKey('moment_gift_button')).last);
    await pump3(tester);
    expect(find.text('SHEET'), findsOneWidget);
    bloc.push(const GiftSendSuccess('sent'));
    await pump3(tester);
    expect(find.text('SHEET'), findsNothing);
    expect(find.byType(MomentDetailstScreen), findsOneWidget, reason: 'the second host must not pop the viewer');
    expect(find.byType(MomentFeedCard), findsOneWidget);
  });

  testWidgets('a gift from the comments screen over the feed closes the sheet only: the comments stay open', (tester) async {
    install();
    answers['GET /moment/5/comment'] = <Object?>[];
    answers['GET /moment/5/like'] = <Object?>[];
    await openFeed(tester);
    final moment = di<MomentBloc>().state.moments.first;
    walkNav.currentState!.push(MaterialPageRoute<void>(
        builder: (_) => MomentContentScreen(momentId: 5, type: MomentType.popular, currentMoment: moment, currentMomentIndex: 0, momentBloc: di<MomentBloc>())));
    await tester.pump();
    await pump3(tester);
    expect(find.byType(MomentContentScreen), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('moment_content_gift')));
    await pump3(tester);
    expect(find.text('SHEET'), findsOneWidget);
    bloc.push(const GiftSendSuccess('sent'));
    await pump3(tester);
    expect(find.text('SHEET'), findsNothing);
    expect(find.byType(MomentContentScreen), findsOneWidget, reason: 'the feed host must not pop the comments screen');
  });

  testWidgets('a send nobody opened a sheet for closes nothing', (tester) async {
    install();
    await openFeed(tester);
    await openViewer(tester);
    bloc.push(const GiftSendSuccess('sent'));
    await pump3(tester);
    expect(find.byType(MomentDetailstScreen), findsOneWidget);
  });

  testWidgets('a sheet closed without a send gives up the claim: a later send from elsewhere closes nothing', (tester) async {
    install();
    await openFeed(tester);
    await tester.tap(find.byKey(const ValueKey('moment_gift_button')));
    await pump3(tester);
    expect(find.text('SHEET'), findsOneWidget);
    walkNav.currentState!.pop(); // dragged away: no send
    await pump3(tester);
    expect(find.text('SHEET'), findsNothing);
    walkNav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('OTHER'))));
    await pump3(tester);
    bloc.push(const GiftSendSuccess('sent from a chat'));
    await pump3(tester);
    expect(find.text('OTHER'), findsOneWidget, reason: 'the feed host must not pop a page that has nothing to do with the moment');
  });

  testWidgets('the viewer over the feed does not hide the feed (the route is not opaque)', (tester) async {
    install();
    await openFeed(tester);
    await openViewer(tester);
    expect(find.byType(MomentFeedCard), findsOneWidget);
  });

  testWidgets('the viewer gift button of my own moment opens nothing', (tester) async {
    install();
    await openFeed(tester, userId: 3);
    await openViewer(tester);
    await tester.tap(find.byKey(const ValueKey('moment_gift_button')).last);
    await pump3(tester);
    expect(opened, isEmpty);
    expect(find.text('SHEET'), findsNothing);
  });

  testWidgets('the viewer gift button of someone else opens the sheet for the author', (tester) async {
    install();
    await openFeed(tester);
    await openViewer(tester);
    await tester.tap(find.byKey(const ValueKey('moment_gift_button')).last);
    await pump3(tester);
    expect(opened, hasLength(1));
    expect((opened.single['target']! as Map)['userId'], '9');
  });

  testWidgets('a zoomed picture is panned, never dragged away', (tester) async {
    install();
    await openFeed(tester);
    await openViewer(tester);
    final picture = find.byKey(const ValueKey('moment_viewer_picture'));
    double dy() => tester.widget<Transform>(picture).transform.getTranslation().y;
    final viewer = tester.widget<InteractiveViewer>(find.descendant(of: picture, matching: find.byType(InteractiveViewer)).first);
    viewer.transformationController!.value = Matrix4.diagonal3Values(2, 2, 1);
    await tester.pump();
    final g = await tester.startGesture(tester.getCenter(picture));
    await g.moveBy(const Offset(0, 40));
    await g.moveBy(const Offset(0, 80));
    await tester.pump();
    expect(dy(), 0, reason: 'zoomed: the picture does not follow the finger');
    await g.up();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(MomentDetailstScreen), findsOneWidget);
  });
}
