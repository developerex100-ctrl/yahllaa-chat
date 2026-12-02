// Owner decision 11-27: the mico Audio page has three tabs like the home's, Follow / Trend / New, and New is the rooms opened in the last days (the server's
// `last_create` list). The body asks for that list when it is built, and shows the empty panel (and no row) while there is none.
import 'dart:async';

import 'package:dartz/dartz.dart' show Right;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/base_response.dart';
import 'package:general/src/core/network/network_exceptions.dart';
import 'package:general/src/features/room/data/model/room_model.dart';
import 'package:general/src/features/room/domain/use_case/fetch_rooms_uc.dart';
import 'package:general/src/features/room/home_looks/mico/mico_new_rooms_body.dart';
import 'package:general/src/features/room/presentation/home_rooms/bloc/home_bloc.dart';
import 'package:general/src/features/room/room_params.dart';

class _Rooms implements FetchRoomsUC {
  final List<RoomsParameterUC> asked = [];

  @override
  dynamic noSuchMethod(Invocation i) {
    asked.add(i.positionalArguments.first as RoomsParameterUC);
    return Future.value(
      Right<NetworkExceptions, BaseResponse<List<RoomModel>>>(
        BaseResponse<List<RoomModel>>(success: true, message: '', data: const <RoomModel>[], paginates: const PaginatesModel(currentPage: 1, lastPage: 1)),
      ),
    );
  }
}

void main() {
  testWidgets('the New tab asks for the newly opened rooms (last_create), and with none draws the empty panel', (tester) async {
    final rooms = _Rooms();
    final bloc = HomeBloc(rooms);
    addTearDown(bloc.close);

    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) => MaterialApp(home: Scaffold(body: MicoNewRoomsBody(bloc: bloc))),
    ));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));

    expect(rooms.asked.map((p) => p.type), [TypeGetRooms.lastCreate], reason: 'one request, for the new rooms');
    expect(find.byKey(const ValueKey('mico_new_rooms_empty')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
