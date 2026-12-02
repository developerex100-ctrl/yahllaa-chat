import 'package:general/src/features/profile/first_info/first_info_places.dart';
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/place_view.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/network/server_error.dart';
import 'package:general/src/features/profile/domain/profile_use_case/add_info_uc.dart';
import 'package:general/src/features/profile/first_info/bloc/add_information_bloc.dart';
import 'package:general/src/features/profile/first_info/view/add_information_page.dart';

/// A server refusal that names one field reaches the form field that owns it (a fake field in the
/// `add_info.fields` place), not just the generic "validation error" toast.
class _RefusingUc implements ProfileAddInfoUc {
  /// The first save is refused; later saves stay pending (the answer has not come yet).
  int calls = 0;
  final Completer<Either<NetworkExceptions, Never>> pending = Completer<Either<NetworkExceptions, Never>>();

  @override
  dynamic noSuchMethod(Invocation i) {
    if (i.memberName == #call) {
      if (++calls > 1) return pending.future;
      return Future.value(const Left<NetworkExceptions, Never>(NetworkExceptions(
        server: ServerError(
          code: 'validation_error',
          message: 'Validation error',
          fields: {
            'fake_field': ['Fake field is wrong']
          },
        ),
      )));
    }
    return super.noSuchMethod(i);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('add_info_errors');
    Hive.init('${dir.path}/hive');
    await Hive.openBox(KeysManager.USER_BOX);
  });
  tearDownAll(() => Hive.close());
  late AddInformationBloc openBloc;
  tearDown(() async {
    await openBloc.close();
    Places.clear();
    await GetIt.instance.reset();
  });

  testWidgets('the refusal of a field arrives in that field under errors', (tester) async {
    Places.register(
      profileInfoFieldsPlace,
      PlaceEntry(id: 'fake', feature: 'fake', data: {
        'builder': ((BuildContext c, Map<String, Object?> args) {
          final messages = (args['errors'] as Map?)?['fake_field'] as List?;
          return Text(messages?.join() ?? 'no error');
        }) as PlaceWidgetBuilder,
      }),
    );
    final uc = _RefusingUc();
    final bloc = AddInformationBloc(addInfoUc: uc);
    openBloc = bloc;
    GetIt.instance.registerSingleton<AddInformationBloc>(bloc);
    bloc.add(const UsernameEvent(name: 'Sara'));
    late BuildContext context;
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        home: Builder(builder: (c) {
          context = c;
          return BlocProvider<AddInformationBloc>.value(value: bloc, child: const AddInformationPage(missing: ['fake']));
        }),
      ),
    ));
    await tester.pump();
    expect(find.text('no error'), findsOneWidget);

    bloc.add(AddInformationEvent(context: context));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(bloc.state.fieldErrors['fake_field'], ['Fake field is wrong']);
    expect(find.text('Fake field is wrong'), findsOneWidget);

    // the next save starts: the old refusal is gone from the state and from the field while the answer is awaited
    bloc.add(AddInformationEvent(context: context));
    await tester.pump();
    expect(uc.calls, 2);
    expect(bloc.state.requestState.isLoading, isTrue);
    expect(bloc.state.fieldErrors, isEmpty);
    expect(find.text('Fake field is wrong'), findsNothing);
    expect(find.text('no error'), findsOneWidget);
    // the awaited save answers (outside the fake clock), so the bloc can close in tearDown
    await tester.runAsync(() async {
      uc.pending.complete(const Left(NetworkExceptions()));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump(const Duration(seconds: 10));
  });
}
