// The rules of the profile's "tell us about yourself" screen that must not drift: the photo and the gender are required while the server
// lists them as missing (and the gender is asked whenever it is listed), the back button is closed, the form is emptied when the session
// ends, the update call is open before sign-in, and a sign-up without a photo posts no `image` field (it would blank the picture).
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/base/sign_out_hooks.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/services/auth_service.dart';
import 'package:general/src/features/profile/data/profile_remotely_data_source/profile_remotely_data_source.dart';
import 'package:general/src/features/profile/data/profile_repository_imp/profile_repository_imp.dart';
import 'package:general/src/features/profile/domain/entities/profile_params.dart';
import 'package:general/src/features/profile/domain/profile_use_case/add_info_uc.dart';
import 'package:general/src/features/profile/first_info/bloc/add_information_bloc.dart';
import 'package:general/src/features/profile/first_info/first_info_setup.dart';
import 'package:general/src/features/profile/first_info/view/add_information_page.dart';
import 'package:general/src/features/profile/profile_end_points.dart';

class _RecordingUc implements ProfileAddInfoUc {
  final List<ProfileInfoParams> calls = [];

  @override
  ResultFuture<BaseResponse<MyDataModel>> call(ProfileInfoParams params) {
    calls.add(params);
    return Completer<Either<NetworkExceptions, BaseResponse<MyDataModel>>>()
        .future;
  }
}

class _Dio implements DioFactory {
  final List<FormData> posts = [];

  @override
  Future<Response<dynamic>> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    Map<String, dynamic>? headers,
    ProgressCallback? onSendProgress,
  }) async {
    posts.add(data as FormData);
    return Response<dynamic>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: <String, dynamic>{
        'success': true,
        'message': 'profile updated successfully',
        'data': <String, dynamic>{'id': 7, 'name': 'Sara'},
      },
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

void main() {
  late _RecordingUc uc;
  late AddInformationBloc bloc;

  setUp(() {
    Places.clear();
    uc = _RecordingUc();
    bloc = AddInformationBloc(addInfoUc: uc);
    GetIt.instance.registerSingleton<AddInformationBloc>(bloc);
  });

  tearDown(() async {
    await bloc.close();
    Places.clear();
    SignOutHooks.clear();
    await GetIt.instance.reset();
  });

  Future<void> pumpPage(WidgetTester tester, List<String> missing) async {
    tester.view.physicalSize = const Size(900, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder:
            (_, __) => MaterialApp(
              home: BlocProvider<AddInformationBloc>.value(
                value: bloc,
                child: AddInformationPage(missing: missing),
              ),
            ),
      ),
    );
    await tester.pump();
  }

  // the bloc hands its states over on the real event loop: let it run, then draw
  Future<void> feed(WidgetTester tester, BaseAddInformationEvent event) async {
    bloc.add(event);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump();
  }

  Future<void> submit(WidgetTester tester) async {
    final button = find.byType(AppButton);
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
    // let a refusal toast go before the next tap
    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets(
    'the photo is required: without one the submit reaches no server call, with one it does',
    (tester) async {
      bloc.add(const UsernameEvent(name: 'Sara'));
      await pumpPage(tester, const ['photo']);

      await submit(tester);
      expect(uc.calls, isEmpty);

      await feed(tester, UserImageEvent(image: File('photo.jpg')));
      await submit(tester);
      expect(uc.calls, hasLength(1));
      expect(uc.calls.single.image, isNotNull);
    },
  );

  testWidgets('the gender is asked when it is listed, and not when it is not', (
    tester,
  ) async {
    await pumpPage(tester, const ['gender']);
    expect(find.byType(AppSelectField<String>), findsOneWidget);

    await pumpPage(tester, const ['photo']);
    expect(find.byType(AppSelectField<String>), findsNothing);
  });

  testWidgets(
    'the gender is required: unchosen the submit reaches no server call, chosen it does and posts 1',
    (tester) async {
      bloc.add(const UsernameEvent(name: 'Sara'));
      await pumpPage(tester, const ['gender']);

      await submit(tester);
      expect(uc.calls, isEmpty);

      // chosen: the screen is drawn again with the choice already kept (the kit's select field rebuilds its text mid-build when it changes live)
      await tester.pumpWidget(const SizedBox());
      bloc.add(const SelectedGenderEvent(gender: AddInformationState.male));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await pumpPage(tester, const ['gender']);
      await submit(tester);
      expect(uc.calls, hasLength(1));
      expect(uc.calls.single.gender, 1);
    },
  );

  testWidgets('the back button does nothing on this screen', (tester) async {
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => const MaterialApp(home: Text('home')),
      ),
    );
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(
      MaterialPageRoute<void>(
        builder:
            (_) => BlocProvider<AddInformationBloc>.value(
              value: bloc,
              child: const AddInformationPage(missing: ['gender']),
            ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(AddInformationPage), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(AddInformationPage), findsOneWidget);
  });

  test(
    'signing out empties the form: the next account finds a new one',
    () async {
      await GetIt.instance.reset();
      SignOutHooks.clear();
      GetIt.instance.registerSingleton<ProfileAddInfoUc>(uc);
      registerFirstInfoDependencies(GetIt.instance);
      final first = GetIt.instance<AddInformationBloc>();
      first.add(const UsernameEvent(name: 'Sara'));
      await Future<void>.delayed(Duration.zero);
      expect(first.state.name.text, 'Sara');

      await SignOutHooks.run();

      final second = GetIt.instance<AddInformationBloc>();
      addTearDown(second.close);
      expect(identical(first, second), isFalse);
      expect(second.state.name.text, isEmpty);
    },
  );

  test(
    'the profile update call is open before sign-in (the person fills the form with no session yet)',
    () async {
      await GetIt.instance.reset();
      GetIt.instance.registerSingleton<ProfileAddInfoUc>(uc);
      registerFirstInfoDependencies(GetIt.instance);
      expect(AuthService().isPublicEndpoint(ProfileEndPoints.addInfo), isTrue);
    },
  );

  testWidgets('a sign-up without a photo posts no image field at all', (
    tester,
  ) async {
    final dio = _Dio();
    final real = AddInformationBloc(
      addInfoUc: ProfileAddInfoUc(
        ProfileRepositoryImp(
          remotelyDataSource: ProfileRemotelyDataSource(dioFactory: dio),
        ),
      ),
    );
    addTearDown(real.close);
    real.add(const UsernameEvent(name: 'Sara'));
    real.add(const SelectedGenderEvent(gender: AddInformationState.female));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    late BuildContext context;
    await tester.pumpWidget(
      Builder(
        builder: (c) {
          context = c;
          return const SizedBox();
        },
      ),
    );
    real.add(AddInformationEvent(context: context, isNavLayout: false));
    for (var i = 0; i < 12 && dio.posts.isEmpty; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 60));
        await tester.pump(const Duration(seconds: 1));
      });
    }
    expect(dio.posts, hasLength(1));
    final post = dio.posts.single;
    expect(post.fields.map((e) => e.key), isNot(contains('image')));
    expect(post.files.map((e) => e.key), isNot(contains('image')));
    expect(post.fields.map((e) => e.key), contains('name'));
  });
}
