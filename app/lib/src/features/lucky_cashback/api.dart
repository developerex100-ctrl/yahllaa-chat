library lucky_cashback_api;

import 'package:general/src/features/lucky_cashback/presentation/lucky_cashback_controller.dart';

/// The public face of the lucky cashback add-on. Import this file and nothing else under `features/lucky_cashback/`.
///
/// A place that wants the pictures inside its own Stack (instead of the app shell's layer) puts a [LuckyCashbackOverlay] there; a
/// place that receives the round frame itself hands it to `LuckyCashbackController.instance?.showFrame(frame)`; a chat that lists
/// finished combos draws a [LuckyWinLine].
export 'package:general/src/features/lucky_cashback/domain/lucky_cashback_config.dart';
export 'package:general/src/features/lucky_cashback/domain/lucky_cashback_outcome.dart';
export 'package:general/src/features/lucky_cashback/presentation/lucky_cashback_controller.dart';
export 'package:general/src/features/lucky_cashback/presentation/view/lucky_cashback_overlay.dart';
export 'package:general/src/features/lucky_cashback/presentation/view/widgets/lucky_combo_strip.dart';
export 'package:general/src/features/lucky_cashback/presentation/view/widgets/lucky_keep_giving_button.dart';
export 'package:general/src/features/lucky_cashback/presentation/view/widgets/lucky_win_banner.dart';
export 'package:general/src/features/lucky_cashback/presentation/view/widgets/lucky_win_orb.dart';

/// True while the lucky cashback add-on is installed.
bool get luckyCashbackInstalled => LuckyCashbackController.instance != null;
