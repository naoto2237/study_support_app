// ======================================================================
// 【部品】教科ごとの時間（学習記録の、グラフの下）
//
// 主なクラス: SubjectTimeList
// ・上でえらんだ期間（週・月・年）の、教科ごとの合計を多い順に5つまで
// ・右に、期間の合計のうち何%か、と時間
// ・「指定なし」（教科をえらばずに計った時間）も出す。並びは、指定なしもふくめて時間の多い順（2026-12-12）
// ・期間の中に記録がないときは、何も出さない
// ・数字は my_record_screen.dart が読んだもの（タイマーを止めて保存されたら、すぐ変わる）
// ======================================================================

import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/data/profile_options.dart';
import 'package:study_support_app/screens/record/my_record/study_record_row.dart';
import 'package:study_support_app/screens/record/my_record/subject_shades.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/time_spans.dart';

class SubjectTimeList extends StatelessWidget {
  // 教科 → 秒（「指定なし」もふくむ）
  final Map<String, int> totals;

  // 期間の合計（秒。何%かを出すため）
  final int periodSeconds;

  const SubjectTimeList({
    super.key,
    required this.totals,
    required this.periodSeconds,
  });

  @override
  Widget build(BuildContext context) {
    final names = [
      ...SubjectShades.order(
        totals,
      ).where((n) => n != SubjectShades.unassigned).take(5),
      if (totals.containsKey(SubjectShades.unassigned))
        SubjectShades.unassigned,
    ]..sort((a, b) => (totals[b] ?? 0).compareTo(totals[a] ?? 0));
    if (names.isEmpty) return const SizedBox.shrink();

    final p = context.pal;

    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 6, 0, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '教科ごとの時間',
            style: TextStyle(
              color: p.text,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          for (final name in names)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                children: [
                  SizedBox(
                    width: 26,
                    child: AppIcon(
                      ProfileOptions.subjectIcon(name),
                      size: 22,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.text,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (periodSeconds > 0)
                    Text(
                      '${(totals[name]! * 100 / periodSeconds).round()}%',
                      style: TextStyle(
                        fontFamily: 'Roboto',
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: p.muted,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 96,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text.rich(
                        TextSpan(
                          children: timeSpans(
                            StudyRecordRow.formatStudyTime(totals[name]!),
                            color: p.text,
                            numberSize: 17,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
