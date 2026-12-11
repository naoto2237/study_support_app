// ======================================================================
// 【部品】何もないときの案内（アプリ全体で同じ見た目にする）
//
// 主なクラス: EmptyMessage
// ・Instagram の「メッセージはまだありません」と同じ形（2026-12-12 に決定）
//   大きな太字の見出し、その下にうすい字の説明。アイコンや輪は出さない
// ・例: 「通知はありません」「まだ友達がいません」「ユーザー名を検索してください」
// ・押せる案内があるときは、その下に青い字のボタン（actionLabel / onAction）
// ・画面のまん中より少し上に出す（下にキーボードが出ても隠れにくい）
// ======================================================================

import 'package:flutter/material.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_palette.dart';

class EmptyMessage extends StatelessWidget {
  // 前はアイコンを出していた。呼ぶ側を変えずにすむよう、受け取りだけ残す
  final IconData? icon;
  final String text;

  // 2行目の説明（なくてもよい）
  final String? subText;

  // 青い字のボタン（なくてもよい）
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyMessage({
    super.key,
    this.icon,
    required this.text,
    this.subText,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return Align(
      alignment: const Alignment(0, -0.4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                height: 1.4,
                fontWeight: FontWeight.bold,
                color: p.text,
              ),
            ),
            if (subText != null) ...[
              const SizedBox(height: 8),
              Text(
                subText!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, height: 1.5, color: p.secondary),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primaryInk,
                  minimumSize: const Size(48, 48),
                ),
                child: Text(
                  actionLabel!,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
