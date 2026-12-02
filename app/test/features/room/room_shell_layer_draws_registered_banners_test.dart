import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/core/base/strip_queue.dart';
import 'package:general/src/core/bloc/layout_bloc.dart';
import 'package:general/src/features/room/room_state_manager.dart';
import 'package:general/src/core/app.dart';
import 'package:general/src/features/room/presentation/room_shell_layer.dart';

void main() {
  final di = GetIt.instance;

  setUp(() {
    di.registerSingleton<RoomStateManager>(RoomStateManager());
    di.registerSingleton<LayoutBloc>(LayoutBloc());
    NavObserver.currentRoute.value = '/somewhere';
  });

  tearDown(() async {
    await di<LayoutBloc>().close();
    await di.reset();
    stripRenderers.clear();
    StripQueue.clear();
  });

  testWidgets('a banner registered in stripRenderers is drawn by the room shell (an item of its kind is in the queue)',
      (tester) async {
    stripRenderers.register(StripRenderer(
      id: 'probe',
      order: 1,
      builder: (_, __, ___) => const Text('probe-banner'),
    ));

    StripQueue.push(const StripItem(id: 'probe-1', kind: 'probe'));

    await tester.pumpWidget(const MaterialApp(
      home: RoomShellLayer(child: Text('app-body')),
    ));

    expect(find.text('app-body'), findsOneWidget);
    expect(find.text('probe-banner'), findsOneWidget);
    StripQueue.clear();
  });
}
