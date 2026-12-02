import 'package:general/src/core/base/look.dart';
import 'package:general/src/features/gift/gift_look.dart';

/// 'classic' | 'modern' | '' (no look chosen at all).
void chooseSheetLook(String look) =>
    Look.apply(look.isEmpty ? const <String, String>{} : {GiftSheetLook.point: look});

void resetLookChoice() => Look.reset();
