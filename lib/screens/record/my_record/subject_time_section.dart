// ======================================================================
// 【部品】教科ごとの時間（学習記録の、グラフの下）
//
// 主なクラス: SubjectTimeSection / SubjectTimeList
// ・上の青いカードでえらんだ期間（週・月・年）の、教科ごとの合計を多い順に5つまで
// ・教科をえらんで計った記録がないときは、何も出さない
// ・使うデータ: users/{uid}/studyRecords（タイマーを止めて保存されたら、すぐ変わる）
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/data/profile_options.dart';
import 'package:study_support_app/screens/record/my_record/study_record_row.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/time_spans.dart';

class SubjectTimeSection extends StatefulWidget {
  final String userId;

  // 期間の最初の日と最後の日（"2026-11-12" の形）
  final String startId;
  final String endId;

  const SubjectTimeSection({
    super.key,
    required this.userId,
    required this.startId,
    required this.endId,
  });

  @override
  State<SubjectTimeSection> createState() => _SubjectTimeSectionState();
}

class _SubjectTimeSectionState extends State<SubjectTimeSection> {
  // 描き直すたびに読み直さないよう、最初に1回だけ作る
  late final Stream<QuerySnapshot<Map<String, dynamic>>>? _records =
      widget.userId.isEmpty
      ? null
      : FirebaseFirestore.instance
            .collection('users')
            .doc(widget.userId)
            .collection('studyRecords')
            .snapshots();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _records,
      builder: (context, snapshot) {
        final totals = <String, int>{};

        for (final doc in snapshot.data?.docs ?? const []) {
          // 文書のIDは日付なので、文字の順＝日付の順
          if (doc.id.compareTo(widget.startId) < 0) continue;
          if (doc.id.compareTo(widget.endId) > 0) continue;

          StudyRecordRow.subjectsOf(doc.data()).forEach((name, seconds) {
            if (name == StudyRecordRow.unassigned) return;
            totals[name] = (totals[name] ?? 0) + seconds;
          });
        }

        return SubjectTimeList(totals: totals);
      },
    );
  }
}

// 見た目だけの部分（教科 → 秒）
class SubjectTimeList extends StatelessWidget {
  final Map<String, int> totals;

  const SubjectTimeList({super.key, required this.totals});

  @override
  Widget build(BuildContext context) {
    if (totals.isEmpty) return const SizedBox.shrink();

    final p = context.pal;
    final entries = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final max = entries.first.value;

    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 10, 2, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '教科ごとの時間',
            style: TextStyle(
              color: p.text,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          for (final entry in entries.take(5))
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Row(
                children: [
                  SizedBox(
                    width: 26,
                    child: AppIcon(
                      ProfileOptions.subjectIcon(entry.key),
                      size: 22,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                entry.key,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: p.text,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            Text.rich(
                              TextSpan(
                                children: timeSpans(
                                  StudyRecordRow.formatStudyTime(entry.value),
                                  color: p.text,
                                  numberSize: 16,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: entry.value / max,
                            minHeight: 8,
                            color: AppColors.primary,
                            backgroundColor: p.primarySoft,
                          ),
                        ),
                      ],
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
