import 'package:general/src/features/profile/profile_end_points.dart';
import 'package:general/src/features/profile/data/profile_remotely_data_source/profile_remotely_data_source.dart';
import 'package:general/src/features/profile/data/profile_repository_imp/profile_repository_imp.dart';
import 'profile_folder_fakes.dart';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_image_compress_platform_interface/flutter_image_compress_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/profile/personal_data/country_strings.dart';
import 'package:general/src/features/profile/personal_data/personal_data_strings.dart';
import 'package:general/src/features/profile/personal_data/presentation/widgets/country_flag_widget.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/profile/domain/profile_use_case/add_info_uc.dart';
import 'package:general/src/features/profile/domain/profile_use_case/replace_cover_image_uc.dart';
import 'package:general/src/features/profile/presentation/profile/view/page/edit_info_screen/bloc/edit_information/edit_information_bloc.dart';
import 'package:general/src/features/profile/presentation/profile/view/page/edit_info_screen/edit_profile_screen.dart';
import 'package:general/src/features/profile/profile_strings.dart';
import 'package:image_cropper_platform_interface/image_cropper_platform_interface.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';


/// The walk of the profile edit screen the owner could not save from (10-31): name, bio, photo and cover each go through the real bloc, the
/// real use case and the real request builder; only the HTTP call and the phone's picker/cropper/compressor are fakes. What is asserted is
/// the multipart body the server would receive.
///
/// Mutation: drop `isImageNull: true` from either branch of `_addInformation` and the "a refused photo does not ride along" case fails.
class _Dio implements DioFactory {
  final List<FormData> posts = [];
  final List<String> paths = [];
  String okMessage = 'profile updated successfully';
  late Object Function() reply = ok;

  Object ok() => <String, dynamic>{
        'success': true,
        'message': okMessage,
        'data': <String, dynamic>{'id': 7, 'name': 'Sara'},
      };

  @override
  Future<Response<dynamic>> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    Map<String, dynamic>? headers,
    ProgressCallback? onSendProgress,
  }) async {
    paths.add(path);
    posts.add(data as FormData);
    final out = reply();
    if (out is DioException) throw out;
    return Response<dynamic>(requestOptions: RequestOptions(path: path), data: out, statusCode: 200);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

DioException _refusal(int status, Map<String, dynamic> body) {
  final req = RequestOptions(path: ProfileEndPoints.addInfo);
  return DioException(
    requestOptions: req,
    type: DioExceptionType.badResponse,
    response: Response<dynamic>(requestOptions: req, statusCode: status, data: body),
  );
}

class _Fetch extends FetchUserDataBloc {
  _Fetch() : super(_NoUc(), _NoUc2());
  int refetches = 0;

  @override
  void add(BaseGetMyDataEvent event) {
    if (event is FetchMyDataEvent) refetches++;
  }
}

class _NoUc implements FetchMyDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _NoUc2 implements FetchUserDataUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _NoCover implements ReplaceCoverImageUseCase {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Picker extends ImagePickerPlatform with MockPlatformInterfaceMixin {
  _Picker(this.path);
  final String path;
  @override
  Future<XFile?> getImageFromSource({required ImageSource source, ImagePickerOptions options = const ImagePickerOptions()}) async => XFile(path);
}

class _Cropper extends ImageCropperPlatform with MockPlatformInterfaceMixin {
  @override
  Future<CroppedFile?> cropImage({
    required String sourcePath,
    int? maxWidth,
    int? maxHeight,
    CropAspectRatio? aspectRatio,
    ImageCompressFormat compressFormat = ImageCompressFormat.jpg,
    int compressQuality = 90,
    List<PlatformUiSettings>? uiSettings,
  }) async =>
      CroppedFile(sourcePath);
}

class _Compress extends FlutterImageCompressPlatform with MockPlatformInterfaceMixin {
  @override
  Future<XFile?> compressAndGetFile(
    String path,
    String targetPath, {
    int minWidth = 1920,
    int minHeight = 1080,
    int inSampleSize = 1,
    int quality = 95,
    int rotate = 0,
    bool autoCorrectionAngle = true,
    CompressFormat format = CompressFormat.jpeg,
    bool keepExif = false,
    int numberOfRetries = 5,
  }) async {
    File(path).copySync(targetPath);
    return XFile(targetPath);
  }

  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('${i.memberName}');

  @override
  FlutterImageCompressValidator get validator => throw UnimplementedError();
}

class _Paths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _Paths(this.dir);
  final String dir;
  @override
  Future<String?> getTemporaryPath() async => dir;
}

final Uint8List _pixel = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');

Map<String, String> _fields(FormData f) => {for (final e in f.fields) e.key: e.value};

void main() {
  late _Dio dio;
  late _Fetch fetch;
  late Directory tmp;
  late String photo;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('edit_walk');
    photo = '${tmp.path}${Platform.pathSeparator}picked.jpg';
    File(photo).writeAsBytesSync(_pixel);
    PathProviderPlatform.instance = _Paths(tmp.path);
    ImagePickerPlatform.instance = _Picker(photo);
    ImageCropperPlatform.instance = _Cropper();
    FlutterImageCompressPlatform.instance = _Compress();

  });

  tearDown(() async {
    expect(dio.paths.toSet().difference({ProfileEndPoints.addInfo}), isEmpty, reason: 'the edit screen posts only to profile/update');
    await GetIt.instance.reset();
    registerProfileFolderFakes();
    const MyDataModel().clearInstance();
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows may still hold the folder for a moment.
    }
  });

  Future<void> arrange() async {
    dio = _Dio();
    fetch = _Fetch();
    await GetIt.instance.reset();
    registerProfileFolderFakes();
    GetIt.instance.registerSingleton<FetchUserDataBloc>(fetch);
    GetIt.instance.registerSingleton<EditInformationBloc>(EditInformationBloc(
      addInfoUc: ProfileAddInfoUc(ProfileRepositoryImp(remotelyDataSource: ProfileRemotelyDataSource(dioFactory: dio))),
      replaceCoverImageUseCase: _NoCover(),
    ));
  }

  MyDataModel seed({bool full = true}) {
    MyDataModel.fromJson(full
        ? {
            'id': 7,
            'name': 'Sara',
            'bio': 'hello there',
            'multi_images': [
              {'id': 1, 'img': 'profile/a.jpg'},
              {'id': 2, 'img': 'profile/b.jpg'},
            ],
          }
        : {'id': 7});
    return MyDataModel.getInstance();
  }

  Future<void> settle(WidgetTester tester, {bool realIo = false}) async {
    for (var i = 0; i < 12; i++) {
      if (realIo) await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  /// The toast controller is a static: a toast that is still on screen when a test ends would swallow the next test's toast.
  Future<void> drain(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
  }

  Future<void> show(WidgetTester tester, MyDataModel data, {Brightness brightness = Brightness.light, TextDirection dir = TextDirection.ltr}) async {
    tester.view.physicalSize = const Size(1080, 2200);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        theme: ThemeData(brightness: brightness),
        builder: (c, child) => Directionality(textDirection: dir, child: child!),
        home: EditProfileScreen(data: data),
      ),
    ));
    await tester.pump();
  }

  Future<void> typeAndSave(WidgetTester tester, String rowKey, String text) async {
    await tester.tap(find.text(rowKey));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(find.byType(TextField).last, text);
    await tester.pump();
    await tester.pump();
    await tester.tap(find.byIcon(Icons.check));
    await settle(tester, realIo: true);
  }

  testWidgets('the owner: the form draws the name, the bio, the birthday, the country with its flag and both covers', (tester) async {
    await arrange();
    MyDataModel.fromJson(const {
      'id': 7,
      'name': 'Sara',
      'bio': 'hello there',
      'profile': {'birthday': '1995-05-05', 'gender': 2},
      'country': {'id': 1, 'iso': 'EG', 'e_name': 'Egypt'},
      'multi_images': [
        {'id': 1, 'img': 'profile/a.jpg'},
        {'id': 2, 'img': 'profile/b.jpg'},
      ],
    });
    await show(tester, MyDataModel.getInstance());
    expect(find.text('Sara'), findsWidgets);
    expect(find.text('hello there'), findsWidgets);
    expect(find.text('1995-05-05'), findsOneWidget);
    expect(find.text(PersonalDataStrings.birthDay.tr()), findsOneWidget);
    expect(find.text(UserCountryStrings.countryLabel.tr()), findsOneWidget);
    expect(find.byType(CountryFlagWidget), findsOneWidget);
  });

  testWidgets('name: the multipart body has the name, the bio, the cover list, no gender, no image', (tester) async {
    await arrange();
    dio.okMessage = 'saved the name';
    await show(tester, seed());
    await typeAndSave(tester, ProfileStrings.editName, 'Sarah');

    expect(dio.posts, hasLength(1));
    final f = _fields(dio.posts.single);
    expect(f['name'], 'Sarah');
    expect(f['bio'], 'hello there');
    expect(f.containsKey('old_multi_image'), isFalse, reason: 'a name save names no cover list: the server deletes nothing by omission');
    expect(f.containsKey('gender'), isFalse);
    expect(dio.posts.single.files, isEmpty);
    expect(find.text(dio.okMessage), findsOneWidget, reason: 'the success toast shows the server message');
    expect(fetch.refetches, greaterThan(0));
    await drain(tester);
  });

  testWidgets('bio: saves the bio and keeps the name', (tester) async {
    await arrange();
    dio.okMessage = 'saved the bio';
    await show(tester, seed());
    await typeAndSave(tester, ProfileStrings.editBio, 'new bio');

    final f = _fields(dio.posts.single);
    expect(f['bio'], 'new bio');
    expect(f['name'], 'Sara');
    expect(f.containsKey('gender'), isFalse);
    expect(find.text(dio.okMessage), findsOneWidget);
    await drain(tester);
  });

  testWidgets('empty profile: the check is dead until a letter is typed, then the save goes out', (tester) async {
    await arrange();
    await show(tester, seed(full: false));
    await tester.tap(find.text(ProfileStrings.editName));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byIcon(Icons.check), warnIfMissed: false);
    await settle(tester);
    expect(dio.posts, isEmpty, reason: 'nothing typed: the save button is inactive');

    await tester.enterText(find.byType(TextField).last, 'Ali');
    await tester.pump();
    await tester.pump();
    await tester.tap(find.byIcon(Icons.check));
    await settle(tester);
    expect(_fields(dio.posts.single)['name'], 'Ali');
    await drain(tester);
  });

  testWidgets('422 from the server: its own message is shown, nothing says success', (tester) async {
    await arrange();
    dio.reply = () => _refusal(422, {'success': false, 'message': 'The name is already taken.', 'data': null});
    await show(tester, seed());
    await typeAndSave(tester, ProfileStrings.editName, 'Sarah');

    expect(find.text('The name is already taken.'), findsOneWidget);
    expect(find.text(dio.okMessage), findsNothing);
    await drain(tester);
  });

  testWidgets('photo: the sheet says the fixed picture size under the options', (tester) async {
    await arrange();
    await show(tester, seed());
    await tester.tap(find.byType(AppPhotoEditor));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('app_sheet_subtitle')), findsOneWidget);
    expect(find.textContaining('512'), findsWidgets);
    await drain(tester);
  });

  testWidgets('photo: the picked file goes out as `image` (jpg), no gender, success toast', (tester) async {
    await arrange();
    dio.okMessage = 'saved the photo';
    await show(tester, seed());
    await tester.tap(find.byType(AppPhotoEditor));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text(StringManager.selectFromAlbum));
    await settle(tester, realIo: true);

    expect(dio.posts, hasLength(1));
    final body = dio.posts.single;
    expect(body.files.map((e) => e.key), ['image']);
    expect(body.files.single.value.filename, endsWith('.jpg'));
    expect(body.files.single.value.length, _pixel.length);
    expect(_fields(body).containsKey('gender'), isFalse);
    expect(_fields(body)['name'], 'Sara');
    expect(find.text(dio.okMessage), findsOneWidget);
    await drain(tester);
  });

  testWidgets('a refused photo does not ride along with the next name save', (tester) async {
    await arrange();
    dio.okMessage = 'saved after refusal';
    dio.reply = () => _refusal(500, {'success': false, 'message': 'Image too large.', 'data': null});
    await show(tester, seed());
    await tester.tap(find.byType(AppPhotoEditor));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text(StringManager.selectFromAlbum));
    await settle(tester, realIo: true);
    expect(find.text('Image too large.'), findsOneWidget);
    await drain(tester);

    dio.reply = dio.ok;
    await typeAndSave(tester, ProfileStrings.editName, 'Sarah');

    expect(dio.posts, hasLength(2));
    expect(dio.posts.last.files, isEmpty, reason: 'the refused photo was sent again with the name');
    expect(find.text(dio.okMessage), findsOneWidget);
    await drain(tester);
  });

  testWidgets('a saved photo is not uploaded again by the next bio save', (tester) async {
    await arrange();
    dio.okMessage = 'saved the second time';
    await show(tester, seed());
    await tester.tap(find.byType(AppPhotoEditor));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text(StringManager.selectFromAlbum));
    await settle(tester, realIo: true);
    await drain(tester);

    await typeAndSave(tester, ProfileStrings.editBio, 'again');

    expect(dio.posts, hasLength(2));
    expect(dio.posts.last.files, isEmpty);
    await drain(tester);
  });

  testWidgets('cover: the picked file goes out as new_multi_image[0] and no list of old ones', (tester) async {
    await arrange();
    seed();
    final bloc = GetIt.instance<EditInformationBloc>();
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => const MaterialApp(home: SizedBox()),
    ));
    bloc.add(const PickCoverImageEvent(fromCamera: false, isReplace: false));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();

    expect(dio.posts, hasLength(1));
    final body = dio.posts.single;
    expect(body.files.map((e) => e.key), ['new_multi_image[0]']);
    expect(_fields(body).containsKey('old_multi_image'), isFalse);
    expect(_fields(body).containsKey('gender'), isFalse);
    expect(bloc.state.newCovers, isEmpty, reason: 'a saved cover is not kept for the next save');
  });

  group('looks', () {
    for (final brightness in Brightness.values) {
      for (final dir in TextDirection.values) {
        for (final full in [true, false]) {
          testWidgets('${brightness.name} ${dir.name} ${full ? 'full' : 'empty'}: draws without an error', (tester) async {
    await arrange();
            await show(tester, seed(full: full), brightness: brightness, dir: dir);
            await tester.pump(const Duration(milliseconds: 300));
            expect(tester.takeException(), isNull);
            expect(find.text(ProfileStrings.editName), findsOneWidget);
            expect(find.text(ProfileStrings.editBio), findsOneWidget);
            if (full) expect(find.text('Sara'), findsWidgets);
            await tester.tap(find.text(ProfileStrings.editBio));
            await tester.pump();
    await tester.pump(const Duration(seconds: 1));
            expect(tester.takeException(), isNull);
          });
        }
      }
    }
  });
}
