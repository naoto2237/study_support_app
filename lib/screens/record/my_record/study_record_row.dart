// ======================================================================
// 【部品】学習記録の1行（日付・その日の学習時間・長さのバー）
//
// 主なクラス: StudyRecordRow
// 表示される場所: 最近の学習記録（recent_records_section.dart）
//               学習記録の一覧（all_study_records_screen.dart）
// ・左：月日と曜日（土は青、日は赤。グラフの日付と同じ色）
// ・まん中：学習時間の長さを表すバー（今日は「今日」の印つき）
// ・右：学習時間
// ・教科をえらんで計った日は、バーの下に教科ごとの時間（例：数学 1時間10分）
//   教科をえらばずに計った分は「指定なし」として出す（指定なしもふくめて、時間の多い順）
// ======================================================================

import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/data/profile_options.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/time_spans.dart';

class StudyRecordRow extends StatelessWidget {
  // "2026-11-12" の形の日付
  final String dateId;

  // その日の学習時間（秒）
  final int seconds;

  // バーの長さの基準にする秒（いっしょに並ぶ行の中でいちばん長い時間）
  final int maxSeconds;

  final Color textColor;
  final Color secondaryColor;

  // 下に区切り線を出すか
  final bool showDivider;

  // 教科ごとの時間（秒）。教科をえらんで計った日だけ入っている
  final Map<String, int> subjects;

  // その日の目標を達成したか（2026-12-12）
  // true：達成（緑のチェック）／false：未達成／null：目標がない日や、まだ決まっていない今日（出さない）
  final bool? goalAchieved;

  // 記録の文書から、その日の目標を達成したかを取り出す
  // （その日が終わると goalMinutes・goalAchieved が保存される。my_record_screen.dart）
  static bool? goalAchievedOf(Map<String, dynamic>? data) {
    final goalMinutes = (data?["goalMinutes"] as num?)?.toInt() ?? 0;
    final achieved = data?["goalAchieved"];
    if (achieved is! bool || goalMinutes <= 0) return null;
    return achieved;
  }

  const StudyRecordRow({
    super.key,
    required this.dateId,
    required this.seconds,
    required this.maxSeconds,
    required this.textColor,
    required this.secondaryColor,
    this.showDivider = true,
    this.subjects = const {},
    this.goalAchieved,
  });

  // 記録（studyRecords の1日分）から、教科ごとの時間を取り出す
  // 教科をえらばずに計った時間の名前
  static const String unassigned = "指定なし";

  // ・教科をえらばずに計った時間（合計 − 教科の時間の合計）は「指定なし」として入れる
  //   （教科の時間が1つもない日は、合計だけで十分なので、何も入れない）
  static Map<String, int> subjectsOf(Map<String, dynamic>? data) {
    final raw = data?["subjects"];
    if (raw is! Map) return {};

    final result = <String, int>{};
    raw.forEach((name, value) {
      final seconds = (value as num?)?.toInt() ?? 0;
      if (seconds > 0) result[name.toString()] = seconds;
    });
    if (result.isEmpty) return {};

    final total = (data?["studyTime"] as num?)?.toInt() ?? 0;
    final assigned = result.values.fold<int>(0, (sum, s) => sum + s);
    if (total > assigned) result[unassigned] = total - assigned;

    return result;
  }

  // 時間の多い順（「指定なし」もふくめて。2026-12-12）
  List<MapEntry<String, int>> get _sortedSubjects =>
      subjects.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

  static const _weekdays = ["月", "火", "水", "木", "金", "土", "日"];

  // 土日の色（グラフの日付の色と合わせる）
  static Color get _saturdayColor => AppColors.primary;
  static Color get _sundayColor => AppColors.red;

  bool _isToday(DateTime date) {
    final now = DateTime.now();

    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  Color _weekdayColor(DateTime date) {
    if (date.weekday == DateTime.saturday) return _saturdayColor;
    if (date.weekday == DateTime.sunday) return _sundayColor;
    return secondaryColor;
  }

  static String formatStudyTime(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final remainingSeconds = seconds % 60;

    if (hours > 0) {
      return "$hours時間$minutes分";
    }

    if (minutes > 0) {
      return "$minutes分$remainingSeconds秒";
    }

    return "$remainingSeconds秒";
  }

  @override
  Widget build(BuildContext context) {
    final date = DateTime.parse(dateId);
    final isToday = _isToday(date);

    // バーの長さ（0～1）。少しでも勉強した日は、短くても見えるようにする
    double ratio = maxSeconds > 0 ? seconds / maxSeconds : 0;
    if (seconds > 0 && ratio < 0.04) ratio = 0.04;

    // 灰色の土台と細い線は、ホームと同じ色（DESIGN.md）
    final trackColor = HomeTone.fill(context);
    final dividerColor = HomeTone.line(context);

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: showDivider
          ? BoxDecoration(
              border: Border(
                bottom: BorderSide(color: dividerColor, width: 0.5),
              ),
            )
          : null,
      child: Row(
        children: [
          // ------------------------------------------------------
          // 左：日にちと曜日
          // ------------------------------------------------------
          // 箱で囲まず、字だけ（今日は青い字。「今日」の札は右に出る）
          SizedBox(
            width: 44,
            height: 44,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // 「12/31」も、四角からはみ出さない
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    "${date.month}/${date.day}",
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontFamily: 'Roboto',
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: isToday ? AppColors.primaryInk : textColor,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      height: 1.1,
                    ),
                  ),
                ),
                Text(
                  _weekdays[date.weekday - 1],
                  style: TextStyle(
                    color: isToday ? AppColors.primaryInk : _weekdayColor(date),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 14),

          // ------------------------------------------------------
          // まん中：月日と長さのバー
          // ------------------------------------------------------
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isToday) ...[
                  Text(
                    "今日",
                    style: TextStyle(
                      color: AppColors.primaryInk,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 5),
                ],

                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: Stack(
                    children: [
                      Container(height: 6, color: trackColor),
                      FractionallySizedBox(
                        widthFactor: ratio.clamp(0.0, 1.0),
                        child: Container(
                          height: 6,
                          decoration: BoxDecoration(color: AppColors.primary),
                        ),
                      ),
                    ],
                  ),
                ),

                // 教科ごとの時間（タイマーの上で教科をえらんで計った分。多い順）
                if (subjects.isNotEmpty) ...[
                  const SizedBox(height: 7),
                  Wrap(
                    spacing: 10,
                    runSpacing: 4,
                    children: [
                      for (final entry in _sortedSubjects)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AppIcon(
                              ProfileOptions.subjectIcon(entry.key),
                              size: 13,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              // 右の合計と同じ書き方（1時間未満は秒まで）
                              "${entry.key} ${formatStudyTime(entry.value)}",
                              style: TextStyle(
                                color: secondaryColor,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(width: 16),

          // ------------------------------------------------------
          // 右：学習時間
          // ------------------------------------------------------
          SizedBox(
            width: 88,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text.rich(
                    TextSpan(
                      children: timeSpans(
                        formatStudyTime(seconds),
                        color: seconds > 0 ? textColor : secondaryColor,
                      ),
                    ),
                  ),
                ),
                // その日の目標を達成したか（時間の下に小さく）
                if (goalAchieved != null) ...[
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: goalAchieved!
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AppIcon(
                                AppIcons.checkCircleFill,
                                size: 14,
                                color: AppColors.green,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                "目標達成",
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.green,
                                ),
                              ),
                            ],
                          )
                        : Text(
                            "目標に届かず",
                            style: TextStyle(
                              fontSize: 12,
                              color: secondaryColor,
                            ),
                          ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
