import 'package:general/src/features/profile/data/profile_remotely_data_source/profile_remotely_data_source.dart';
import 'package:general/src/features/profile/data/profile_repository_imp/profile_repository_imp.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/place_view.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/profile/domain/profile_use_case/add_info_uc.dart';
import 'package:general/src/features/profile/first_info/bloc/add_information_bloc.dart';
import 'package:general/src/features/profile/personal_data/add_info_country_field.dart';
import 'package:general/src/features/profile/personal_data/data/model/country_model.dart';
import 'package:general/src/features/profile/personal_data/data/model/my_country_model.dart';
import 'package:general/src/features/profile/personal_data/domain/country_repository.dart';
import 'package:general/src/features/profile/personal_data/domain/use_cases/fetch_countries_uc.dart';
import 'package:general/src/features/profile/personal_data/domain/use_cases/fetch_my_country_uc.dart';
import 'package:general/src/features/profile/personal_data/domain/use_cases/set_my_country_uc.dart';
import 'package:general/src/features/profile/personal_data/presentation/bloc/my_country_cubit.dart';

class _Repo extends Fake implements UserCountryRepository {
  _Repo({this.extra = const []});

  final List<Map<String, dynamic>> extra;

  @override
  ResultFuture<BaseResponse<List<CountryModel>>> fetchCountries() async =>
      Right(
        BaseResponse(
          success: true,
          message: '',
          data: [
            for (final c in const [
              {
                'id': 818,
                'name': 'Egypt',
                'e_name': 'Egypt',
                'iso': 'EG',
                'flag': '',
              },
              {
                'id': 682,
                'name': 'Saudi Arabia',
                'e_name': 'Saudi Arabia',
                'iso': 'SA',
                'flag': '',
              },
            ])
              CountryModel.fromJson(c),
            for (final c in extra) CountryModel.fromJson(c),
          ],
        ),
      );

  @override
  ResultFuture<BaseResponse<MyCountryModel>> fetchMyCountry(
    String? region,
  ) async => Right(
    BaseResponse(
      success: true,
      message: '',
      data: MyCountryModel.fromJson(const {
        'country': null,
        'suggested': {'id': 682, 'iso': 'SA', 'name': 'Saudi Arabia'},
        'mode': 'user',
        'required': false,
        'editable': true,
      }),
    ),
  );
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
        'message': 'ok',
        'data': <String, dynamic>{'id': 7, 'name': 'Sara'},
      },
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

/// The country the person picks on the sign-up form goes out as `country_id`, the number of that country in the catalog (never its code,
/// its name, or the pre-selected suggestion's id when another row was picked). The server judges it as numeric and existing.
void main() {
  testWidgets('picking Egypt on the sign-up form posts country_id=818', (
    tester,
  ) async {
    await di.reset();
    final repo = _Repo();
    di.registerSingleton<FetchMyCountryUc>(FetchMyCountryUc(repo));
    di.registerFactory<MyCountryCubit>(
      () => MyCountryCubit(
        FetchCountriesUc(repo),
        FetchMyCountryUc(repo),
        SetMyCountryUc(repo),
      ),
    );
    final dio = _Dio();
    final bloc = AddInformationBloc(
      addInfoUc: ProfileAddInfoUc(
        ProfileRepositoryImp(
          remotelyDataSource: ProfileRemotelyDataSource(dioFactory: dio),
        ),
      ),
    );
    bloc.add(const UsernameEvent(name: 'Sara'));
    final field = userCountryFieldEntry.data['builder']! as PlaceWidgetBuilder;
    late BuildContext context;
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder:
            (_, __) => MaterialApp(
              home: Scaffold(
                body: Builder(
                  builder: (c) {
                    context = c;
                    return field(c, {
                      'values': <String, String>{},
                      'set':
                          (String k, String? v) =>
                              bloc.add(ExtraFieldEvent(key: k, fieldValue: v)),
                    });
                  },
                ),
              ),
            ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(InkWell).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Egypt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(StringManager.confirm.tr()));
    await tester.pumpAndSettle();

    bloc.add(AddInformationEvent(context: context, isNavLayout: false));
    for (var i = 0; i < 12 && dio.posts.isEmpty; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 60));
        await tester.pump(const Duration(seconds: 1));
      });
    }
    expect(dio.posts, hasLength(1));
    final fields = {for (final e in dio.posts.single.fields) e.key: e.value};
    expect(fields['country_id'], '818');
  });

  testWidgets(
    'a catalog row with no id is not offered (it would post country_id=0, which the server refuses)',
    (tester) async {
      await di.reset();
      final repo = _Repo(
        extra: const [
          {'name': 'Nowhere', 'e_name': 'Nowhere', 'iso': 'XX', 'flag': ''},
        ],
      );
      di.registerSingleton<FetchMyCountryUc>(FetchMyCountryUc(repo));
      di.registerFactory<MyCountryCubit>(
        () => MyCountryCubit(
          FetchCountriesUc(repo),
          FetchMyCountryUc(repo),
          SetMyCountryUc(repo),
        ),
      );
      final field =
          userCountryFieldEntry.data['builder']! as PlaceWidgetBuilder;
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(375, 812),
          builder:
              (_, __) => MaterialApp(
                home: Scaffold(
                  body: Builder(
                    builder:
                        (c) => field(c, {
                          'values': <String, String>{},
                          'set': (String k, String? v) {},
                        }),
                  ),
                ),
              ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(InkWell).first);
      await tester.pumpAndSettle();
      expect(find.text('Egypt'), findsOneWidget);
      expect(find.text('Nowhere'), findsNothing);
    },
  );
}
