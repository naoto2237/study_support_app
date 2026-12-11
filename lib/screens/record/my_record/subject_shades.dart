// ======================================================================
// 【しくみ】学習記録の、教科のならべ方
//
// 主なクラス: SubjectShades
// 使う場所: my_record_screen.dart／subject_time_section.dart
// ・多い順にならべる。「指定なし」（教科をえらばずに計った時間）は、いつもいちばん後ろ
// ・教科ごとの色分けは、なくした（2026-12-11 に決定）
// ======================================================================

import 'package:study_support_app/screens/record/my_record/study_record_row.dart';

class SubjectShades {
  SubjectShades._();

  static const String unassigned = StudyRecordRow.unassigned;

  // 多い順（「指定なし」は、いつもいちばん後ろ）
  static List<String> order(Map<String, int> totals) {
    return totals.entries.where((e) => e.value > 0).map((e) => e.key).toList()
      ..sort((a, b) {
        if (a == unassigned) return 1;
        if (b == unassigned) return -1;
        return totals[b]!.compareTo(totals[a]!);
      });
  }
}
