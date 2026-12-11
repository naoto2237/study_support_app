// ======================================================================
// 【画面】Link（下のタブ「Link」）
//
// 主なクラス: LinkScreen
// 開き方: main.dart の MainNavigationScreen
// ・2026-12-12：案A（Instagram の「発見」と同じく、上に検索欄）に決定
// ・上：ユーザーを探す検索欄（押すとユーザー検索の画面）
// ・その下：ルーム・Q&A の2つの入口を横に並べ、今のようすを出す（link_doors.dart）
// ・その下：おすすめのユーザー・おすすめのルーム（link_suggestions.dart）、
//   Q&A の新しい質問（new_questions_section.dart）。それぞれ「すべて見る」つき
// ・右上：チャット・通知のアイコン
// ======================================================================

import 'package:flutter/material.dart';
import 'package:study_support_app/screens/link/link_suggestions.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/screens/chat/chat_button.dart';
import 'package:study_support_app/screens/link/link_doors.dart';
import 'package:study_support_app/screens/link/new_questions_section.dart';
import 'package:study_support_app/screens/notification/notification_bell.dart';
import 'package:study_support_app/theme/app_palette.dart';

class LinkScreen extends StatelessWidget {
  const LinkScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return Scaffold(
      backgroundColor: HomeTone.bg(context),

      appBar: AppBar(
        backgroundColor: HomeTone.bg(context),
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,

        title: Text(
          'Link',
          // 字を大きくする設定でも、右のアイコンにぶつからないよう 1.3倍まで
          textScaler: MediaQuery.textScalerOf(
            context,
          ).clamp(maxScaleFactor: 1.3),
          // 英字は日本語より小さく見えるので、ほかの画面の名前（21）より大きくして、
          // 見た目の大きさをそろえる
          style: TextStyle(
            color: p.text,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),

        actions: [
          // 読んでいないメッセージがあると、赤い丸で数を出す（chat_button.dart）
          ChatButton(color: p.text, badgeBorderColor: HomeTone.bg(context)),

          NotificationBellButton(
            color: p.text,
            badgeBorderColor: HomeTone.bg(context),
          ),
        ],
      ),

      // スクロールできる作りにして、キーボードで縦が縮んだときも
      // はみ出し（黄色と黒の縞）が出ないようにする
      body: const SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(17, 4, 17, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ユーザーを探す検索欄（押すと、ユーザー検索の画面）
            LinkSearchBar(),
            SizedBox(height: 14),
            // ルーム・Q&A（左右の高さをそろえる。文字を大きくする設定でも）
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: RoomDoor()),
                  SizedBox(width: 10),
                  Expanded(child: QnaDoor()),
                ],
              ),
            ),
            // おすすめのユーザー・ルーム（上に太い灰色の帯つき。出すものがないときは出さない）
            SuggestedUsersSection(),
            SuggestedRoomsSection(),
            // Q&A の新しい質問
            SizedBox(height: 18),
            SectionBand(),
            SizedBox(height: 16),
            NewQuestionsSection(),
          ],
        ),
      ),
    );
  }
}
