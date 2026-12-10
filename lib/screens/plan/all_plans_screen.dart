// ======================================================================
// 【画面】すべての計画（今日から先のやることを、日にちごとに）
//
// 主なクラス: AllPlansScreen
// 開き方: plan_screen.dart の「すべての計画を見る」
// ・行を押すと直す。日にちの横の＋で、その日にやることを足す
// ======================================================================

import 'package:flutter/material.dart';
import 'package:study_support_app/screens/plan/plan_editors.dart';
import 'package:study_support_app/screens/plan/plan_widgets.dart';
import 'package:study_support_app/services/study_plan.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/empty_message.dart';
import 'package:study_support_app/theme/error_dialog.dart';

class AllPlansScreen extends StatelessWidget {
  const AllPlansScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return Scaffold(
      backgroundColor: p.page,
      appBar: AppBar(
        backgroundColor: p.page,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        iconTheme: IconThemeData(color: p.text),
        title: Text(
          'すべての計画',
          style: TextStyle(
            color: p.text,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'やることを足す',
            onPressed: () => showPlanItemEditor(context),
            icon: AppIcon(AppIcons.plus, size: 24, color: p.text),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: StreamBuilder<List<PlanItem>>(
        stream: StudyPlan.itemsFrom(StudyPlan.todayKey),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Text(
                '計画を読みこめませんでした。\n通信の状態を確かめてください。',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: AppColors.red),
              ),
            );
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final items = snap.data!;
          if (items.isEmpty) {
            return const EmptyMessage(
              icon: AppIcons.calendarBlank,
              text: 'まだ計画がありません',
              subText: '右上の＋か、AIに作ってもらって足せます',
            );
          }

          final byDay = <String, List<PlanItem>>{};
          for (final i in items) {
            byDay.putIfAbsent(i.date, () => []).add(i);
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            children: [
              for (final day in byDay.entries) ...[
                _DayCard(day: day.key, items: day.value),
                const SizedBox(height: 12),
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

  const _DayCard({required this.day, required this.items});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final isToday = day == StudyPlan.todayKey;
    final total = items.fold<int>(0, (s, i) => s + i.minutes);

    return PlanCard(
      padding: const EdgeInsets.fromLTRB(14, 6, 18, 8),
      child: Column(
        children: [
          Row(
            children: [
              const SizedBox(width: 6),
              Text(
                isToday
                    ? '今日　${StudyPlan.shortLabel(day)}'
                    : StudyPlan.shortLabel(day),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: isToday ? AppColors.primaryInk : p.text,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                StudyPlan.minutesLabel(total),
                style: TextStyle(fontSize: 13, color: p.secondary),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'この日にやることを足す',
                onPressed: () => showPlanItemEditor(context, day: day),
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
              onTap: () => showPlanItemEditor(context, item: item),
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
