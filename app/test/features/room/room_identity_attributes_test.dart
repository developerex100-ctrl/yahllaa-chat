// The room's identity provider: what the session already holds about the people in it, announced when it changes, when someone leaves and when
// the session goes (the directory must learn that the answers built from it are no longer kept up). A fake kit stands in for the session.
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/room/engine/room_identity_attributes.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart' show UTDParticipant, UTDRoomController;

class _FakeKit implements RoomAttributesSource {
  _FakeKit([List<UTDParticipant> initial = const []]) : _people = List.of(initial);

  List<UTDParticipant> _people;
  bool connected = true;
  final StreamController<List<UTDParticipant>> stream = StreamController<List<UTDParticipant>>.broadcast(sync: true);
  final _Connection link = _Connection();

  @override
  bool get isConnected => connected;
  @override
  List<UTDParticipant> get participants => _people;
  @override
  Stream<List<UTDParticipant>> get participantsStream => stream.stream;
  @override
  Listenable get connection => link;

  void emit(List<UTDParticipant> people) {
    _people = people;
    stream.add(people);
  }

  void setConnected(bool value) {
    connected = value;
    link.fire();
  }
}

class _CountingNotifier extends ValueNotifier<UTDRoomController?> {
  _CountingNotifier() : super(null);
  int listeners = 0;
  @override
  void addListener(VoidCallback listener) {
    listeners++;
    super.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    listeners--;
    super.removeListener(listener);
  }
}

class _Connection extends ChangeNotifier {
  int get count => hasListeners ? 1 : 0;
  void fire() => notifyListeners();
}

UTDParticipant _p(String id, [Map<String, String> a = const {}]) => UTDParticipant(id: id, name: id, attributes: a);

void main() {
  late RoomIdentityAttributes provider;
  late List<String> told;
  late StreamSubscription<String> listening;

  setUp(() {
    provider = RoomIdentityAttributes();
    told = [];
    listening = provider.changes.listen(told.add);
  });

  tearDown(() async {
    provider.detach();
    await listening.cancel();
  });

  test('nothing attached: it answers nothing (null), the rows read the server', () {
    expect(provider.attributesOf('7'), isNull);
    expect(provider.isAttached, isFalse);
  });

  test('attached and connected: the attributes held for a user; a user not in the room is null; an empty map is an answer', () {
    final kit = _FakeKit([_p('7', {'vip': '3,9'}), _p('8')]);
    provider.attach(kit);

    expect(provider.attributesOf('7'), {'vip': '3,9'});
    expect(provider.attributesOf('8'), isEmpty);
    expect(provider.attributesOf('8'), isNotNull);
    expect(provider.attributesOf('99'), isNull);
  });

  test('not connected: null, whatever it held', () {
    final kit = _FakeKit([_p('7', {'vip': '3,9'})])..connected = false;
    provider.attach(kit);

    expect(provider.attributesOf('7'), isNull);
  });

  group('changes', () {
    test('a joiner and a rewritten attribute are announced; the same list again is not', () {
      final kit = _FakeKit([_p('7', {'vip': '1'})]);
      provider.attach(kit);

      kit.emit([_p('7', {'vip': '1'}), _p('8', {'lv': '2,2,2'})]);
      expect(told, ['8']);

      told.clear();
      kit.emit([_p('7', {'vip': '2'}), _p('8', {'lv': '2,2,2'})]);
      expect(told, ['7']);
      expect(provider.attributesOf('7'), {'vip': '2'});

      told.clear();
      kit.emit([_p('7', {'vip': '2'}), _p('8', {'lv': '2,2,2'})]);
      expect(told, isEmpty);
    });

    test('someone leaving is announced (the directory must stop trusting what it built)', () {
      final kit = _FakeKit([_p('7', {'vip': '1'}), _p('8')]);
      provider.attach(kit);

      kit.emit([_p('8')]);

      expect(told, ['7']);
      expect(provider.attributesOf('7'), isNull);
    });

    test('the connection dropping announces everyone and answers nothing; coming back announces everyone again', () {
      final kit = _FakeKit([_p('7', {'vip': '1'}), _p('8', {'vip': '2'})]);
      provider.attach(kit);

      kit.setConnected(false);
      expect(told..sort(), ['7', '8']);
      expect(provider.attributesOf('7'), isNull);

      told.clear();
      kit.setConnected(true);
      expect(told..sort(), ['7', '8']);
      expect(provider.attributesOf('7'), {'vip': '1'});
    });

    test('the session ending (detach) announces everyone it held, and holds nothing after', () {
      final kit = _FakeKit([_p('7', {'vip': '1'}), _p('8')]);
      provider.attach(kit);

      provider.detach();

      expect(told..sort(), ['7', '8']);
      expect(provider.attributesOf('7'), isNull);
      expect(provider.isAttached, isFalse);
    });
  });

  group('no leak', () {
    test('detach releases the listeners on the session; a late event reaches nobody', () async {
      final kit = _FakeKit([_p('7')]);
      provider.attach(kit);
      expect(kit.link.count, 1);
      expect(kit.stream.hasListener, isTrue);

      provider.detach();
      told.clear();

      expect(kit.link.count, 0);
      expect(kit.stream.hasListener, isFalse);
      kit.emit([_p('7', {'vip': '9'})]);
      kit.setConnected(false);
      expect(told, isEmpty);
    });

    test('a second session replaces the first: the first is released and its people announced', () {
      final first = _FakeKit([_p('7')]);
      final second = _FakeKit([_p('8', {'lv': '1,1,1'})]);
      provider.attach(first);

      provider.attach(second);

      expect(told, ['7']);
      expect(first.link.count, 0);
      expect(first.stream.hasListener, isFalse);
      expect(provider.attributesOf('8'), {'lv': '1,1,1'});
      expect(provider.attributesOf('7'), isNull);
    });
  });

  group('follow: the room controller comes and goes', () {
    test('attached while a controller exists (a minimize and restore change nothing), released when it is gone', () {
      final controller = ValueNotifier<_FakeKit?>(null);
      final kit = _FakeKit([_p('7', {'vip': '1'})]);
      final stop = provider.follow<_FakeKit>(controller, (k) => k);

      expect(provider.isAttached, isFalse);

      controller.value = kit;
      expect(provider.attributesOf('7'), {'vip': '1'});

      // the room is minimized and restored: the controller stays, the screen comes and goes, nothing changes here
      kit.emit([_p('7', {'vip': '1'})]);
      expect(told, isEmpty);
      expect(provider.attributesOf('7'), {'vip': '1'});

      // leaving the room clears the controller
      controller.value = null;
      expect(told, ['7']);
      expect(provider.isAttached, isFalse);
      expect(kit.link.count, 0);

      stop();
      controller.value = kit;
      expect(provider.isAttached, isFalse, reason: 'a stopped follow no longer attaches');
    });

    test('registering twice does not double the follow, and the provider is registered once', () {
      identityAttributeProviders.clear();
      final notifier = _CountingNotifier();

      RoomIdentityAttributes.register(notifier);
      RoomIdentityAttributes.register(notifier);

      expect(notifier.listeners, 1);
      expect(identityAttributeProviders.all.where((p) => p.id == 'room.session'), hasLength(1));
      identityAttributeProviders.clear();
    });
  });

  group('the wiring', () {
    final module = File('lib/src/features/room/room_module.dart').readAsStringSync().replaceAll(RegExp(r'\s+'), ' ');
    final screen = File('lib/src/features/room/presentation/room_screen.dart').readAsStringSync().replaceAll(RegExp(r'\s+'), ' ');

    test('the room module registers it on the controller notifier', () {
      expect(module.contains('RoomIdentityAttributes.register(RoomData.instance.utdControllerNotifier);'), isTrue);
    });

    test('the room keeps writing its own attributes until the switch is on (userInRoomAttributes stays)', () {
      expect(screen.contains('userInRoomAttributes: _ownSeatAttributes(),'), isTrue);
    });
  });
}
