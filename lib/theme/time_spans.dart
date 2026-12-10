// ======================================================================
// 【部品】「2時間15分」のような時間を、数字は大きく・単位は小さく見せる
//
// 主な関数: timeSpans
// ・数字は Outfit、単位（時間・分・秒）は小さい太字
// ・数字のない文（「未設定」など）は、そのままの太字で出す
// ======================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

List<TextSpan> timeSpans(
  String value, {
  required Color color,
  double numberSize = 18,
  double unitSize = 11.5,
}) {
  final hasNumber = value.contains(RegExp(r'[0-9]'));

  return [
    for (final match in RegExp(r'[0-9.]+|[^0-9.]+').allMatches(value))
      TextSpan(
        text: match[0],
        style: RegExp(r'[0-9]').hasMatch(match[0]!)
            ? GoogleFonts.outfit(
                fontSize: numberSize,
                fontWeight: FontWeight.w600,
                color: color,
              )
            : TextStyle(
                fontSize: hasNumber ? unitSize : 15,
                fontWeight: FontWeight.bold,
                color: color,
              ),
      ),
  ];
}
