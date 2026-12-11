// ======================================================================
// 【部品】入力欄の見た目（全部の入力画面でそろえる）
//
// 主な関数・クラス: appFieldDecoration / AppFieldLabel
// ・うすい面・角丸20・枠なし。入力中は青い枠、まちがいは赤い枠
// ・検索欄（丸い形）とチャットの入力欄は、べつの形
// ======================================================================

import 'package:flutter/material.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_palette.dart';

const double appFieldRadius = 12;

InputDecoration appFieldDecoration(BuildContext context, String hint) {
  final p = context.pal;

  OutlineInputBorder border([Color? color]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(appFieldRadius),
    borderSide: color == null
        ? BorderSide.none
        : BorderSide(color: color, width: 1.5),
  );

  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(fontSize: 14, height: 1.5, color: p.muted),
    hintMaxLines: 3,
    filled: true,
    fillColor: HomeTone.fill(context),
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
    border: border(),
    enabledBorder: border(),
    // 書いているときも枠線は出さない（Instagram の入力欄と同じ）
    focusedBorder: border(),
    errorBorder: border(AppColors.red),
    focusedErrorBorder: border(AppColors.red),
  );
}

// 入力欄の上の見出し
class AppFieldLabel extends StatelessWidget {
  final String text;

  const AppFieldLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: context.pal.text,
        ),
      ),
    );
  }
}
