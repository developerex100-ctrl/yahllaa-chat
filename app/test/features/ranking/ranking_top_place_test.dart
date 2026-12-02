import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/features/ranking/data/model/top_rank_images_model.dart';
import 'package:general/src/features/ranking/domain/repository/base_ranking_repository.dart';
import 'package:general/src/features/ranking/ranking_module.dart';
import 'package:get_it/get_it.dart';

class _Repo implements BaseRankingRepository {
  _Repo(this.answer);
  final Either<NetworkExceptions, BaseResponse<TopRankImagesModel>> answer;
  @override
  ResultFuture<BaseResponse<TopRankImagesModel>> getTopUserImageRank() async => answer;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

BaseResponse<TopRankImagesModel> _ok() => BaseResponse(
  success: true,
  message: '',
  data: TopRankImagesModel(
    sender: const ['s1', 's2', 's3', 's4'],
    receiver: const ['r1'],
    topGamers: const [TopGamerModel(image: 'g1'), TopGamerModel(image: ''), TopGamerModel(image: 'g2'), TopGamerModel(image: 'g3'), TopGamerModel(image: 'g4')],
  ),
);

Future<Map<String, List<String>>> Function() _reader(Either<NetworkExceptions, BaseResponse<TopRankImagesModel>> answer) {
  Places.clearPlace('ranking.top');
  final di = GetIt.asNewInstance();
  RankingModule().registerDependencies(di);
  di.unregister<BaseRankingRepository>();
  di.registerLazySingleton<BaseRankingRepository>(() => _Repo(answer));
  return Places.read<Future<Map<String, List<String>>> Function()>('ranking.top', 'top')!;
}

void main() {
  test('ranking.top is registered by the ranking feature and answers the first three of wealth and games', () async {
    final top = _reader(Right(_ok()));
    final faces = await top();
    expect(faces['wealth'], ['s1', 's2', 's3']);
    expect(faces['games'], ['g1', 'g2', 'g3']);
  });

  test('a failed read throws (the squares stay empty)', () async {
    final top = _reader(const Left(NetworkExceptions()));
    expect(top(), throwsA(isA<StateError>()));
  });
}
