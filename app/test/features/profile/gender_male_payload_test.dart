import 'package:general/src/features/profile/data/profile_remotely_data_source/profile_remotely_data_source.dart';
import 'package:general/src/features/profile/data/profile_repository_imp/profile_repository_imp.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/profile/domain/profile_use_case/add_info_uc.dart';
import 'package:general/src/features/profile/first_info/bloc/add_information_bloc.dart';
import 'package:general/src/features/profile/presentation/common/profile_gender_widget.dart';

/// The owner has a history of "everyone becomes female". The gender is chosen once, at sign-up: the add-information form posts 1 for Male
/// and 0 for Female (never the translated label), and a profile edit posts no gender at all (edit_profile_screen_walk_test). What the
/// server answers is read back as the same person: 1 draws the male mark, 0 the female one, and no value draws neither.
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
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

void main() {
  Future<Map<String, String>> signUpAs(WidgetTester tester, String choice) async {
    final dio = _Dio();
    final bloc = AddInformationBloc(addInfoUc: ProfileAddInfoUc(ProfileRepositoryImp(remotelyDataSource: ProfileRemotelyDataSource(dioFactory: dio))));
    bloc.add(const UsernameEvent(name: 'Sara'));
    bloc.add(SelectedGenderEvent(gender: choice));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    late BuildContext context;
    await tester.pumpWidget(Builder(builder: (c) {
      context = c;
      return const SizedBox();
    }));
    bloc.add(AddInformationEvent(context: context, isNavLayout: false));
    // the request waits for the push token's timer: pump a second at a time inside runAsync until the post is there
    for (var i = 0; i < 12 && dio.posts.isEmpty; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 60));
        await tester.pump(const Duration(seconds: 1));
      });
    }
    expect(dio.posts, hasLength(1));
    return {for (final e in dio.posts.single.fields) e.key: e.value};
  }

  testWidgets('choosing Male posts gender=1', (tester) async {
    final fields = await signUpAs(tester, AddInformationState.male);
    expect(fields['gender'], '1');
  });

  testWidgets('choosing Female posts gender=0', (tester) async {
    final fields = await signUpAs(tester, AddInformationState.female);
    expect(fields['gender'], '0');
  });

  testWidgets('what the server answers is drawn as the same person', (tester) async {
    Future<void> draw(int gender) => tester.pumpWidget(ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, __) => MaterialApp(home: Scaffold(body: ProfileGenderWidget(age: 20, gender: gender))),
        ));

    await draw(1);
    expect(find.byIcon(Icons.male), findsOneWidget);
    expect(find.byIcon(Icons.female), findsNothing);
    await draw(0);
    expect(find.byIcon(Icons.female), findsOneWidget);
    expect(find.byIcon(Icons.male), findsNothing);
  });

  test('a my-data answer with gender 1 keeps 1 in the kept fields the profile header reads', () {
    final male = MyDataModel.fromJson(const {'id': 7, 'gender': 1});
    final none = MyDataModel.fromJson(const {'id': 8});
    expect('${male.extras.values['gender'] ?? male.profile?.gender}', '1');
    expect(none.extras.values['gender'] ?? none.profile?.gender, isNull, reason: 'no value is no gender, never female');
  });
}
