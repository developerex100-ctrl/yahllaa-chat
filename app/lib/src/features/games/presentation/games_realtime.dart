import 'package:general/src/core/realtime/realtime_event_handlers.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/core/user_data/user_data_bloc.dart';

/// The realtime event the games feature owns. The base dispatcher hands it
/// over by name; nothing outside this feature knows what it does.

/// The server flipped what this user may do with games (joined an agency, got
/// the role…): the live `game_available` / invite-code flags follow it.
final RealtimeEventHandler gameStatusHandler = RealtimeEventHandler(
  id: 'status-user',
  feature: 'games',
  handle: (payload) {
    if (payload is! Map) return;
    final data = Map<String, dynamic>.from(payload);
    if (data.isEmpty) return;
    final current = MyDataModel.getInstance();
    if (kDebugMode) Methods.printLog('Game status =====> $data');
    // every key the status carries is a field of the user some feature owns: kept as it came
    MyDataModel.updateInstance(extras: current.extras.merge(data, const {}));
    di<FetchUserDataBloc>()
        .add(UpdateLocalDataEvent(userEntity: MyDataModel.getInstance()));
  },
);
