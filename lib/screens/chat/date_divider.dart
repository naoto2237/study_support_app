// ======================================================================
// 【部品】チャットの日付の区切り（その日の最初のメッセージの上に出す）
//
// 主なクラス: DateDivider
// 使う場所: 1対1のチャット（chat_room_screen.dart）／ルームのチャット（room_chat_screen.dart）
// ・今日・昨日はそう書き、ほかは「11月19日(木)」。去年より前は年もつける
// ======================================================================

import 'package:flutter/material.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/theme/app_palette.dart';

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

class DateDivider extends StatelessWidget {
  final DateTime date;

  const DateDivider({super.key, required this.date});

  static const _weekdays = ["月", "火", "水", "木", "金", "土", "日"];

  String _label() {
    final now = DateTime.now();
    if (isSameDay(date, now)) return '今日';
    if (isSameDay(date, now.subtract(const Duration(days: 1)))) return '昨日';

    final md = '${date.month}月${date.day}日(${_weekdays[date.weekday - 1]})';
    return date.year == now.year ? md : '${date.year}年$md';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: HomeTone.fill(context),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            _label(),
            style: TextStyle(
              color: p.secondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
