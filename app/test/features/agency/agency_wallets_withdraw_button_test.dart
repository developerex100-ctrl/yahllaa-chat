import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/agency/agency_module.dart';
import 'package:general/src/features/agency/presentation/host_agency/view/component/withdraw/dollars_view.dart';
import 'package:general/src/features/agency/presentation/host_agency/view/component/withdraw/withdraw_screen.dart';
import 'package:general/src/features/agency/presentation/host_agency/view/component/withdraw/wallet_shared_widgets.dart';
import 'package:general/src/features/agency/agency_strings.dart';

import '../../support/recording_adapter.dart';

/// Answers every call with an empty list; the wallet's log asks it when the page opens.
class _Factory implements DioFactory {
  _Factory(this._dio);
  final Dio _dio;

  @override
  Future<Response<dynamic>> get(String path,
          {Map<String, dynamic>? queryParameters,
          Options? options,
          Map<String, dynamic>? headers,
          bool forceRefresh = false,
          Duration? cacheDuration,
          ProgressCallback? onSendProgress,
          CancelToken? cancelToken}) =>
      _dio.get(path, queryParameters: queryParameters, options: options);

  @override
  Future<Response<dynamic>> post(String path,
          {dynamic data, Map<String, dynamic>? queryParameters, Options? options, Map<String, dynamic>? headers, ProgressCallback? onSendProgress}) =>
      _dio.post(path, data: data, queryParameters: queryParameters, options: options);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The host's dollars card (in his agency page) has a Withdraw button only while the withdrawal add-on is installed: it leads there and to nothing of the old
/// withdrawal (`wallets/withdraw`).
void main() {
  setUpAll(() => Hive.init(Directory.systemTemp.createTempSync('agency_withdraw_hive').path));

  setUp(() async {
    Places.clearPlace('withdrawal.door');
    await di.reset();
    di.registerSingleton<DioFactory>(_Factory(Dio()..httpClientAdapter = RecordingAdapter(body: {'data': <dynamic>[]})));
    AgencyModule().registerDependencies(di);
  });

  tearDown(() async {
    Places.clearPlace('withdrawal.door');
    await di.reset();
  });

  Future<void> pump(WidgetTester t, {List<String>? pushed, Widget screen = const DollarsView()}) async {
    await t.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        onGenerateRoute: (s) {
          pushed?.add('${s.name ?? ''} ${s.arguments ?? ''}'.trim());
          return MaterialPageRoute(settings: s, builder: (_) => const SizedBox());
        },
        home: Scaffold(body: screen),
      ),
    ));
    await t.pump(const Duration(milliseconds: 300));
    t.takeException();
  }

  Finder withdraw() => find.byWidgetPredicate((w) => w is WalletActionButton && w.label == AgencyStrings.withdraw);

  testWidgets('no withdrawal add-on: the earnings wallet has no Withdraw button, and still has Send', (t) async {
    await pump(t);
    expect(find.byType(WalletActionButton), findsWidgets);
    expect(withdraw(), findsNothing);
  });

  testWidgets('with the add-on: the button is drawn and opens it, not the old withdrawal', (t) async {
    final pushed = <String>[];
    Places.register('withdrawal.door', PlaceEntry(id: 'withdrawal', data: {'load': () async {}}));
    await pump(t, pushed: pushed);
    expect(withdraw(), findsOneWidget);
    await t.tap(withdraw());
    await t.pump();
    await t.pump();
    expect(pushed.where((n) => n != '/'), ['/withdrawal {kind: host}'], reason: 'the own earnings of the host open on the host kind, with no name (the withdrawal says the general message)');
  });

  group('the agency wallet (WithdrawScreen)', () {
    testWidgets('no withdrawal add-on: no Withdraw button', (t) async {
      await pump(t, screen: const WithdrawScreen(isMySalary: false));
      expect(find.byType(WalletActionButton), findsWidgets);
      expect(withdraw(), findsNothing);
    });

    testWidgets('with the add-on: the button opens it on the agency wallet, not on the host', (t) async {
      final pushed = <String>[];
      Places.register('withdrawal.door', PlaceEntry(id: 'withdrawal', data: {'load': () async {}}));
      await pump(t, pushed: pushed, screen: const WithdrawScreen(isMySalary: false));
      expect(withdraw(), findsOneWidget);
      await t.tap(withdraw());
      await t.pump();
      await t.pump();
      expect(pushed.where((n) => n != '/'), ['/withdrawal {kind: host_agency, label: Agency Wallet}']);
    });
  });
}
