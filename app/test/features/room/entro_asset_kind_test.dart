// The entrance banner picks its player from the PATH of the wabble's
// URL. PNG/JPG/WebP/GIF are images, MP4 a muted video, PAG only behind
// features.pag, SVGA as before; anything else logs why and falls back to the
// default wabble.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/features/room/engine/show_entro_widget.dart';

EntranceAssetKind _k(String? u, {bool pag = false}) =>
    entranceAssetKind(u, pagEnabled: pag);

void main() {
  group('extension is read from the path', () {
    test('query string and fragment never hide it', () {
      expect(entranceExtension('https://c/f/w.webp?v=3&sig=a.b'), 'webp');
      expect(entranceExtension('https://c/f/w.png#x.svga'), 'png');
      expect(entranceExtension('files/w.GIF?x=1'), 'gif');
    });
    test('case does not matter, dots in folders do not count', () {
      expect(entranceExtension('https://c/v1.2/w.SVGA'), 'svga');
      expect(entranceExtension('https://c/v1.2/noext'), '');
      expect(entranceExtension('https://c/v1.2/noext?f=a.png'), '');
      expect(entranceExtension(null), '');
      expect(entranceExtension('  '), '');
    });
  });

  group('kind', () {
    test('SVGA family', () {
      for (final e in ['svga', 'zz', 'zzz', 'SVGA']) {
        expect(_k('a/w.$e'), EntranceAssetKind.svga, reason: e);
      }
    });
    test('PNG, JPG, JPEG, WebP and GIF are all an image', () {
      for (final e in ['png', 'jpg', 'jpeg', 'webp', 'gif', 'WEBP']) {
        expect(_k('a/w.$e?v=1'), EntranceAssetKind.image, reason: e);
      }
    });
    test('MP4 is a video, with or without a query', () {
      expect(_k('a/w.mp4'), EntranceAssetKind.mp4);
      expect(_k('https://c/w.MP4?t=9'), EntranceAssetKind.mp4);
    });
    test('PAG only while features.pag is on', () {
      expect(_k('a/w.pag', pag: true), EntranceAssetKind.pag);
      expect(_k('a/w.pag', pag: false), EntranceAssetKind.unknown);
    });
    test('anything else is unknown, and has no player name', () {
      for (final u in ['a/w.bmp', 'a/w.vap', 'a/w', '', null]) {
        expect(_k(u, pag: true), EntranceAssetKind.unknown, reason: '$u');
      }
      expect(entranceTypeName(EntranceAssetKind.unknown), isNull);
      expect(entranceTypeName(EntranceAssetKind.image), 'png');
      expect(entranceTypeName(EntranceAssetKind.mp4), 'mp4');
      expect(entranceTypeName(EntranceAssetKind.pag), 'pag');
      expect(entranceTypeName(EntranceAssetKind.svga), 'svga');
    });
  });

  group('the log line says why', () {
    test('unsupported format', () {
      final m = entranceUnsupportedMessage('a/w.bmp', pagEnabled: false);
      expect(m, contains('".bmp" is not supported'));
      expect(m, contains('a/w.bmp'));
      expect(m, contains('default wabble'));
    });
    test('PAG while the feature is off', () {
      expect(entranceUnsupportedMessage('a/w.pag', pagEnabled: false),
          contains('features.pag is off'));
    });
    test('no extension', () {
      expect(entranceUnsupportedMessage('a/w', pagEnabled: true),
          contains('no file extension'));
    });
  });

  test('the widget plays each kind with its own player', () {
    final src = File(
            'lib/src/features/room/engine/entrance_banner_view.dart')
        .readAsStringSync();
    expect(src, contains('EntranceAssetKind.mp4'));
    expect(src, contains('CacheVideoWidget('));
    expect(src, contains('muted: true'),
        reason: 'a banner clip must not play its soundtrack over the room');
    expect(src, contains('EntranceAssetKind.pag'));
    expect(src, contains('PagView('));
    expect(src, contains('PagFeature.enabled'));
    expect(src, isNot(contains(".endsWith('.png')")),
        reason: 'the old suffix check on the raw URL is gone');
    expect(src, contains('entranceUnsupportedMessage('));
  });
}
