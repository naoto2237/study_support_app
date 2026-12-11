// ======================================================================
// 【部品】AIを使う前の確認（年齢と、使うときの注意）
//
// 主な関数: AiConsent.ensure
// 使う画面: plan/ai_plan_screen.dart（AIと計画を立てるとき）
// ・見た目は、ほかの確認の画面（confirm_dialog.dart）と同じ（2026-12-12）
// ・はじめて質問を送るときに1回だけ出す。年齢をえらんで「同意して使う」を押す
// ・12歳以下の人は、AIを使えない
// ・答えは、このスマホの中にだけ保存する（年齢をほかの人に見せないため）。
//   1年たったら、もう一度聞く
// ======================================================================

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/error_dialog.dart';
import 'package:study_support_app/theme/home_tone.dart';

class AiConsent {
  AiConsent._();

  static const _under13 = '12歳以下';
  static const _ages = [_under13, '13〜17歳', '18歳以上'];

  // AIを使ってよければ true
  static Future<bool> ensure(BuildContext context, String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final ageKey = 'aiAge_$uid';
    final dateKey = 'aiAgeDate_$uid';

    final saved = prefs.getInt(dateKey) ?? 0;
    final days = DateTime.now()
        .difference(DateTime.fromMillisecondsSinceEpoch(saved))
        .inDays;
    String? age = days < 365 ? prefs.getString(ageKey) : null;

    if (age == null) {
      if (!context.mounted) return false;
      age = await _ask(context);
      if (age == null) return false;
      await prefs.setString(ageKey, age);
      await prefs.setInt(dateKey, DateTime.now().millisecondsSinceEpoch);
    }

    if (age != _under13) return true;

    if (context.mounted) {
      await showErrorDialog(context, 'AIは、13歳から使えます。');
    }
    return false;
  }

  static Future<String?> _ask(BuildContext context) {
    final p = context.pal;
    String? age;

    return showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setState) => AlertDialog(
          backgroundColor: HomeTone.bg(context),
          surfaceTintColor: Colors.transparent,
          // 角丸12。暗い画面では、うしろと分かるよう細い線をつける
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: p.isDark
                ? BorderSide(color: HomeTone.line(context), width: 0.5)
                : BorderSide.none,
          ),
          title: Text(
            'AIを使う前に',
            style: TextStyle(
              color: p.text,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '・答えるのは、人ではなくAI（Gemma 4）です\n'
                  '・質問と学習計画の内容は、答えを作るために、アメリカの Cloudflare 社に送られます\n'
                  '・名前・住所・学校名・顔写真など、個人が分かるものは送らないでください\n'
                  '・AIはまちがえることがあります。大事なことは、先生や教科書で確かめてください\n'
                  '・18歳未満の人は、保護者の人と確かめてから使ってください',
                  style: TextStyle(color: p.text, fontSize: 14, height: 1.5),
                ),
                const SizedBox(height: 16),
                Text(
                  'あなたの年齢',
                  style: TextStyle(
                    color: p.text,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                RadioGroup<String>(
                  groupValue: age,
                  onChanged: (v) => setState(() => age = v),
                  child: Column(
                    children: [
                      for (final a in _ages)
                        RadioListTile<String>(
                          value: a,
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          activeColor: AppColors.primary,
                          title: Text(
                            a,
                            style: TextStyle(color: p.text, fontSize: 14),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('キャンセル', style: TextStyle(color: p.secondary)),
            ),
            TextButton(
              onPressed: age == null
                  ? null
                  : () => Navigator.pop(dialogContext, age),
              child: Text(
                '同意して使う',
                style: TextStyle(
                  color: age == null ? p.muted : AppColors.primaryInk,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
