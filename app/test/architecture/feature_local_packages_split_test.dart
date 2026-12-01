import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A feature whose deps.yaml points at a local package (`path: packages/<name>/...`) must own that package for the split
/// (_ops/github-split/build.py: `packages/<name>` goes to the repos of the features that list a component called `<name>`, or
/// to the feature whose folder is called `<name>`). Without an owner the package is left out of every feature repo and the
/// developer's `feature.sh install` fails with "flutter_vap2 from path which doesn't exist".
void main() {
  String clean(String p) => p.replaceAll(r'\', '/');

  test('every local package named by a feature deps.yaml has an owner the split knows', () {
    final features = <String, Map<String, Object>>{};
    for (final f in Directory('lib/src/features').listSync(recursive: true).whereType<File>()) {
      if (!clean(f.path).endsWith('/feature.yaml')) continue;
      final text = f.readAsStringSync();
      final id = RegExp(r'^id:\s*(\w+)', multiLine: true).firstMatch(text)!.group(1)!;
      final comps = RegExp(r'^components:\s*\[(.*)\]', multiLine: true).firstMatch(text)?.group(1) ?? '';
      final dir = clean(f.path).substring(0, clean(f.path).lastIndexOf('/'));
      features[id] = {'dir': dir, 'components': comps.split(',').map((c) => c.trim()).where((c) => c.isNotEmpty).toSet()};
    }
    expect(features, contains('animated_media'));
    final problems = <String>[];
    for (final e in features.entries) {
      final deps = File('${e.value['dir']}/deps.yaml');
      if (!deps.existsSync()) continue;
      final pkgs = RegExp(r'path:\s*packages/([\w\-]+)').allMatches(deps.readAsStringSync()).map((m) => m.group(1)!).toSet();
      for (final pkg in pkgs) {
        final folderOwner = features.values.any((v) => clean(v['dir'] as String).endsWith('/features/$pkg'));
        final component = File('lib/src/components/$pkg/component.yaml');
        final listed = (e.value['components'] as Set<String>).contains(pkg);
        final componentOwns = component.existsSync() && RegExp(r'^\s*-\s*packages/' + pkg + r'\s*$', multiLine: true).hasMatch(component.readAsStringSync());
        if (!folderOwner && !(listed && componentOwns)) {
          problems.add('${e.key}: packages/$pkg has no owner (list a component "$pkg" whose component.yaml has `paths: - packages/$pkg`, or name the feature folder "$pkg")');
        }
      }
    }
    expect(problems, isEmpty);
  });

  test('animated_media owns packages/animation_player and the three forks are there', () {
    expect(File('lib/src/components/animation_player/component.yaml').readAsStringSync(), contains('packages/animation_player'));
    for (final p in ['pag', 'flutter_vap2', 'alpha_player_plugin']) {
      expect(File('packages/animation_player/$p/pubspec.yaml').existsSync(), isTrue, reason: p);
    }
  });
}
