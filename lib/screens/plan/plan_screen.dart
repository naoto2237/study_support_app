// ======================================================================
// 【画面】学習計画（下のタブ「学習計画」）
//
// 主なクラス: PlanScreen
// 開き方: main.dart の MainNavigationScreen
// ・試験があるとき：上のカードに「あと○日」と、計画のうち何％できたか
// ・試験がないとき：上のカードは「試験の日を決める」ボタン
// ・どちらのときも、今日のやることと、AI に計画を作ってもらうボタン
// ・データのしくみは services/study_plan.dart
// ======================================================================

import 'package:flutter/material.dart';
import 'package:study_support_app/screens/chat/chat_button.dart';
import 'package:study_support_app/screens/notification/notification_bell.dart';
import 'package:study_support_app/screens/plan/ai_plan_screen.dart';
import 'package:study_support_app/screens/plan/all_plans_screen.dart';
import 'package:study_support_app/screens/plan/plan_editors.dart';
import 'package:study_support_app/screens/plan/plan_widgets.dart';
import 'package:study_support_app/services/study_plan.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/error_dialog.dart';

class PlanScreen extends StatelessWidget {
  const PlanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return Scaffold(
      backgroundColor: p.page,
      appBar: AppBar(
        centerTitle: false,
        backgroundColor: p.page,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        title: Text(
          '学習計画',
          style: TextStyle(
            color: p.text,
            fontSize: 19,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(left: 9),
            child: ChatButton(color: p.text, badgeBorderColor: p.page),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 7),
            child: NotificationBellButton(
              color: p.text,
              badgeBorderColor: p.page,
            ),
          ),
        ],
      ),
      body: StreamBuilder<PlanTest?>(
        stream: StudyPlan.test(),
        builder: (context, testSnap) {
          final test = testSnap.data;
          // 何％できたかを、計画を始めた日から数えるので、その日から読む
          final today = StudyPlan.todayKey;
          final from = test != null && test.startDate.compareTo(today) < 0
              ? test.startDate
              : today;

          return StreamBuilder<List<PlanItem>>(
            stream: StudyPlan.itemsFrom(from),
            builder: (context, snap) {
              if (snap.hasError || testSnap.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      '計画を読みこめませんでした。\n通信の状態を確かめてください。',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, color: AppColors.red),
                    ),
                  ),
                );
              }
              if (!snap.hasData ||
                  testSnap.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              return PlanBody(test: test, items: snap.data!);
            },
          );
        },
      ),
    );
  }
}

class PlanBody extends StatelessWidget {
  final PlanTest? test;
  final List<PlanItem> items;

  const PlanBody({super.key, required this.test, required this.items});

  Future<void> _setDone(BuildContext context, PlanItem item, bool done) async {
    try {
      await StudyPlan.setDone(item, done);
    } catch (e) {
      debugPrint('やることを保存できませんでした: $e');
      if (context.mounted) {
        await showErrorDialog(context, '保存できませんでした。\nもう一度お試しください。');
      }
    }
  }

  void _openAi(BuildContext context, {required bool remake}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AiPlanScreen(test: test!, items: items, remake: remake),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 試験があって、まだ終わっていない（今日が試験の日もふくむ）
    final t = test;
    if (t == null || StudyPlan.daysUntil(t.date) < 0) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          _NoTestCard(finished: t),
          const SizedBox(height: 16),
          const _HowToCard(),
        ],
      );
    }

    // この試験の計画（試験の日より後のものは出さない）
    final today = StudyPlan.todayKey;
    final plan = items.where((i) => i.date.compareTo(t.date) <= 0).toList();
    final todays = plan.where((i) => i.date == today).toList();
    final upcoming = plan.where((i) => i.date.compareTo(today) > 0).toList();
    final hasPlan = todays.isNotEmpty || upcoming.isNotEmpty;

    final aiCard = hasPlan
        ? PlanAiCard(
            title: 'AIに計画を立てなおしてもらう',
            note: 'できなかった分を、のこりの日に回します',
            onTap: () => _openAi(context, remake: true),
          )
        : PlanAiCard(
            title: 'AIに計画を作ってもらう',
            note: '試験の日までの、毎日のやることを作ります',
            onTap: () => _openAi(context, remake: false),
          );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        _TestCard(test: t, items: items),
        const SizedBox(height: 16),
        // まだ計画がないときは、AI のボタンを先に出す
        if (!hasPlan) ...[aiCard, const SizedBox(height: 12)],
        _TodayCard(
          items: todays,
          upcoming: upcoming,
          hasPlan: hasPlan,
          onDone: (item, done) => _setDone(context, item, done),
        ),
        if (hasPlan) ...[const SizedBox(height: 12), aiCard],
      ],
    );
  }
}

// ---------------------------------------------------------------------
// 試験がないときの、使い方の説明
// ---------------------------------------------------------------------
class _HowToCard extends StatelessWidget {
  const _HowToCard();

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    Widget step(IconData icon, String title, String note) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: p.primarySoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Center(
              child: AppIcon(icon, size: 22, color: AppColors.primaryInk),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.bold,
                    color: p.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  note,
                  style: TextStyle(fontSize: 12.5, color: p.secondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return PlanCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '使い方',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: p.text,
            ),
          ),
          const SizedBox(height: 4),
          step(AppIcons.flag, '試験の日を決める', '定期テスト、受験、資格など'),
          step(AppIcons.sparkle, 'AIが計画を作る', 'その日までの、毎日のやることを作ります'),
          step(AppIcons.checkCircle, '終わったら印をつける', 'できなかった分は、AIが立てなおします'),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------
// 試験があるときの、上のカード
// ---------------------------------------------------------------------
class _TestCard extends StatelessWidget {
  final PlanTest test;
  final List<PlanItem> items;

  const _TestCard({required this.test, required this.items});

  @override
  Widget build(BuildContext context) {
    final days = StudyPlan.daysUntil(test.date);

    // 計画を始めた日から、試験の日までのやることのうち、終わった分（時間で数える）
    final inRange = items.where(
      (i) =>
          i.date.compareTo(test.startDate) >= 0 &&
          i.date.compareTo(test.date) <= 0,
    );
    final total = inRange.fold<int>(0, (s, i) => s + i.minutes);
    final done = inRange
        .where((i) => i.done)
        .fold<int>(0, (s, i) => s + i.minutes);
    final rate = total == 0 ? 0.0 : done / total;

    const white = Colors.white;
    TextStyle style(double size, [FontWeight w = FontWeight.bold]) =>
        TextStyle(fontSize: size, fontWeight: w, color: white);

    return PlanCard(
      color: AppColors.primaryStrong,
      padding: const EdgeInsets.fromLTRB(20, 14, 8, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppIcon(AppIcons.flag, size: 20, color: white),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${test.name}・${StudyPlan.longLabel(test.date)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style(13.5, FontWeight.w600),
                ),
              ),
              IconButton(
                tooltip: '試験を変える',
                onPressed: () => showTestEditor(context, current: test),
                icon: AppIcon(AppIcons.pencilSimple, size: 21, color: white),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (days == 0)
                  Text('今日が試験の日です', style: style(24))
                else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text('あと', style: style(16)),
                      Text('$days', style: style(40)),
                      Text('日', style: style(16)),
                    ],
                  ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: rate,
                    minHeight: 8,
                    color: white,
                    backgroundColor: AppColors.primaryStrongDeep,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  total == 0
                      ? 'まだ計画がありません'
                      : '計画のうち ${(rate * 100).round()}% できた',
                  style: style(13, FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------
// 試験がないときの、上のカード（finished：日がすぎた試験）
// ---------------------------------------------------------------------
class _NoTestCard extends StatelessWidget {
  final PlanTest? finished;

  const _NoTestCard({this.finished});

  @override
  Widget build(BuildContext context) {
    const white = Colors.white;
    final ended = finished;

    return PlanCard(
      color: AppColors.primaryStrong,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppIcon(AppIcons.flag, size: 20, color: white),
              const SizedBox(width: 6),
              const Text(
                '次の試験',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            ended != null
                ? '${ended.name}、おつかれさまでした。\n次の試験の日を決めましょう'
                : '試験の日を決めると、\nその日までの計画を作れます',
            style: const TextStyle(
              fontSize: 16,
              height: 1.45,
              fontWeight: FontWeight.bold,
              color: white,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton.icon(
              onPressed: () => showTestEditor(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: white,
                foregroundColor: AppColors.primaryDeep,
                elevation: 0,
                shape: const StadiumBorder(),
              ),
              icon: AppIcon(
                AppIcons.plus,
                size: 20,
                color: AppColors.primaryDeep,
              ),
              label: const Text(
                '試験の日を決める',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------
// 今日のやること（upcoming をわたすと、その下に「これから」も出す）
// ---------------------------------------------------------------------
class _TodayCard extends StatelessWidget {
  final List<PlanItem> items;
  final List<PlanItem> upcoming;
  final bool hasPlan;
  final void Function(PlanItem item, bool done) onDone;

  const _TodayCard({
    required this.items,
    required this.upcoming,
    required this.hasPlan,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final total = items.fold<int>(0, (s, i) => s + i.minutes);
    final done = items
        .where((i) => i.done)
        .fold<int>(0, (s, i) => s + i.minutes);

    // これからの日（2日分まで）：日にちごとに、教科と合計の時間
    final byDay = <String, List<PlanItem>>{};
    for (final i in upcoming) {
      byDay.putIfAbsent(i.date, () => []).add(i);
    }
    final nextDays = byDay.entries.take(2).toList();

    return PlanCard(
      padding: const EdgeInsets.fromLTRB(14, 16, 18, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 6, bottom: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '今日のやること',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: p.text,
                    ),
                  ),
                ),
                if (total > 0)
                  Text(
                    '${StudyPlan.minutesLabel(done)} / ${StudyPlan.minutesLabel(total)}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primaryInk,
                    ),
                  ),
              ],
            ),
          ),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 0, 4),
              child: Text(
                hasPlan ? '今日のやることはありません' : 'AIに作ってもらうか、自分で足せます',
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.5,
                  color: p.secondary,
                ),
              ),
            ),
          for (final item in items)
            PlanItemRow(
              item: item,
              onDone: (d) => onDone(item, d),
              onTap: () => showPlanItemEditor(context, item: item),
            ),
          Padding(
            padding: const EdgeInsets.only(left: 6),
            child: PlanTextButton(
              icon: AppIcons.plus,
              text: 'やることを足す',
              onTap: () => showPlanItemEditor(context),
            ),
          ),
          if (nextDays.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 0, 4),
              child: Text(
                'これから',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: p.secondary,
                ),
              ),
            ),
            for (final day in nextDays)
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 3, 0, 3),
                child: Row(
                  children: [
                    SizedBox(
                      width: 88,
                      child: Text(
                        StudyPlan.shortLabel(day.key),
                        style: TextStyle(fontSize: 13, color: p.secondary),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        day.value.map((i) => i.subject).toSet().join('・'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: p.text,
                        ),
                      ),
                    ),
                    Text(
                      StudyPlan.minutesLabel(
                        day.value.fold<int>(0, (s, i) => s + i.minutes),
                      ),
                      style: TextStyle(fontSize: 13, color: p.secondary),
                    ),
                  ],
                ),
              ),
          ],
          if (upcoming.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: PlanTextButton(
                icon: AppIcons.caretRight,
                text: 'すべての計画を見る',
                iconAfter: true,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AllPlansScreen()),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
