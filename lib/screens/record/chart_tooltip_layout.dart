// ======================================================================
// 【部品】グラフを押したときの吹き出し（見た目と置き場所）
//
// 主なクラス: ChartTooltip（見た目）、ChartTooltipLayoutDelegate（置き場所）
// 使う場所: 学習記録の推移（study_time_chart_section.dart）、
//           学習時間の比較グラフ（comparison_chart_section.dart）
// ・押した位置の少し上（指でかくれない）に、吹き出しのまん中が来るようにする
// ・左右はグラフの外にはみ出さないようにおさめる。上は、グラフの上にはみ出してもよい
// ・グラフの部品の吹き出しは棒のてっぺんにしか出せないので、
//   この部品で見た目と置き場所を決める
// ======================================================================

import 'package:flutter/material.dart';

// 濃い青の面に白い文字
// （うすい青だと、棒のうしろの土台の色とまざって見えにくいため）
class ChartTooltip extends StatelessWidget {
  // 上の小さい文字（日付など）
  final String title;

  // その下にならべるもの
  final List<Widget> children;

  const ChartTooltip({super.key, required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 240),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      // 黒に近い灰色の小さな吹き出し（色のついた大きな面は使わない。DESIGN.md）
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF3A3A3A)
            : const Color(0xFF262626),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: label),
          ...children,
        ],
      ),
    );
  }

  // 小さい文字
  static const TextStyle label = TextStyle(
    color: Colors.white,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    height: 1.5,
  );

  // 時間（「1時間12分」）。数字は大きく、単位は小さく
  static Widget time(String value, {double size = 26}) {
    return Text.rich(
      TextSpan(
        children: [
          for (final m in RegExp(r'(\d+)(\D+)').allMatches(value)) ...[
            TextSpan(
              text: m.group(1),
              style: TextStyle(
                fontFamily: 'Roboto',
                fontFeatures: const [FontFeature.tabularFigures()],
                color: Colors.white,
                fontSize: size,
                fontWeight: FontWeight.w500,
                height: 1.2,
              ),
            ),
            TextSpan(
              text: m.group(2),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // 下の小さい札（「この週の 60%」「+12分」など）
  static Widget badge(String text) {
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Color(0xFF262626),
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class ChartTooltipLayoutDelegate extends SingleChildLayoutDelegate {
  // 押している位置（グラフ全体の左上から数えた座標）
  final Offset touchPosition;

  // 指の先と吹き出しのすき間
  static const double gap = 40;

  ChartTooltipLayoutDelegate(this.touchPosition);

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    return constraints.loosen();
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final maxLeft = (size.width - childSize.width).clamp(0.0, double.infinity);
    final left = (touchPosition.dx - childSize.width / 2).clamp(0.0, maxLeft);
    final top = touchPosition.dy - childSize.height - gap;

    return Offset(left, top);
  }

  @override
  bool shouldRelayout(ChartTooltipLayoutDelegate oldDelegate) {
    return oldDelegate.touchPosition != touchPosition;
  }
}
