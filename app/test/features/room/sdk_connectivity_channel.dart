import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// utd_stream_sdk 0.5.3 listens to the network (connectivity_plus) once the media engine starts to resume, so its return is quick. The platform side is
/// not in a widget test: without an answer on those two channels the listen/cancel throws MissingPluginException and the test fails. Use as `setUp(mockSdkConnectivityChannel)`.
void mockSdkConnectivityChannel() {
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const status = MethodChannel('dev.fluttercommunity.plus/connectivity_status');
  const check = MethodChannel('dev.fluttercommunity.plus/connectivity');
  messenger.setMockMethodCallHandler(status, (call) async => null);
  messenger.setMockMethodCallHandler(check, (call) async => <String>['wifi']);
  addTearDown(() {
    messenger.setMockMethodCallHandler(status, null);
    messenger.setMockMethodCallHandler(check, null);
  });
}
