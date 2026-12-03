part of '../old_rank_screen.dart';

class OldInnerTabBar extends StatelessWidget {
  final TabController tabController;
  final Color color;
  final int index;

  const OldInnerTabBar({
    required this.tabController,
    required this.index,
    required this.color,
    super.key,
  });

  /// Whether the four equal tabs hold their words whole when each keeps [pad] on both sides of its word: each word measured in the bold the
  /// selected tab is drawn in, at the reader's text size.
  static bool labelsFit(BuildContext context, double width, List<String> labels, double pad) {
    final base = context.bodyMedium.size(14).w800;
    final style = base.copyWith(fontSize: math.max(base.fontSize ?? 14, 12), height: 1.2);
    final scaler = MediaQuery.textScalerOf(context);
    final dir = Directionality.of(context);
    final tab = width / labels.length;
    for (final l in labels) {
      final p = TextPainter(text: TextSpan(text: l, style: style), textDirection: dir, textScaler: scaler, maxLines: 1)..layout();
      final w = p.width;
      p.dispose();
      if (w + 2 * pad + 1 > tab) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final labels = [
      RankingStrings.hourly.tr(),
      RankingStrings.daily.tr(),
      RankingStrings.weekly.tr(),
      RankingStrings.monthly.tr(),
    ];
    return Container(
      height: 40.h,
      margin: context.paddingSymmetric(horizontal: AppSpace.xl),
      child: LayoutBuilder(
        builder: (context, box) {
          // On a 360 phone the 16 a tab keeps on each side left "Monthly" 49 of the 54 it needs, and it was drawn "Monthl" (Snapy, 11-29).
          // The four tabs keep sharing the width with less padding around their words; only when even that does not hold them does the bar scroll.
          final wide = labelsFit(context, box.maxWidth, labels, 16);
          final tight = wide || labelsFit(context, box.maxWidth, labels, AppSpace.xs);
          return AppTabBar(
            kind: AppTabKind.onMedia,
            controller: tabController,
            isScrollable: !tight,
            labelPadding: wide ? null : const EdgeInsets.symmetric(horizontal: AppSpace.xs),
            labels: labels,
          );
        },
      ),
    );
  }
}
