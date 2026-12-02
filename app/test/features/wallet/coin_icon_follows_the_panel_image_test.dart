import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:general/src/core/base/place_widget.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/constants/end_points.dart';
import 'package:general/src/features/wallet/presentation/coin_icon.dart';
import 'package:general/src/features/wallet/wallet_assets.dart';
import 'package:general/src/features/wallet/wallet_module.dart';

// The coin of the app is ONE picture: the one the admin uploads in the wallet settings (the server mirrors it to `<storage>/coin.png`), else the
// wallet's baked default. When the admin uploads another, every coin in the app shows it, and no screen brings a coin of its own.

// a 2x2 png, two colours: two different files stand for "the old coin" and "the new coin"
const _pngRed = [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 2, 0, 0, 0, 2, 8, 6, 0, 0, 0, 114, 182, 13, 36, 0, 0, 0, 21, 73, 68, 65, 84, 120, 156, 99, 252, 207, 192, 240, 159, 129, 129, 129, 129, 9, 68, 128, 48, 0, 31, 23, 2, 2, 2, 71, 179, 20, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130];
const _pngBlue = [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 2, 0, 0, 0, 2, 8, 6, 0, 0, 0, 114, 182, 13, 36, 0, 0, 0, 21, 73, 68, 65, 84, 120, 156, 99, 100, 96, 248, 255, 159, 129, 129, 129, 129, 9, 68, 128, 48, 0, 29, 25, 2, 2, 177, 103, 145, 246, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130];

ImageProvider _imageOf(WidgetTester tester) => tester.widget<Image>(find.byType(Image).first).image;

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
  await tester.pump();
}

void main() {
  late Directory dir;
  late File oldCoin;
  late File newCoin;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('coin_icon_');
    oldCoin = File('${dir.path}/old.png')..writeAsBytesSync(_pngRed);
    newCoin = File('${dir.path}/new.png')..writeAsBytesSync(_pngBlue);
    EndPoints.setStorageBaseUrl('https://media.test/files');
    CoinIcon.debugReset();
  });

  tearDown(() {
    CoinIcon.debugReset();
    dir.deleteSync(recursive: true);
  });

  Widget host(Widget child) => Directionality(textDirection: TextDirection.ltr, child: Center(child: child));

  testWidgets('before the panel image lands, the baked default coin shows (never an empty slot)', (tester) async {
    CoinIcon.debugCached = (_) async => null;
    CoinIcon.debugDownload = (_) async => null;
    await tester.pumpWidget(host(const CoinIcon(size: 20)));
    await _settle(tester);
    final image = _imageOf(tester);
    expect(image, isA<AssetImage>());
    expect((image as AssetImage).assetName, WalletAssets.coin);
  });

  testWidgets('the coin is read from <storage>/coin.png, and the admin changing the image shows the NEW one in every live coin icon', (tester) async {
    final asked = <String>[];
    var current = oldCoin;
    CoinIcon.debugCached = (_) async => null;
    CoinIcon.debugDownload = (url) async {
      asked.add(url);
      return current;
    };
    await tester.pumpWidget(host(const Column(mainAxisSize: MainAxisSize.min, children: [CoinIcon(size: 20), CoinIcon(size: 30)])));
    await _settle(tester);
    expect(asked, ['https://media.test/files/coin.png']);
    for (final image in tester.widgetList<Image>(find.byType(Image))) {
      expect((image.image as FileImage).file.path, oldCoin.path);
    }

    // the admin uploads another coin: the server overwrites coin.png; the next session downloads it again
    current = newCoin;
    await tester.runAsync(CoinIcon.debugRefresh);
    await tester.pump();
    final images = tester.widgetList<Image>(find.byType(Image)).toList();
    expect(images.length, 2);
    for (final image in images) {
      expect((image.image as FileImage).file.path, newCoin.path, reason: 'every coin shows the picture the admin uploaded last');
    }
  });

  testWidgets('a feature cannot bring a coin of its own: the place ignores fallbackAsset, fallbackKind and the old coin kinds', (tester) async {
    Places.clearPlace('wallet.coin_icon');
    WalletModule().registerDependencies(GetIt.asNewInstance()..allowReassignment = true);
    CoinIcon.debugCached = (_) async => null;
    CoinIcon.debugDownload = (_) async => null;
    final asks = <Map<String, Object?>>[
      {'size': 20.0, 'fallbackAsset': 'lib/src/features/gift/assets/icons/tiger_coin_icon.png'},
      {'size': 20.0, 'fallbackKind': 'coinsVip'},
      {'size': 20.0, 'fallbackKind': 'coinsIcon'},
      {'size': 20.0, 'kind': 'coinsVip'},
      {'size': 20.0, 'kind': 'coin'},
      {'width': 20.0, 'height': 20.0},
    ];
    for (final args in asks) {
      await tester.pumpWidget(host(PlaceWidget('wallet.coin_icon', args: args)));
      await _settle(tester);
      expect(find.byType(CoinIcon), findsOneWidget, reason: '$args');
      final image = _imageOf(tester);
      expect(image, isA<AssetImage>(), reason: '$args');
      expect((image as AssetImage).assetName, WalletAssets.coin, reason: '$args');
    }
    Places.clearPlace('wallet.coin_icon');
  });

  testWidgets('a panel file that is not a picture (a broken download) shows the baked default, not an empty square', (tester) async {
    final broken = File('${dir.path}/broken.png')..writeAsBytesSync([0, 1, 2, 3, 4, 5]);
    CoinIcon.debugCached = (_) async => null;
    CoinIcon.debugDownload = (_) async => broken;
    await tester.pumpWidget(host(const CoinIcon(size: 20)));
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    final assets = [for (final image in tester.widgetList<Image>(find.byType(Image))) if (image.image is AssetImage) (image.image as AssetImage).assetName];
    expect(assets, [WalletAssets.coin], reason: 'the broken file fell back to the one baked coin');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a place that names no size draws a 16 coin, never the pixels of the file', (tester) async {
    Places.clearPlace('wallet.coin_icon');
    WalletModule().registerDependencies(GetIt.asNewInstance()..allowReassignment = true);
    CoinIcon.debugCached = (_) async => null;
    CoinIcon.debugDownload = (_) async => null;
    await tester.pumpWidget(host(const PlaceWidget('wallet.coin_icon', args: {'scale': 20})));
    await _settle(tester);
    expect(tester.getSize(find.byType(Image).first), const Size(16, 16));
    Places.clearPlace('wallet.coin_icon');
  });
}
