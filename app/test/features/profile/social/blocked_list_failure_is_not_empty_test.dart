import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/model/user_model.dart';
import 'package:general/src/features/profile/social/data/data_source/social_remote_data_source.dart';
import 'package:general/src/features/profile/social/social_setup.dart';
import 'package:get_it/get_it.dart';

class _Remote extends Fake implements SocialRemoteDataSource {
  _Remote(this.fails);
  final bool fails;

  @override
  Future<List<UserModel>> blocked() async {
    if (fails) throw Exception('offline');
    return [UserModel.fromJson(const {'id': 5, 'name': 'Zed'})];
  }
}

void main() {
  Future<Map<String, Object?>> askList({required bool fails}) async {
    final di = GetIt.asNewInstance();
    Places.clear();
    addTearDown(Places.clear);
    registerSocialDependencies(di);
    di.unregister<SocialRemoteDataSource>();
    di.registerSingleton<SocialRemoteDataSource>(_Remote(fails));
    return (await Places.call('social.blocks', {'op': 'list'}))!;
  }

  test('a failed blocked-list call says so, it does not pass for "nobody is blocked"', () async {
    final answer = await askList(fails: true);
    expect(answer['ok'], isFalse);
    expect(answer['error'], isA<String>());
    expect((answer['error'] as String).isNotEmpty, isTrue);
  });

  test('a blocked-list call that works hands the people over', () async {
    final answer = await askList(fails: false);
    expect(answer['ok'], isTrue);
    expect((answer['users'] as List).length, 1);
  });
}
