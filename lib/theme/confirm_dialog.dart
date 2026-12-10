// ======================================================================
// 【部品】たしかめる小さな画面・入力する小さな画面
//
// 主な関数: showConfirmDialog / dialogDecoration
// ・削除などの前に「本当に？」とたしかめる（キャンセル／実行する）
// ・どの画面でも同じ形（白い面・角丸・文字のボタン）にするため、ここにまとめる
// ======================================================================

import 'package:flutter/material.dart';
import 'package:study_support_app/theme/app_field.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_palette.dart';

// たしかめる。押したボタンで true / false（外を押して閉じたら null）
Future<bool?> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String okText,
  Color? okColor,
}) {
  final p = context.pal;

  return showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: p.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(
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
          onPressed: () => Navigator.pop(dialogContext, false),
          child: Text("キャンセル", style: TextStyle(color: p.secondary)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(
            okText,
            style: TextStyle(
              color: okColor ?? AppColors.primary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    ),
  );
}

// 入力する小さな画面の入力欄（ふつうの入力欄と同じ見た目）
InputDecoration dialogFieldDecoration(BuildContext context, String hint) =>
    appFieldDecoration(context, hint);
