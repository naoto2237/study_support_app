// ======================================================================
// 【画面】Link（下のタブ「Link」）
//
// 主なクラス: LinkScreen
// 開き方: main.dart の MainNavigationScreen
// ・3つの入口：ユーザー検索／Q&A／ルーム
// ・その下に、Q&A の新しい質問（new_questions_section.dart）
// ・上部：チャット・通知のアイコン
// ======================================================================

import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/screens/link/new_questions_section.dart';
import 'package:study_support_app/screens/link/user_search_screen.dart';
import 'package:study_support_app/screens/link/qna_screen.dart';
import 'package:study_support_app/screens/link/room/room_screen.dart';
import 'package:study_support_app/screens/chat/chat_button.dart';
import 'package:study_support_app/screens/notification/notification_bell.dart';
import 'package:study_support_app/theme/app_colors.dart';

class LinkScreen extends StatelessWidget {
  const LinkScreen({super.key});

  void _open(BuildContext context, Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return Scaffold(
      backgroundColor: p.card,

      appBar: AppBar(
        backgroundColor: p.card,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        centerTitle: false,

        title: Text(
          'Link',
          style: TextStyle(
            color: p.text,
            fontSize: 19,
            fontWeight: FontWeight.bold,
          ),
        ),

        actions: [
          Padding(
            padding: const EdgeInsets.only(left: 9),
            // 読んでいないメッセージがあると、赤い丸で数を出す（chat_button.dart）
            child: ChatButton(color: p.text, badgeBorderColor: p.card),
          ),

          Padding(
            padding: const EdgeInsets.only(right: 7),
            child: NotificationBellButton(
              color: p.text,
              badgeBorderColor: p.card,
            ),
          ),
        ],
      ),

      // スクロールできる作りにして、キーボードで縦が縮んだときも
      // はみ出し（黄色と黒の縞）が出ないようにする
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(17, 4, 17, 24),
        child: Column(
          children: [
            _buildSearchCard(context),
            const SizedBox(height: 14),
            // 左右の高さをそろえる（文字を大きくする設定でも）
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _buildTile(
                      context,
                      icon: AppIcons.question,
                      iconColor: AppColors.orange,
                      title: 'Q&A',
                      subtitle: '質問・回答で\n疑問を解決する',
                      screen: QnaListScreen(),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: _buildTile(
                      context,
                      icon: AppIcons.usersThree,
                      iconColor: AppColors.green,
                      title: 'ルーム',
                      subtitle: '同じ目標の仲間と\n交流する',
                      screen: const RoomScreen(),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const NewQuestionsSection(),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // ユーザー検索（青いカード。カード全体を押せる）
  // ============================================================
  Widget _buildSearchCard(BuildContext context) {
    return Material(
      color: AppColors.primary,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(context, const UserSearchScreen()),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '一緒に学ぶ\n仲間を見つけよう',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  height: 1.35,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                '同じ目標を持つ仲間とつながって、\n学びをもっと楽しく',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 13.5,
                  height: 1.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 20),
              // 検索欄の形のボタン
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 15,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Row(
                  children: [
                    AppIcon(
                      AppIcons.userFocus,
                      color: AppColors.primary,
                      size: 22,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'ユーザー検索',
                        style: TextStyle(
                          color: AppColors.primaryDeep,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    AppIcon(
                      AppIcons.arrowRight,
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // Q&A・ルーム（うすい青の四角）
  // ============================================================
  Widget _buildTile(
    BuildContext context, {
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required Widget screen,
  }) {
    final p = context.pal;

    return Material(
      color: p.primarySoft,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(context, screen),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 32,
                child: AppIcon(icon, size: 30, color: iconColor),
              ),
              const SizedBox(height: 28),
              Text(
                title,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: p.text,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  color: p.secondary,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
