// ======================================================================
// 【部品】うまくいかなかったことを知らせる小さな画面
//
// 主な関数: showErrorDialog
// ・下に出る黒いお知らせ（SnackBar）は使わないので、そのかわりに使う
// ・カードを押したときなど、画面の中に赤い文字を出す場所がないときだけ使う
// ・title をわたすと、見出しつきのお知らせにもなる（例：メッセージを送れないわけ）
// ======================================================================

import 'package:flutter/material.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_palette.dart';

Future<void> showErrorDialog(
  BuildContext context,
  String message, {
  String? title,
}) {
  final p = context.pal;

  return showDialog(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: HomeTone.bg(context),
      surfaceTintColor: Colors.transparent,
      // 角丸12。暗い画面では、うしろと分かるよう細い線をつける
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: p.isDark
            ? BorderSide(color: HomeTone.line(context), width: 0.5)
            : BorderSide.none,
      ),
      title: title == null
          ? null
          : Text(
              title,
              style: TextStyle(
                color: p.text,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
      content: Text(
        message,
        style: TextStyle(color: p.text, fontSize: 14, height: 1.5),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(
            "閉じる",
            style: TextStyle(
              color: AppColors.primaryInk,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}
