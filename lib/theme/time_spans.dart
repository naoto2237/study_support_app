// ======================================================================
// 【部品】「2時間15分」のような時間を、数字は大きく・単位は小さく見せる
//
// 主な関数: timeSpans
// ・数字は Roboto（幅をそろえて、変わってもゆれない）、単位（時間・分・秒・%）は小さい字
// ・数字のない文（「未設定」「–」など）は15。emptyColor（灰色など）があればその色で w600、なければ太字
// ・単位は w600（数字の w500 より黒っぽく見えないように）
// ・ホーム・学習記録・チュートリアルで使う（2026-12-11 に、ホームの同じ部品をこれにまとめた）
// ======================================================================

import 'package:flutter/material.dart';

List<TextSpan> timeSpans(
  String value, {
  required Color color,
  double numberSize = 18,
  double unitSize = 11.5,
  Color? emptyColor,
  // 数字のない文の大きさ（読みこみ中の「--」を数字と同じ大きさにするときなど）
  double emptySize = 15,
}) {
  final hasNumber = value.contains(RegExp(r'[0-9]'));

  return [
    for (final match in RegExp(r'[0-9.]+|[^0-9.]+').allMatches(value))
      TextSpan(
        text: match[0],
        style: RegExp(r'[0-9]').hasMatch(match[0]!)
            ? TextStyle(
                fontFamily: 'Roboto',
                fontFeatures: const [FontFeature.tabularFigures()],
                fontSize: numberSize,
                fontWeight: FontWeight.w500,
                color: color,
              )
            : TextStyle(
                fontSize: hasNumber ? unitSize : emptySize,
                // 単位は、数字（w500）より黒っぽく見えないよう w600
                fontWeight: hasNumber || emptyColor != null
                    ? FontWeight.w600
                    : FontWeight.bold,
                color: hasNumber ? color : (emptyColor ?? color),
              ),
      ),
  ];
}
