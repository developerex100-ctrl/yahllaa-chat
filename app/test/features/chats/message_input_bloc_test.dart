
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:general/src/features/messages/presentation/messages/blocs/text_field_bloc/text_field__bloc.dart';

class _ArmedTextFieldBloc extends TextFieldBloc {
  void armCounterTimer() {
    state.timer?.cancel();
    emit(
      state.copyWith(
        counter: 0,
        timer: Timer.periodic(const Duration(seconds: 1), (Timer timer) => add(const TickCounter())),
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('simform_audio_waveforms_plugin/methods');

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => null);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('TextFieldBloc lifecycle (#13 / #42)', () {
    test('TickCounter event increments the counter (event-driven path)',
        () async {
      final bloc = TextFieldBloc();
      addTearDown(bloc.close);

      expect(bloc.state.counter, 0);

      bloc.add(const TickCounter());
      await bloc.stream.firstWhere((s) => s.counter == 1);
      expect(bloc.state.counter, 1);

      bloc.add(const TickCounter());
      await bloc.stream.firstWhere((s) => s.counter == 2);
      expect(bloc.state.counter, 2);
    });

    test('close() cancels the live counter timer (no orphaned timer)',
        () async {
      final bloc = _ArmedTextFieldBloc();

      bloc.armCounterTimer();
      await bloc.stream.firstWhere((s) => s.timer != null);
      final timer = bloc.state.timer!;
      expect(timer.isActive, isTrue);

      await bloc.close();

      expect(timer.isActive, isFalse,
          reason: 'close() must cancel the live counter timer');
    });

    test(
        'a tick in-flight at close time does not throw StateError (emit.isDone guard)',
        () async {
      final bloc = TextFieldBloc();

      Object? zoneError;
      await runZonedGuarded(() async {
        bloc.add(const TickCounter());
        await bloc.close();
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }, (e, st) => zoneError = e);

      expect(zoneError, isNull,
          reason: 'guarded handler must not surface a StateError after close');
    });

  });
}
