// The room's name and announcement go through the word filter before they are sent (owner decision 11-21: the room is filtered, the chat is not).
// The room asks the place `word_filter.check` by key; with no filter filling it, every text goes through. The tests fill the place with a stand-in.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/domain/use_case/create_paid_room_us.dart';
import 'package:general/src/features/room/domain/use_case/create_room_use_case.dart';
import 'package:general/src/features/room/domain/use_case/get_all_room_types_uc.dart';
import 'package:general/src/features/room/domain/use_case/update_room_uc.dart';
import 'package:general/src/features/room/engine/models/enter_room_model.dart';
import 'package:general/src/features/room/presentation/create_room/bloc/create_room_bloc.dart';
import 'package:general/src/features/room/presentation/create_room/view/create_room_page.dart';
import 'package:general/src/features/room/presentation/setting/bloc/update_room_bloc.dart';
import 'package:general/src/features/room/presentation/setting/view/setting_page.dart';
import 'package:general/src/features/room/room_text_filter.dart';
import 'package:get_it/get_it.dart';

/// The filter's stand-in: it refuses a text that contains `bad` and remembers every text it was asked about.
final _asked = <String>[];

void _fillFilter() => Places.register(
      RoomTextFilter.place,
      PlaceEntry(id: 'filter_stub', data: {
        'allows': (String text) {
          _asked.add(text);
          return !text.contains('bad');
        },
      }),
    );

class _Never1 implements CreateRoomUC {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _Never2 implements GetAllRoomTypesUC {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _Never3 implements CreatePaidRoomUs {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

/// The create-room bloc that remembers what it was told to do and can be handed a picked picture.
class _CreateBloc extends CreateRoomBloc {
  _CreateBloc() : super(_Never1(), _Never2(), _Never3());

  final events = <CreateRoomEvents>[];

  @override
  void add(CreateRoomEvents event) {
    if (event is CreateAudioRoomEvent) events.add(event);
  }

  // ignore: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member
  void pick(File image) => emit(state.copyWith(image: image));
}

class _UpdateUc implements UpdateRoomUC {
  @override
  dynamic noSuchMethod(Invocation i) => Completer<Never>().future;
}

class _UpdateBloc extends UpdateRoomBloc {
  _UpdateBloc() : super(_UpdateUc());

  final events = <UpdateRoomEvents>[];

  @override
  void add(UpdateRoomEvents event) {
    if (event is UpdateRoomEvent) events.add(event);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Places.clear();
    _asked.clear();
  });

  tearDown(() async {
    Places.clear();
    await GetIt.instance.reset();
  });

  group('RoomTextFilter', () {
    test('with no filter filling the place every text goes through', () {
      expect(RoomTextFilter.allowsAll(['anything bad', 'at all']), isTrue);
    });

    test('a refused text stops it, the empty ones are not asked, and a clean pair goes through', () {
      _fillFilter();
      expect(RoomTextFilter.allowsAll(['a good name', '  ', null, 'a good intro']), isTrue);
      expect(_asked, ['a good name', 'a good intro']);

      _asked.clear();
      expect(RoomTextFilter.allowsAll(['a bad name', 'another']), isFalse);
      expect(_asked, ['a bad name'], reason: 'the first refusal is the answer; the user was told which word');
    });
  });

  group('RoomTextFilter asks allowsIn with the field', () {
    test('the name and the announcement are asked as `name`; allows is not asked when allowsIn is there', () {
      final fields = <String>[];
      Places.register(
        RoomTextFilter.place,
        PlaceEntry(id: 'filter_stub', data: {
          'allows': (String text) => throw StateError('allows must not be asked when allowsIn exists'),
          'allowsIn': (String text, {String field = 'text'}) {
            fields.add('$field:$text');
            return !text.contains('bad');
          },
        }),
      );
      expect(RoomTextFilter.allowsAll(['a name', 'an intro']), isTrue);
      expect(fields, ['name:a name', 'name:an intro']);
      expect(RoomTextFilter.allowsAll(['a bad name', 'x']), isFalse);
      expect(RoomTextFilter.allowsAll(['hello'], field: 'message'), isTrue);
      expect(fields.last, 'message:hello');
    });

    test('a filter without allowsIn (an older one) is asked with allows', () {
      _fillFilter();
      expect(RoomTextFilter.allowsAll(['a name', 'an intro']), isTrue);
      expect(_asked, ['a name', 'an intro']);
      expect(RoomTextFilter.allowsAll(['a bad name']), isFalse);
    });
  });

  group('the create-room screen', () {
    Future<_CreateBloc> open(WidgetTester tester, String name, String intro) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final bloc = _CreateBloc();
      GetIt.instance.registerSingleton<CreateRoomBloc>(bloc);
      bloc.state.name.text = name;
      bloc.state.bio.text = intro;
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => const MaterialApp(home: CreateRoomPage(isLive: true)),
      ));
      await tester.pump(const Duration(milliseconds: 300));
      bloc.pick(File('picked.png'));
      await tester.pump();
      return bloc;
    }

    Future<void> create(WidgetTester tester) async {
      final button = find.text('Create room');
      expect(button, findsOneWidget);
      await tester.ensureVisible(button);
      await tester.pump();
      await tester.tap(button);
      await tester.pump();
    }

    testWidgets('a banned word in the name or the announcement: the filter is asked with both and nothing is created', (tester) async {
      _fillFilter();
      final bloc = await open(tester, 'a bad name', 'a nice intro');
      await create(tester);
      expect(_asked, ['a bad name'], reason: 'the name is refused first');
      expect(bloc.events, isEmpty);

      _asked.clear();
      bloc.state.name.text = 'a nice name';
      bloc.state.bio.text = 'a bad intro';
      await create(tester);
      expect(_asked, ['a nice name', 'a bad intro']);
      expect(bloc.events, isEmpty, reason: 'the announcement is filtered too');
    });

    testWidgets('clean text goes to the server, and so does any text when no filter is installed', (tester) async {
      _fillFilter();
      final bloc = await open(tester, 'a nice name', 'a nice intro');
      await create(tester);
      expect(bloc.events, hasLength(1));
      expect((bloc.events.single as CreateAudioRoomEvent).roomName, 'a nice name');

      Places.clear();
      bloc.state.name.text = 'a bad name';
      await create(tester);
      expect(bloc.events, hasLength(2), reason: 'no filter, no refusal');
    });
  });

  group('the edit name and announcement screen', () {
    Future<_UpdateBloc> open(WidgetTester tester, {required String name, required String intro}) async {
      final bloc = _UpdateBloc();
      GetIt.instance.registerSingleton<UpdateRoomBloc>(bloc);
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => MaterialApp(
          // the screen is the third page of a stack: saving closes it and the page under it
          home: Navigator(
            onGenerateInitialRoutes: (_, __) => [
              MaterialPageRoute<void>(builder: (_) => const SizedBox()),
              MaterialPageRoute<void>(builder: (_) => const SizedBox()),
              MaterialPageRoute<void>(
                builder: (_) => EditNameIntroScreen(room: EnterRoomModel(id: 7, ownerId: 9, roomName: name, roomDescription: intro), title: 'Name'),
              ),
            ],
          ),
        ),
      ));
      await tester.pump();
      return bloc;
    }

    testWidgets('a banned word: nothing is saved and the screen stays', (tester) async {
      _fillFilter();
      final bloc = await open(tester, name: 'a bad name', intro: 'a nice intro');
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(_asked, ['a bad name']);
      expect(bloc.events, isEmpty);
      expect(find.byType(EditNameIntroScreen), findsOneWidget);
    });

    testWidgets('the announcement is filtered too', (tester) async {
      _fillFilter();
      final bloc = await open(tester, name: 'a nice name', intro: 'a bad intro');
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(_asked, ['a nice name', 'a bad intro']);
      expect(bloc.events, isEmpty);
    });

    testWidgets('clean text is saved and the screen closes', (tester) async {
      _fillFilter();
      final bloc = await open(tester, name: 'a nice name', intro: 'a nice intro');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(bloc.events, hasLength(1));
      expect(find.byType(EditNameIntroScreen), findsNothing, reason: 'saved: the screen closed');
    });

    testWidgets('with no filter installed a listed word is saved as well', (tester) async {
      final bloc = await open(tester, name: 'a bad name', intro: 'x');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(bloc.events, hasLength(1));
    });
  });
}
