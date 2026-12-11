// ======================================================================
// 【画面】すべての計画（今日から先のやることを、日にちごとに）
//
// 主なクラス: AllPlansScreen
// 開き方: plan_screen.dart の「すべての計画を見る」
// ・行を押すと直す。日にちの横の＋で、その日にやることを足す
// ======================================================================

import 'package:flutter/material.dart';
import 'package:study_support_app/theme/time_spans.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/screens/plan/plan_editors.dart';
import 'package:study_support_app/screens/plan/plan_widgets.dart';
import 'package:study_support_app/services/study_plan.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/empty_message.dart';
import 'package:study_support_app/theme/error_dialog.dart';

class AllPlansScreen extends StatelessWidget {
  // 試験の一覧（やることを足すときにえらぶ・どの試験のものかを出す）
  final List<PlanTest> tests;

  // わたすと、その試験のやることだけを出す
  final String? planId;

  const AllPlansScreen({super.key, this.tests = const [], this.planId});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    PlanTest? only;
    for (final t in tests) {
      if (t.id == planId) only = t;
    }
    // 全部の試験を出していて、試験が2つ以上なら、どの試験のやることかを出す
    final names = only == null && tests.length > 1
        ? {for (final t in tests) t.id: t.name.isEmpty ? '試験' : t.name}
        : null;

    return Scaffold(
      backgroundColor: HomeTone.bg(context),
      appBar: AppBar(
        titleSpacing: 0,
        backgroundColor: HomeTone.bg(context),
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        iconTheme: IconThemeData(color: p.text),
        title: Text(
          only == null
              ? 'すべての計画'
              : '${only.name.isEmpty ? '試験' : only.name}の計画',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          // 右のアイコンにぶつからないよう 1.3倍まで
          textScaler: MediaQuery.textScalerOf(
            context,
          ).clamp(maxScaleFactor: 1.3),
          style: TextStyle(
            color: p.text,
            fontSize: 21,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'やることを足す',
            onPressed: () =>
                showPlanItemEditor(context, tests: tests, planId: planId),
            icon: AppIcon(AppIcons.plus, size: 25, color: p.text),
          ),
        ],
      ),
      body: StreamBuilder<List<PlanItem>>(
        stream: StudyPlan.itemsFrom(StudyPlan.todayKey),
        builder: (context, snap) {
          if (snap.hasError) {
            return const EmptyMessage(
              text: '計画を読みこめませんでした',
              subText: '通信の状態を確かめてください',
            );
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final items = snap.data!
              .where((i) => planId == null || i.planId == planId)
              .toList();
          if (items.isEmpty) {
            return const EmptyMessage(
              text: 'まだ計画がありません',
              subText: '右上の＋か、AIに作ってもらって足せます',
            );
          }

          final byDay = <String, List<PlanItem>>{};
          for (final i in items) {
            byDay.putIfAbsent(i.date, () => []).add(i);
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(17, 4, 17, 28),
            children: [
              for (final day in byDay.entries) ...[
                _DayCard(
                  day: day.key,
                  items: day.value,
                  tests: tests,
                  planId: planId,
                  planNames: names,
                ),
                // 日にちの間は、細い線（画面のはしまで）
                if (day.key != byDay.keys.last) const HairDivider(),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _DayCard extends StatelessWidget {
  final String day;
  final List<PlanItem> items;
  final List<PlanTest> tests;
  final String? planId;
  final Map<String, String>? planNames;

  const _DayCard({
    required this.day,
    required this.items,
    this.tests = const [],
    this.planId,
    this.planNames,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final isToday = day == StudyPlan.todayKey;
    final total = items.fold<int>(0, (s, i) => s + i.minutes);

    // 箱にせず、日にちの見出し（16・bold）の下に、やることを並べる
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                StudyPlan.shortLabel(day),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: p.text,
                ),
              ),
              // 今日は、灰色の札（角丸6・12）
              if (isToday) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: HomeTone.fill(context),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '今日',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: p.text,
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 8),
              Text.rich(
                TextSpan(
                  children: timeSpans(
                    StudyPlan.minutesLabel(total),
                    color: p.secondary,
                    numberSize: 13,
                    unitSize: 11,
                  ),
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'この日にやることを足す',
                onPressed: () => showPlanItemEditor(
                  context,
                  day: day,
                  tests: tests,
                  planId: planId,
                ),
                icon: AppIcon(
                  AppIcons.plus,
                  size: 20,
                  color: AppColors.primaryInk,
                ),
              ),
            ],
          ),
          for (final item in items)
            PlanItemRow(
              item: item,
              planName: planNames?[item.planId],
              onTap: () =>
                  showPlanItemEditor(context, item: item, tests: tests),
              onDone: (done) async {
                try {
                  await StudyPlan.setDone(item, done);
                } catch (e) {
                  debugPrint('やることを保存できませんでした: $e');
                  if (context.mounted) {
                    await showErrorDialog(context, '保存できませんでした。\nもう一度お試しください。');
                  }
                }
              },
            ),
        ],
      ),
    );
  }
}
