// ======================================================================
// 【部品】ホームの「曜日ごとの目標」（見出しと、月〜日の丸の行）
//
// 主なクラス: WeekdayGoalButton
// ・「設定する」か丸の行を押すと、曜日ごとの目標設定画面（goal_time_setting_screen.dart）を開く
// ・旧ファイル名: home_screen2.dart
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/main.dart' as app;
import 'package:study_support_app/theme/story_ring.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/screens/home/goal_time_setting_screen.dart';

class WeekdayGoalButton extends StatefulWidget {
  const WeekdayGoalButton({super.key});

  @override
  State<WeekdayGoalButton> createState() => _WeekdayGoalButtonState();
}

class _WeekdayGoalButtonState extends State<WeekdayGoalButton> {
  static const _keys = [
    'monday',
    'tuesday',
    'wednesday',
    'thursday',
    'friday',
    'saturday',
    'sunday',
  ];

  // 曜日ごとの目標（users/{自分}.goaltime）。変えたらすぐ出し直す
  final Stream<DocumentSnapshot<Map<String, dynamic>>>? _user = _userStream();

  static Stream<DocumentSnapshot<Map<String, dynamic>>>? _userStream() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return null;
    return FirebaseFirestore.instance.collection('users').doc(uid).snapshots();
  }

  // 「2時間」「30分」「1時間30分」（決めていない日は「–」）
  static String _goalLabel(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (minutes <= 0) return '–';
    if (h == 0) return '$m分';
    if (m == 0) return '$h時間';
    return '$h時間$m分';
  }

  void _openSetting(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const GoalTimeSettingScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    const weeks = ['月', '火', '水', '木', '金', '土', '日'];

    // 0時をまたいだら、「今日」の青い輪も次の曜日に動かす
    return ValueListenableBuilder<DateTime>(
      valueListenable: app.currentDay,
      builder: (context, day, _) =>
          _buildBody(context, p, weeks, day.weekday - 1),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AppPalette p,
    List<String> weeks,
    // 今日の曜日（0：月〜6：日）
    int today,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '曜日ごとの目標',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: p.text,
                  ),
                ),
              ),
              // Instagram の「すべて見る」と同じく、青い字だけ（矢印なし）
              // 押せるのはこの字だけ（まわりを広くとって、高さ48）
              TextButton(
                onPressed: () => _openSetting(context),
                style: TextButton.styleFrom(
                  // 白い地でも読みやすい、少し濃い青
                  foregroundColor: AppColors.primaryInk,
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.only(left: 12),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  '設定する',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          // 月〜日の丸（今日だけ青い輪）と、その曜日の目標。押しても設定を開く
          StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: _user,
            builder: (context, snapshot) {
              final goals = snapshot.data?.data()?['goaltime'];

              return LayoutBuilder(
                builder: (context, box) {
                  // 小さい画面でも7つ入るように、丸の大きさを決める（いちばん大きくて46）
                  final size = ((box.maxWidth - 6 * 6) / 7).clamp(30.0, 46.0);

                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _openSetting(context),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (var i = 0; i < 7; i++)
                          SizedBox(
                            width: size,
                            child: Column(
                              children: [
                                // ストーリーの丸の形：今日だけ青い輪、ほかは灰色の輪
                                StoryRing(
                                  size: size,
                                  active: i == today,
                                  child: Container(
                                    alignment: Alignment.center,
                                    color: HomeTone.fill(context),
                                    child: Text(
                                      weeks[i],
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: p.text,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 5),
                                // その曜日の目標の時間（長いときは、入るように縮める）
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    _goalLabel(
                                      goals is Map
                                          ? (goals[_keys[i]] as num?)
                                                    ?.toInt() ??
                                                0
                                          : 0,
                                    ),
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: p.secondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}
