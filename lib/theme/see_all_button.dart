// ======================================================================
// 【部品】見出しの右に置く「すべて見る ＞」
//
// 主なクラス: SeeAllButton
// 使う場所: 新しい質問（Link）／最近の学習記録／ルームのメンバー
// ======================================================================

import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/app_palette.dart';

class SeeAllButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final String text;

  const SeeAllButton({super.key, required this.onPressed, this.text = 'すべて見る'});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: context.pal.primaryText,
        padding: const EdgeInsets.only(left: 8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          ),
          const AppIcon(AppIcons.caretRight, size: 20),
        ],
      ),
    );
  }
}
