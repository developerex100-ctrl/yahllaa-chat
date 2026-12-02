import 'package:general/src/features/profile/profile_end_points.dart';
import 'package:general/src/features/profile/data/profile_remotely_data_source/profile_remotely_data_source.dart';
import 'package:general/src/features/profile/data/profile_repository_imp/profile_repository_imp.dart';
import 'profile_folder_fakes.dart';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_image_compress_platform_interface/flutter_image_compress_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/user_data/fetch_my_data_use_case.dart';
import 'package:general/src/core/user_data/fetch_user_data_use_case.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';
import 'package:general/src/features/profile/domain/profile_use_case/add_info_uc.dart';
import 'package:general/src/features/profile/domain/entities/profile_params.dart';
import 'package:general/src/features/profile/domain/profile_use_case/replace_cover_image_uc.dart';
import 'package:general/src/features/profile/presentation/profile/view/page/edit_info_screen/bloc/edit_information/edit_information_bloc.dart';
import 'package:general/src/features/profile/presentation/profile/view/page/edit_info_screen/edit_profile_screen.dart';
import 'package:general/src/features/profile/profile_user_fields.dart';
import 'package:image_cropper_platform_interface/image_cropper_platform_interface.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

/// The cover photos of the edit screen: several photos in one pick, a second save adds beside the first, one delete removes
/// one. Real bloc, real use case, real request builder; the HTTP call and the phone's picker/cropper/compressor are fakes, and what is
/// asserted is the multipart body the server would receive and what the screen is told after the answer.
///
/// Mutation: send `old_multi_image` again from `_addInformation` and the "no list" cases fail; drop the UpdateLocalDataEvent after a save
/// and the "told the gallery from the answer" cases fail.
class _Dio implements DioFactory {
  final List<FormData> posts = [];
  final List<String> paths = [];

  /// The covers the server answers with after the save (its `multi_images`); null = the answer carries none.
  List<Map<String, dynamic>>? gallery;

  Object ok() => <String, dynamic>{
        'success': true,
        'message': 'profile updated successfully',
        'data': <String, dynamic>{'id': 7, 'name': 'Sara', if (gallery != null) 'multi_images': gallery},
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
    return Response<dynamic>(requestOptions: RequestOptions(path: path), data: ok(), statusCode: 200);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

class _Fetch extends FetchUserDataBloc {
  _Fetch() : super(_NoUc(), _NoUc2());
  int refetches = 0;
  final List<MyDataModel> told = [];

  @override
  void add(BaseGetMyDataEvent event) {
    if (event is FetchMyDataEvent) refetches++;
    if (event is UpdateLocalDataEvent) told.add(event.userEntity);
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

/// The replace call of a photo: answers like the server (a message, no gallery) and keeps what it was asked.
class _Replace implements ReplaceCoverImageUseCase {
  final List<ReplaceCoverImageParametersUC> asked = [];

  @override
  ResultFuture<BaseResponse<String>> call(ReplaceCoverImageParametersUC params) async {
    asked.add(params);
    return Right(BaseResponse<String>.fromJson(const {'success': true, 'message': 'updated', 'data': ''}));
  }

  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Picker extends ImagePickerPlatform with MockPlatformInterfaceMixin {
  _Picker(this.paths);
  final List<String> paths;
  int? lastLimit;
  @override
  Future<XFile?> getImageFromSource({required ImageSource source, ImagePickerOptions options = const ImagePickerOptions()}) async => XFile(paths.first);
  @override
  Future<List<XFile>> getMultiImageWithOptions({MultiImagePickerOptions options = const MultiImagePickerOptions()}) async {
    lastLimit = options.limit;
    return [for (final p in paths) XFile(p)];
  }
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
  late _Picker picker;
  late Directory tmp;
  late List<String> photos;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('cover_walk');
    photos = [for (var i = 0; i < 3; i++) '${tmp.path}${Platform.pathSeparator}picked$i.jpg'];
    for (final p in photos) {
      File(p).writeAsBytesSync(_pixel);
    }
    PathProviderPlatform.instance = _Paths(tmp.path);
    picker = _Picker(photos);
    ImagePickerPlatform.instance = picker;
    ImageCropperPlatform.instance = _Cropper();
    FlutterImageCompressPlatform.instance = _Compress();
  });

  tearDown(() async {
    expect(dio.paths.toSet().difference({ProfileEndPoints.addInfo}), isEmpty, reason: 'the cover walk posts only to profile/update');
    await GetIt.instance.reset();
    registerProfileFolderFakes();
    const MyDataModel().clearInstance();
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows may still hold the folder for a moment.
    }
  });

  Future<EditInformationBloc> arrange({List<Map<String, dynamic>> seedCovers = const [], ReplaceCoverImageUseCase? replace}) async {
    dio = _Dio();
    fetch = _Fetch();
    await GetIt.instance.reset();
    registerProfileFolderFakes();
    GetIt.instance.registerSingleton<FetchUserDataBloc>(fetch);
    final bloc = EditInformationBloc(
      addInfoUc: ProfileAddInfoUc(ProfileRepositoryImp(remotelyDataSource: ProfileRemotelyDataSource(dioFactory: dio))),
      replaceCoverImageUseCase: replace ?? _NoCover(),
    );
    GetIt.instance.registerSingleton<EditInformationBloc>(bloc);
    MyDataModel.fromJson({'id': 7, 'name': 'Sara', 'bio': 'hello there', 'multi_images': seedCovers});
    return bloc;
  }

  Future<void> idle(WidgetTester tester) async {
    await tester.pumpWidget(ScreenUtilInit(designSize: const Size(375, 812), builder: (_, __) => const MaterialApp(home: SizedBox())));
  }

  /// Waits until [posts] requests were answered and the bloc is done with the last. The files and the request are real IO (real time), the
  /// request's own timers run on the test clock (pumped).
  Future<void> settle(WidgetTester tester, {int posts = 1}) async {
    for (var i = 0; i < 300 && (dio.posts.length < posts || GetIt.instance<EditInformationBloc>().state.requestState == RequestState.loading); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump();
  }

  testWidgets('a cover tile opens the sheet with the fixed size line under it, not as its title', (tester) async {
    await arrange();
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder:
            (_, __) => const MaterialApp(
              home: Scaffold(
                body: SizedBox(
                  width: 200,
                  height: 200,
                  child: ImageTile(index: 0, topThreeCards: true, label: 'Cover', isUrl: false, isLarge: true),
                ),
              ),
            ),
      ),
    );
    await tester.tap(find.byType(ImageTile));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('app_sheet_subtitle')), findsOneWidget);
    expect(find.textContaining('1080'), findsOneWidget);
    expect(find.textContaining('890'), findsOneWidget);
  });

  testWidgets('several photos picked at once go out in one save, each as its own new_multi_image, with no list of old ones', (tester) async {
    final bloc = await arrange();
    await idle(tester);
    bloc.add(const PickCoverImageEvent(fromCamera: false, isReplace: false, multiple: true));
    await settle(tester);

    expect(dio.posts, hasLength(1));
    final body = dio.posts.single;
    expect(body.files.map((e) => e.key), ['new_multi_image[0]', 'new_multi_image[1]', 'new_multi_image[2]']);
    expect(_fields(body).containsKey('old_multi_image'), isFalse);
    expect(picker.lastLimit, 6, reason: 'the picker is offered the free slots of the six');
  });

  testWidgets('with one slot left the picker is asked for one photo, not a multi pick with an invalid limit', (tester) async {
    final bloc = await arrange(seedCovers: [for (var i = 1; i <= 5; i++) {'id': i, 'img': 'profile/$i.jpg'}]);
    await idle(tester);
    bloc.add(const PickCoverImageEvent(fromCamera: false, isReplace: false, multiple: true));
    await settle(tester);

    expect(picker.lastLimit, isNull);
    expect(dio.posts.single.files.map((e) => e.key), ['new_multi_image[0]']);
  });

  testWidgets('a second save adds beside the first: no post names a list of kept photos, and the screen is told the gallery from the answer', (tester) async {
    final bloc = await arrange();
    dio.gallery = [
      {'id': 1, 'img': 'profile/a.jpg'},
    ];
    await idle(tester);
    ImagePickerPlatform.instance = _Picker([photos[0]]);
    bloc.add(const PickCoverImageEvent(fromCamera: false, isReplace: false));
    await settle(tester);

    expect(fetch.told.last.multiImages!.map((e) => e.id), [1], reason: 'told from the answer, before the refetch');

    dio.gallery = [
      {'id': 1, 'img': 'profile/a.jpg'},
      {'id': 2, 'img': 'profile/b.jpg'},
    ];
    bloc.add(const PickCoverImageEvent(fromCamera: false, isReplace: false));
    await settle(tester, posts: 2);

    expect(dio.posts, hasLength(2));
    for (final post in dio.posts) {
      expect(_fields(post).containsKey('old_multi_image'), isFalse, reason: 'a list one save old would delete what the server added since');
      expect(post.files.map((e) => e.key), ['new_multi_image[0]']);
    }
    expect(fetch.told.last.multiImages!.map((e) => e.id), [1, 2]);
    expect(bloc.state.newCovers, isEmpty, reason: 'a saved cover is not kept for the next save');
  });

  testWidgets('deleting one photo names its id, sends no list and no file, and the screen is told what is left', (tester) async {
    final bloc = await arrange(seedCovers: [
      {'id': 1, 'img': 'profile/a.jpg'},
      {'id': 2, 'img': 'profile/b.jpg'},
    ]);
    dio.gallery = [
      {'id': 2, 'img': 'profile/b.jpg'},
    ];
    await idle(tester);
    bloc.add(const DeleteCoverImageEvent(imageId: 1));
    await settle(tester);

    expect(dio.posts, hasLength(1));
    final f = _fields(dio.posts.single);
    expect(f['delete_multi_image[0]'], '1');
    expect(f.containsKey('old_multi_image'), isFalse);
    expect(f['name'], 'Sara');
    expect(dio.posts.single.files, isEmpty);
    expect(fetch.told.last.multiImages!.map((e) => e.id), [2]);
  });

  testWidgets('a name save names no cover list either', (tester) async {
    final bloc = await arrange(seedCovers: [
      {'id': 1, 'img': 'profile/a.jpg'},
    ]);
    await idle(tester);
    bloc.add(const EditInformationEvent());
    await settle(tester);

    expect(_fields(dio.posts.single).containsKey('old_multi_image'), isFalse);
    expect(dio.posts.single.files, isEmpty);
  });

  testWidgets('replacing a photo by another sends the new file for the id of the photo, and the screen re-reads the gallery so the new picture shows', (tester) async {
    final replace = _Replace();
    final bloc = await arrange(seedCovers: [
      {'id': 5, 'img': 'profile/old.jpg'},
    ], replace: replace);
    await idle(tester);
    ImagePickerPlatform.instance = _Picker([photos[0]]);
    bloc.add(const PickCoverImageEvent(fromCamera: false, isReplace: true, previousImageId: 5));
    for (var i = 0; i < 100 && replace.asked.isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump();

    expect(replace.asked, hasLength(1));
    expect(replace.asked.single.previousImageId, 5);
    expect(replace.asked.single.newImage, isNotNull);
    expect(fetch.refetches, 1, reason: 'the answer of a replace is a message only: without a re-read the old picture stays on the screen');
    expect(fetch.told, isNotEmpty);
  });
}
