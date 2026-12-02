import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/slots.dart';
import 'package:general/src/features/room/presentation/room_app_root.dart';
import 'package:utd_audio_room_kit/utd_audio_room_kit.dart';

/// App wave5e #351 (E14-3): what the room and its music put in the build is
/// declared by the features (deps.yaml, assets.yaml) and the app-root wrapper is
/// the room's, not the base's.

({Set<String> deps, Set<String> overrides}) _packages(String path) {
  final deps = <String>{};
  final overrides = <String>{};
  Set<String>? into;
  for (final line in File(path).readAsLinesSync()) {
    if (line.startsWith('pubspec_dependencies:')) {
      into = deps;
    } else if (line.startsWith('pubspec_overrides:')) {
      into = overrides;
    } else {
      final m = RegExp(r'^  ([A-Za-z0-9_]+):').firstMatch(line);
      if (m != null) into?.add(m.group(1)!);
    }
  }
  return (deps: deps, overrides: overrides);
}

List<String> _assets(String path) => [
      for (final line in File(path).readAsLinesSync())
        if (line.startsWith('  - ')) line.substring(4).trim(),
    ];

Set<String> _importedPackages(String dir, {List<String> skip = const []}) {
  final found = <String>{};
  final re = RegExp(r"^(?:import|export)\s+'package:([a-z0-9_]+)/", multiLine: true);
  for (final f in Directory(dir).listSync(recursive: true).whereType<File>()) {
      final p = f.uri.toString();
    if (!p.endsWith('.dart') || skip.any(p.contains)) continue;
    for (final m in re.allMatches(f.readAsStringSync())) {
      found.add(m.group(1)!);
    }
  }
  return found;
}

void main() {
  const room = 'lib/src/features/room';
  const music = 'lib/src/features/music';

  tearDown(appRootWrappers.clear);

  group('the app-root wrapper is the room\'s', () {
    testWidgets('with the room it draws the kit\'s pop scope around the app, without it the app as it is', (t) async {
      await t.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: wrapAppRoot(const SizedBox(key: ValueKey('app'))),
      ));
      expect(find.byType(UTDMiniPopScope), findsNothing);
      expect(find.byKey(const ValueKey('app')), findsOneWidget);

      appRootWrappers.register(roomMiniPopScope);
      await t.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: wrapAppRoot(const SizedBox(key: ValueKey('app'))),
      ));
      expect(find.byType(UTDMiniPopScope), findsOneWidget);
      expect(find.byKey(const ValueKey('app')), findsOneWidget);
    });

    test('the room module registers it and the base no longer imports the audio kit for it', () {
      final module = File('$room/room_module.dart').readAsStringSync();
      expect(module.contains('appRootWrappers.register(roomMiniPopScope)'), isTrue);
      expect(roomMiniPopScope.feature, 'voice_rooms');
      expect(File('lib/src/core/app.dart').readAsStringSync().contains('utd_audio_room_kit'), isFalse);
    });
  });

  group('deps.yaml', () {
    test('every package the room declares is imported by the room, bar the Stream webrtc fork', () {
      final declared = _packages('$room/deps.yaml');
      final imported = _importedPackages(room, skip: ['/live/']);
      // room_native is the room's Android/iOS half: a plugin, nothing in Dart imports it.
      final unused = declared.deps.difference({...imported, 'room_native'});
      expect(unused, isEmpty, reason: 'declared but not imported by the room');
      expect(declared.overrides.difference({...imported, 'flutter_webrtc'}), isEmpty);
      expect(declared.overrides.contains('flutter_webrtc'), isTrue,
          reason: 'the UTD Stream fork is the room\'s too (the kits need it)');
    });

    test('every package the music declares is imported by the music', skip: File('$music/deps.yaml').existsSync() ? null : 'the music is not installed', () {
      final declared = _packages('$music/deps.yaml');
      final imported = _importedPackages(music);
      expect(declared.deps.difference(imported), isEmpty);
      expect(declared.overrides.difference(imported), isEmpty);
    });

    test('the audio kit is declared by the room (the base stopped importing it)', () {
      expect(_packages('$room/deps.yaml').deps.contains('utd_audio_room_kit'), isTrue);
    });
  });

  group('assets.yaml', () {
    for (final feature in [room, music]) {
      test('$feature: every declared asset exists and is listed once', skip: File('$feature/assets.yaml').existsSync() ? null : '$feature is not installed', () {
        final assets = _assets('$feature/assets.yaml');
        expect(assets, isNotEmpty);
        expect(assets.toSet().length, assets.length);
        for (final a in assets) {
          expect(FileSystemEntity.typeSync(a), isNot(FileSystemEntityType.notFound), reason: a);
        }
      });
    }
  });
}
