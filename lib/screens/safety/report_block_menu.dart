// ======================================================================
// 【部品】報告・ブロックのメニュー
//
// 主な関数: showReportBlockMenu
// 使う画面: 相手のプロフィール・1対1のチャット・Q&A（質問・回答・返信）・ルームのチャット・AIの答え（報告だけ）
// ・下から出るメニューに「報告する」「ブロックする（ブロックをやめる）」を出す
// ・報告：理由をえらぶ → reports に1件書く（運営が Firebase のコンソールで見る）
// ・ブロック：たしかめてから BlockList.block（友達をやめ、メッセージ・申請もできなくなる）
// ・投稿（回答など）から開いたときは、その投稿の文と場所も報告に入れる
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/theme/app_field.dart';
import 'package:study_support_app/services/block_list.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/error_dialog.dart';

// 何を報告するか（reports の targetType）
enum ReportTarget {
  user('ユーザー'),
  question('Q&A の質問'),
  answer('Q&A の回答'),
  reply('Q&A の返信'),
  chatMessage('メッセージ'),
  roomMessage('ルームのチャット'),
  aiAnswer('AIの答え');

  const ReportTarget(this.label);
  final String label;
}

const _reasons = [
  'スパム・宣伝',
  '嫌がらせ・いじめ',
  '不適切な内容（性的・暴力的など）',
  '個人情報をのせている',
  'なりすまし',
  'その他',
];

// AIの答えを報告するときの理由（なりすましなどは当てはまらないので、別にする）
const _aiReasons = [
  '不適切な内容（性的・暴力的など）',
  '危険な内容',
  '差別的・人を傷つける内容',
  'まちがった内容',
  'その他',
];

Color get _red => AppColors.red;

// AIの答えを報告する（相手がいないので、ブロックは出さない）
Future<void> reportAiAnswer(BuildContext context, String text) async {
  if (FirebaseAuth.instance.currentUser == null) return;
  FocusManager.instance.primaryFocus?.unfocus();
  await _report(context, 'ai', 'AI', ReportTarget.aiAnswer, '', text);
}

// userId: 相手 / target・path・text: 報告する投稿（プロフィールなら user だけでよい）
Future<void> showReportBlockMenu(
  BuildContext context, {
  required String userId,
  required String userName,
  ReportTarget target = ReportTarget.user,
  String path = '',
  String text = '',
}) async {
  final me = FirebaseAuth.instance.currentUser?.uid;
  if (me == null || userId.isEmpty || userId == me) return;

  FocusManager.instance.primaryFocus?.unfocus();
  final isBlocked = BlockList.isBlocked(userId);

  final choice = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: HomeTone.bg(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (sheetContext) {
      final p = sheetContext.pal;

      Widget item(String value, IconData icon, String title, String sub) {
        return ListTile(
          leading: AppIcon(icon, color: _red),
          title: Text(
            title,
            style: TextStyle(
              color: _red,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          // 説明は、ほかのシートと同じ 14・うすい字
          subtitle: Text(
            sub,
            style: TextStyle(color: p.secondary, fontSize: 14, height: 1.4),
          ),
          onTap: () => Navigator.pop(sheetContext, value),
        );
      }

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // つまみ（ほかのシートと同じ色）
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: HomeTone.ringOff(sheetContext),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              item(
                'report',
                AppIcons.flag,
                target == ReportTarget.user
                    ? 'このユーザーを報告'
                    : 'この${target.label}を報告',
                '運営に知らせます。相手には伝わりません',
              ),
              if (isBlocked)
                ListTile(
                  leading: AppIcon(AppIcons.prohibit, color: p.secondary),
                  title: Text(
                    '$userName さんのブロックをやめる',
                    style: TextStyle(
                      color: p.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () => Navigator.pop(sheetContext, 'unblock'),
                )
              else
                item(
                  'block',
                  AppIcons.prohibit,
                  '$userName さんをブロック',
                  'おたがいにメッセージ・友達申請ができなくなり、投稿も見えなくなります',
                ),
            ],
          ),
        ),
      );
    },
  );

  if (choice == null || !context.mounted) return;

  if (choice == 'report') {
    await _report(context, userId, userName, target, path, text);
  } else if (choice == 'block') {
    await confirmBlock(context, userId: userId, userName: userName);
  } else if (choice == 'unblock') {
    await _run(context, () => BlockList.unblock(userId), 'ブロックをやめました');
  }
}

// ブロックしてよいか、たしかめてからブロックする（プロフィールからも使う）
Future<void> confirmBlock(
  BuildContext context, {
  required String userId,
  required String userName,
}) async {
  final p = context.pal;
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: HomeTone.bg(context),
      surfaceTintColor: Colors.transparent,
      title: Text(
        '$userName さんをブロックしますか？',
        style: TextStyle(
          color: p.text,
          fontSize: 17,
          fontWeight: FontWeight.bold,
        ),
      ),
      content: Text(
        '・おたがいにメッセージと友達申請ができなくなります\n'
        '・友達になっているときは、友達をやめます\n'
        '・この人の質問・回答・チャットは、あなたに見えなくなります\n'
        '・相手には知らせません\n\n'
        '設定の「ブロックした人」から、いつでもやめられます。',
        style: TextStyle(color: p.text, fontSize: 14, height: 1.5),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: Text('キャンセル', style: TextStyle(color: p.secondary)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(
            'ブロックする',
            style: TextStyle(color: _red, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );

  if (ok != true || !context.mounted) return;
  await _run(
    context,
    () => BlockList.block(userId, name: userName),
    '$userName さんをブロックしました',
  );
}

Future<void> _report(
  BuildContext context,
  String userId,
  String userName,
  ReportTarget target,
  String path,
  String text,
) async {
  final p = context.pal;
  final detail = TextEditingController();
  String? reason;

  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setState) => AlertDialog(
        backgroundColor: HomeTone.bg(context),
        surfaceTintColor: Colors.transparent,
        title: Text(
          '報告の理由',
          style: TextStyle(
            color: p.text,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        contentPadding: const EdgeInsets.fromLTRB(12, 16, 20, 0),
        content: SingleChildScrollView(
          child: RadioGroup<String>(
            groupValue: reason,
            onChanged: (v) => setState(() => reason = v),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final r
                    in target == ReportTarget.aiAnswer ? _aiReasons : _reasons)
                  RadioListTile<String>(
                    value: r,
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    activeColor: AppColors.primary,
                    title: Text(
                      r,
                      style: TextStyle(color: p.text, fontSize: 14),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: TextField(
                    controller: detail,
                    maxLength: 300,
                    minLines: 1,
                    maxLines: 4,
                    style: TextStyle(color: p.text, fontSize: 14),
                    decoration: appFieldDecoration(context, 'くわしく（なくてもよい）'),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text('キャンセル', style: TextStyle(color: p.secondary)),
          ),
          TextButton(
            onPressed: reason == null
                ? null
                : () => Navigator.pop(dialogContext, true),
            // 理由をえらぶまでは灰色（押せない）
            child: Text(
              '報告する',
              style: TextStyle(
                color: reason == null ? p.muted : _red,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  // detail は dispose しない（閉じる動きの間も入力欄が使うため）
  final detailText = detail.text.trim();
  if (ok != true || reason == null || !context.mounted) return;

  final me = FirebaseAuth.instance.currentUser!.uid;
  final fullReason = detailText.isEmpty ? reason! : '${reason!}：$detailText';

  await _run(
    context,
    () => FirebaseFirestore.instance.collection('reports').add({
      'reporterId': me,
      'targetUserId': userId,
      'targetType': target.name,
      'targetPath': path,
      // 消されても運営が中身を見られるよう、そのときの文を残す
      'text': text.length > 3000 ? text.substring(0, 3000) : text,
      'reason': fullReason,
      'createdAt': FieldValue.serverTimestamp(),
    }),
    target == ReportTarget.aiAnswer
        ? '報告を受け付けました。内容を確認して、AIの改善に使います。'
        : '報告を受け付けました。内容を確認し、必要なときは投稿の削除などを行います。\n\n'
              'この人の投稿を見たくないときは、ブロックもできます。',
  );
}

// 書いて、終わったら知らせる（うまくいかなければ、そのことを知らせる）
Future<void> _run(
  BuildContext context,
  Future<void> Function() action,
  String doneMessage,
) async {
  try {
    await action();
    if (!context.mounted) return;
    await showErrorDialog(context, doneMessage);
  } catch (e) {
    debugPrint('報告・ブロックに失敗: $e');
    if (!context.mounted) return;
    await showErrorDialog(context, 'うまくいきませんでした。通信を確かめて、もう一度ためしてください。');
  }
}
