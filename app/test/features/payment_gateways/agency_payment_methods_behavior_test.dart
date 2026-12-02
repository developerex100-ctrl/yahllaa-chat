// The agent's own payment methods (owner 2026-11-16): what each command sends (the endpoint and the body), what the editor does with a press (the
// order the arrows send, the name and the picture that must be there, the 80-character name, the first load that is empty or fails) and what a list
// card reads.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/payment_gateways/charge_agency_end_points.dart';
import 'package:general/src/features/payment_gateways/data/model/agency_payment_method_model.dart';
import 'package:general/src/features/payment_gateways/data/model/shipping_agents_full_data.dart';
import 'package:general/src/features/payment_gateways/data/remotely_data_source/charge_agency_remote_data_source.dart';
import 'package:general/src/features/payment_gateways/presentation/charge_agency/agency_payment_methods_section.dart';

/// Records every call and answers with the body the server sends.
class _Dio implements DioFactory {
  final List<({String method, String path, dynamic data})> calls = [];
  List<Map<String, dynamic>> listAnswer = [];
  bool fail = false;

  @override
  Future<Response<dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    Map<String, dynamic>? headers,
    Duration? cacheDuration,
    bool forceRefresh = false,
    CancelToken? cancelToken,
    ProgressCallback? onSendProgress,
  }) async {
    calls.add((method: 'GET', path: path, data: null));
    return Response<dynamic>(requestOptions: RequestOptions(path: path), data: {'success': true, 'data': listAnswer});
  }

  @override
  Future<Response<dynamic>> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    Map<String, dynamic>? headers,
    ProgressCallback? onSendProgress,
  }) async {
    calls.add((method: 'POST', path: path, data: data));
    return Response<dynamic>(requestOptions: RequestOptions(path: path), data: {'success': true, 'data': {}});
  }

  @override
  Future<Response<dynamic>> delete(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    Map<String, dynamic>? headers,
    ProgressCallback? onSendProgress,
  }) async {
    calls.add((method: 'DELETE', path: path, data: data));
    return Response<dynamic>(requestOptions: RequestOptions(path: path), data: {'success': true, 'data': []});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

/// The data source the editor talks to: it keeps what the agent has and records what the editor asked for.
class _Source implements BaseChargeAgencyRemoteDataSource {
  _Source(this.methods);

  List<AgencyPaymentMethodModel> methods;
  int failReads = 0;
  final List<List<int>> reorders = [];
  final List<({String name, File image})> added = [];
  final List<int> removed = [];

  @override
  Future<List<AgencyPaymentMethodModel>> fetchAgencyPaymentMethods() async {
    if (failReads > 0) {
      failReads--;
      throw Exception('offline');
    }
    return methods;
  }

  @override
  Future<void> reorderAgencyPaymentMethods(List<int> ids) async => reorders.add(ids);

  @override
  Future<void> addAgencyPaymentMethod({required String name, required File image}) async => added.add((name: name, image: image));

  @override
  Future<void> removeAgencyPaymentMethod(int id) async => removed.add(id);

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

AgencyPaymentMethodModel _m(int id, String name) => AgencyPaymentMethodModel(id: id, name: name, image: '', sort: id);

Widget _host(Widget child, {Locale? locale, double width = 360}) => ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(
        locale: locale,
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: MediaQuery(
          data: MediaQueryData(size: Size(width, 800)),
          child: Scaffold(body: SingleChildScrollView(child: Padding(padding: const EdgeInsets.all(8), child: child))),
        ),
      ),
    );

AppIconButton _arrow(WidgetTester tester, IconData icon, int row) =>
    tester.widget<AppIconButton>(find.byWidgetPredicate((w) => w is AppIconButton && w.icon == icon).at(row));

void main() {
  group('what each command sends', () {
    late _Dio dio;
    late ChargeAgencyRemotelyDataSource source;

    setUp(() {
      dio = _Dio();
      source = ChargeAgencyRemotelyDataSource(dio);
    });

    test('the list is a GET on the agent\'s own endpoint', () async {
      dio.listAnswer = [
        {'id': 3, 'name': 'Instapay', 'image': 'a.png', 'sort': 1},
      ];
      final list = await source.fetchAgencyPaymentMethods();
      expect(dio.calls.single.method, 'GET');
      expect(dio.calls.single.path, ChargeAgencyEndPoints.agencyPaymentMethods);
      expect(list.single.name, 'Instapay');
    });

    test('add is a POST with the name and the picture as a form', () async {
      final tmp = await Directory.systemTemp.createTemp('pm');
      final file = File('${tmp.path}/logo.png')..writeAsBytesSync([1, 2, 3]);
      await source.addAgencyPaymentMethod(name: 'بنك مصر', image: file);
      final call = dio.calls.single;
      expect(call.method, 'POST');
      expect(call.path, ChargeAgencyEndPoints.agencyPaymentMethods);
      final form = call.data as FormData;
      expect(form.fields.map((f) => '${f.key}=${f.value}'), contains('name=بنك مصر'));
      expect(form.files.map((f) => f.key), ['image']);
      expect(form.files.single.value.filename, 'logo.png');
    });

    test('edit is a POST on the method\'s own address, and a name alone sends no picture', () async {
      await source.editAgencyPaymentMethod(id: 7, name: 'New name');
      final call = dio.calls.single;
      expect(call.method, 'POST');
      expect(call.path, ChargeAgencyEndPoints.agencyPaymentMethod(7));
      final form = call.data as FormData;
      expect(form.fields.map((f) => f.key), ['name']);
      expect(form.files, isEmpty);
    });

    test('delete is a DELETE on the method\'s own address', () async {
      await source.removeAgencyPaymentMethod(7);
      expect(dio.calls.single.method, 'DELETE');
      expect(dio.calls.single.path, ChargeAgencyEndPoints.agencyPaymentMethod(7));
    });

    test('reorder is a POST of the ids in the new order', () async {
      await source.reorderAgencyPaymentMethods([2, 1, 3]);
      final call = dio.calls.single;
      expect(call.method, 'POST');
      expect(call.path, ChargeAgencyEndPoints.agencyPaymentMethodsReorder);
      expect(call.data, {'ids': [2, 1, 3]});
    });
  });

  group('the editor', () {
    testWidgets('an arrow sends the order it makes, and the first row cannot go up nor the last go down', (tester) async {
      final source = _Source([_m(1, 'a'), _m(2, 'b'), _m(3, 'c')]);
      await tester.pumpWidget(_host(AgencyPaymentMethodsEditor(source: source)));
      await tester.pumpAndSettle();

      expect(_arrow(tester, Icons.keyboard_arrow_up, 0).onPressed, isNull, reason: 'the first row has nowhere to go up');
      expect(_arrow(tester, Icons.keyboard_arrow_down, 2).onPressed, isNull, reason: 'the last row has nowhere to go down');

      _arrow(tester, Icons.keyboard_arrow_down, 0).onPressed!();
      await tester.pumpAndSettle();
      expect(source.reorders.last, [2, 1, 3], reason: 'the first row went down one place');

      _arrow(tester, Icons.keyboard_arrow_up, 2).onPressed!();
      await tester.pumpAndSettle();
      expect(source.reorders.last, [1, 3, 2], reason: 'the last row went up one place');

      _arrow(tester, Icons.keyboard_arrow_up, 1).onPressed!();
      await tester.pumpAndSettle();
      expect(source.reorders.last, [2, 1, 3], reason: 'the middle row went up one place');
      expect(source.reorders.length, 3);
    });

    testWidgets('the first load that finds nothing says there are none yet', (tester) async {
      await tester.pumpWidget(_host(AgencyPaymentMethodsEditor(source: _Source([]))));
      await tester.pumpAndSettle();
      expect(find.text('No payment methods yet'), findsOneWidget);
      expect(find.text('Could not load your payment methods'), findsNothing);
    });

    testWidgets('a first load that fails is an error with a retry, never "none yet"; the retry loads them', (tester) async {
      final source = _Source([_m(1, 'Instapay')])..failReads = 1;
      await tester.pumpWidget(_host(AgencyPaymentMethodsEditor(source: source)));
      await tester.pumpAndSettle();

      expect(find.text('Could not load your payment methods'), findsOneWidget);
      expect(find.text('No payment methods yet'), findsNothing);
      expect(find.text('Instapay'), findsNothing);

      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Instapay'), findsOneWidget);
      expect(find.text('Could not load your payment methods'), findsNothing);
    });

    testWidgets('add: no name or no picture sends nothing; both send the trimmed name and the picture; the name stops at 80', (tester) async {
      final source = _Source([]);
      final picture = File('${Directory.systemTemp.path}/pick.png');
      File? next;
      await tester.pumpWidget(_host(AgencyPaymentMethodsEditor(source: source, pickImage: () async => next)));
      await tester.pumpAndSettle();

      Future<void> open() async {
        await tester.tap(find.text('Add a payment method'));
        await tester.pumpAndSettle();
      }

      Future<void> confirm() async {
        await tester.tap(find.byWidgetPredicate((w) => w is Text && (w.data == 'Confirm' || w.data == 'OK' || w.data == 'Save')).first);
        await tester.pumpAndSettle();
      }

      // a name and no picture
      await open();
      await tester.enterText(find.byType(TextField), '  Vodafone Cash  ');
      await confirm();
      expect(source.added, isEmpty, reason: 'no picture');

      // a picture and no name
      next = picture;
      await tester.tap(find.text('Pick a picture'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '   ');
      await confirm();
      expect(source.added, isEmpty, reason: 'no name');

      // the name stops at the server's 80
      await tester.enterText(find.byType(TextField), 'x' * 120);
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text.length, AgencyPaymentMethodsEditor.maxName);
      expect(AgencyPaymentMethodsEditor.maxName, 80);

      await tester.enterText(find.byType(TextField), '  Vodafone Cash  ');
      await confirm();
      expect(source.added.single.name, 'Vodafone Cash');
      expect(source.added.single.image, picture);
    });
  });

  group('what a list card reads and draws', () {
    test('the search answer carries the agent\'s own methods and nothing about countries', () {
      final agent = ShippingAgentsFullDataModel.fromJson({
        'agency_id': 5,
        'id': 9,
        'name': 'Nile coins',
        'payment_methods': [
          {'id': 1, 'name': 'Instapay', 'image': 'a.png', 'sort': 1},
          {'id': 2, 'name': 'بنك مصر', 'image': 'b.png', 'sort': 2},
        ],
      });
      expect(agent.paymentMethods.map((m) => m.name), ['Instapay', 'بنك مصر']);
      expect(ShippingAgentsFullDataModel.fromJson({'agency_id': 5}).paymentMethods, isEmpty);
      expect(ShippingAgentsFullDataModel.fromMap({'id': 5, 'payment_methods': 'x'}).paymentMethods, isEmpty);
    });

    testWidgets('the strip shows four pictures and a count of the rest, at 360 and in Arabic', (tester) async {
      final methods = [for (var i = 1; i <= 6; i++) _m(i, 'm$i')];
      for (final locale in [const Locale('en'), const Locale('ar')]) {
        await tester.pumpWidget(_host(AgencyPaymentMethodsStrip(methods: methods), locale: locale, width: 360));
        await tester.pumpAndSettle();
        expect(find.byType(EntityImage), findsNWidgets(4), reason: locale.languageCode);
        expect(find.text('+2'), findsOneWidget, reason: locale.languageCode);
        expect(tester.takeException(), isNull, reason: 'no overflow at 360 in ${locale.languageCode}');
      }
    });

    testWidgets('the method cards wrap at 360 in Arabic without an overflow', (tester) async {
      final methods = [for (var i = 1; i <= 7; i++) _m(i, 'طريقة دفع رقم $i')];
      await tester.pumpWidget(_host(AgencyPaymentMethodsView(methods: methods), locale: const Locale('ar'), width: 360));
      await tester.pumpAndSettle();
      expect(find.byType(AgencyPaymentMethodCard), findsNWidgets(7));
      expect(tester.takeException(), isNull);
    });
  });
}
