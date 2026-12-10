// ======================================================================
// 【画面】学習記録（下のタブ「学習記録」）
//
// 主なクラス: RecordScreen
// 開き方: main.dart の MainNavigationScreen
// ・「自分の記録」タブ: my_record/my_record_screen.dart
// ・「他の人と比較」タブ: comparison/comparison_screen.dart
// ・上部：チャット・通知のアイコン
// ======================================================================

import 'package:flutter/material.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:study_support_app/screens/record/my_record/my_record_screen.dart';
import 'package:study_support_app/screens/record/comparison/comparison_screen.dart';
import 'package:study_support_app/screens/chat/chat_button.dart';
import 'package:study_support_app/screens/notification/notification_bell.dart';
import 'package:study_support_app/theme/app_colors.dart';

class RecordScreen extends StatefulWidget {
  final String? userId;

  const RecordScreen({super.key, this.userId});

  @override
  State<RecordScreen> createState() => _RecordScreenState();
}

class _RecordScreenState extends State<RecordScreen> {
  // ========================================================
  // 比較画面に渡す自分の学習時間
  // ========================================================

  int totalSeconds = 0;

  @override
  void initState() {
    super.initState();

    _loadStudyTime();
  }

  // ========================================================
  // 今週の学習時間をFirestoreから取得
  // ========================================================

  Future<void> _loadStudyTime() async {
    final currentUser = FirebaseAuth.instance.currentUser;

    // userIdが指定されていればそのUID、
    // 指定されていなければログイン中の自分のUID
    final targetUserId = widget.userId ?? currentUser?.uid;

    if (targetUserId == null || targetUserId.isEmpty) return;

    final now = DateTime.now();

    // 今日の日付だけにする
    final today = DateTime(now.year, now.month, now.day);

    // 今週の月曜日
    final monday = today.subtract(Duration(days: today.weekday - 1));

    // 今週の日曜日
    final sunday = monday.add(const Duration(days: 6));

    final startDateId =
        "${monday.year.toString().padLeft(4, '0')}-"
        "${monday.month.toString().padLeft(2, '0')}-"
        "${monday.day.toString().padLeft(2, '0')}";

    final endDateId =
        "${sunday.year.toString().padLeft(4, '0')}-"
        "${sunday.month.toString().padLeft(2, '0')}-"
        "${sunday.day.toString().padLeft(2, '0')}";

    try {
      // 今週の記録をまとめて1回で取得
      final snapshot = await FirebaseFirestore.instance
          .collection("users")
          .doc(targetUserId)
          .collection("studyRecords")
          .where(FieldPath.documentId, isGreaterThanOrEqualTo: startDateId)
          .where(FieldPath.documentId, isLessThanOrEqualTo: endDateId)
          .get();

      int seconds = 0;

      for (final doc in snapshot.docs) {
        final data = doc.data();

        seconds += (data["studyTime"] as num?)?.toInt() ?? 0;
      }

      if (!mounted) return;

      setState(() {
        totalSeconds = seconds;
      });
    } catch (e) {
      debugPrint("今週の学習時間の取得に失敗しました: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final unselectedLabelColor = isDark
        ? Colors.white70
        : AppColors.primaryDeep;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: context.pal.card,

        // ========================================================
        // AppBar
        // ========================================================
        appBar: AppBar(
          centerTitle: false,
          backgroundColor: context.pal.card,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          elevation: 0,

          title: Text(
            "学習記録",
            style: TextStyle(
              color: context.pal.text,
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),

          actions: [
            Padding(
              padding: const EdgeInsets.only(left: 9),
              // 読んでいないメッセージがあると、赤い丸で数を出す（chat_button.dart）
              child: ChatButton(
                color: context.pal.text,
                badgeBorderColor: context.pal.card,
              ),
            ),

            Padding(
              padding: const EdgeInsets.only(right: 7),
              child: NotificationBellButton(
                color: context.pal.text,
                badgeBorderColor: context.pal.card,
              ),
            ),
          ],

          iconTheme: IconThemeData(color: context.pal.text),

          // ======================================================
          // タブ
          // ======================================================
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(56),
            child: Container(
              height: 44,
              margin: const EdgeInsets.fromLTRB(17, 2, 17, 10),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: context.pal.primarySoft,
                borderRadius: BorderRadius.circular(22),
              ),
              child: TabBar(
                // 選んだタブは、青い角丸の面にする（白い文字が読みやすい、少し濃い色）
                indicatorSize: TabBarIndicatorSize.tab,

                indicator: BoxDecoration(
                  color: AppColors.primaryStrong,
                  borderRadius: BorderRadius.circular(18),
                ),
                dividerColor: Colors.transparent,
                splashBorderRadius: BorderRadius.circular(18),

                labelColor: Colors.white,

                unselectedLabelColor: unselectedLabelColor,

                tabs: const [
                  Tab(
                    child: Text(
                      "自分の記録",
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14.5,
                      ),
                    ),
                  ),

                  Tab(
                    child: Text(
                      "他の人と比較",
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // ========================================================
        // タブの中身
        // ========================================================
        body: TabBarView(
          children: [
            MyRecordScreen(
              userId:
                  widget.userId ?? FirebaseAuth.instance.currentUser?.uid ?? '',
            ),

            // ★ ここが重要
            ComparisonScreen(totalSeconds: totalSeconds),
          ],
        ),
      ),
    );
  }
}
