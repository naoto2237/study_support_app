// ======================================================================
// 【画面】学習計画（下のタブ「学習計画」）
//
// 主なクラス: PlanScreen
// 開き方: main.dart の MainNavigationScreen
// ・見た目はホームを基準にそろえる（白い地、左右17、見出し18、進み具合の線8。2026-12-11）
// ・試験はいくつでも作れる（2026-12-11）。2つ以上あると、上に丸で並ぶ（中に、あと何日）
//   「すべて」：試験ごとの行（あと何日・何％）と、全部の試験の今日のやること（どの試験かも出す）
//   試験をえらぶ：その試験の「あと○日」と何％できたか、その試験のやることと、AI のボタン
// ・試験がないとき：上は「試験を足す」ボタン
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
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/theme/time_spans.dart';
import 'package:study_support_app/theme/see_all_button.dart';
import 'package:study_support_app/theme/empty_message.dart';
import 'package:study_support_app/theme/story_ring.dart';

class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  // えらんでいる試験（null：すべて）
  String? _selected;

  @override
  void initState() {
    super.initState();
    // 前の、1つだけの試験があれば、新しい場所へ移す
    StudyPlan.migrateLegacyTest().catchError(
      (Object e) => debugPrint('前の試験を移せませんでした: $e'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return Scaffold(
      backgroundColor: HomeTone.bg(context),
      appBar: AppBar(
        backgroundColor: HomeTone.bg(context),
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        title: Text(
          '学習計画',
          // 字を大きくする設定でも、右のアイコンにぶつからないよう 1.3倍まで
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
          ChatButton(color: p.text, badgeBorderColor: HomeTone.bg(context)),
          NotificationBellButton(
            color: p.text,
            badgeBorderColor: HomeTone.bg(context),
          ),
        ],
      ),
      body: StreamBuilder<List<PlanTest>>(
        stream: StudyPlan.tests(),
        builder: (context, testSnap) {
          final tests = testSnap.data ?? const <PlanTest>[];
          // 何％できたかを、計画を始めた日から数えるので、いちばん早い始めた日から読む
          var from = StudyPlan.todayKey;
          for (final t in tests) {
            if (StudyPlan.daysUntil(t.date) >= 0 &&
                t.startDate.compareTo(from) < 0) {
              from = t.startDate;
            }
          }

          return StreamBuilder<List<PlanItem>>(
            stream: StudyPlan.itemsFrom(from),
            builder: (context, snap) {
              if (snap.hasError || testSnap.hasError) {
                return const EmptyMessage(
                  text: '計画を読みこめませんでした',
                  subText: '通信の状態を確かめてください',
                );
              }
              if (!snap.hasData || !testSnap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              return PlanBody(
                tests: tests,
                items: snap.data!,
                selected: _selected,
                onSelect: (id) => setState(() => _selected = id),
              );
            },
          );
        },
      ),
    );
  }
}

class PlanBody extends StatelessWidget {
  final List<PlanTest> tests;
  final List<PlanItem> items;

  // えらんでいる試験（null：すべて）
  final String? selected;
  final ValueChanged<String?> onSelect;

  const PlanBody({
    super.key,
    required this.tests,
    required this.items,
    this.selected,
    required this.onSelect,
  });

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

  void _openAi(BuildContext context, PlanTest test, {required bool remake}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AiPlanScreen(test: test, items: items, remake: remake),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // まだ終わっていない試験（今日が試験の日もふくむ）と、日がすぎた試験
    final active = tests
        .where((t) => StudyPlan.daysUntil(t.date) >= 0)
        .toList();
    final ended = tests.where((t) => StudyPlan.daysUntil(t.date) < 0).toList();

    // 上の丸の並び（試験が1つもないときは出さない）
    final row = tests.isEmpty
        ? null
        : _TestRow(
            tests: [...active, ...ended.reversed],
            showAll: active.length > 1,
            selected: selected,
            onSelect: onSelect,
          );

    // えらんでいる試験。まだ終わっていない試験が1つだけなら、えらんでいなくてもそれ
    PlanTest? test;
    for (final t in tests) {
      if (t.id == selected) test = t;
    }
    if (test == null && active.length == 1) test = active.first;

    if (active.isEmpty && test == null) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(17, 4, 17, 28),
        children: [
          if (row != null) ...[row, const SizedBox(height: 16)],
          _NoTestCard(finished: ended.isEmpty ? null : ended.last),
          // 大きなまとまりの間は、太い灰色の帯（Instagram と同じ）
          const SizedBox(height: 28),
          const SectionBand(),
          const SizedBox(height: 18),
          const _HowToCard(),
        ],
      );
    }

    // 試験ごとの名前（やることの行に、どの試験のものかを出す）
    final names = {for (final t in tests) t.id: t.name.isEmpty ? '試験' : t.name};
    final lastDay = {for (final t in tests) t.id: t.date};

    // 出すやること：えらんだ試験のもの、または全部。試験の日より後のものは出さない
    final today = StudyPlan.todayKey;
    final shown = items.where((i) {
      if (test != null && i.planId != test.id) return false;
      final end = lastDay[i.planId];
      return end == null || i.date.compareTo(end) <= 0;
    }).toList();
    final todays = shown.where((i) => i.date == today).toList();
    final upcoming = shown.where((i) => i.date.compareTo(today) > 0).toList();
    final hasPlan = todays.isNotEmpty || upcoming.isNotEmpty;

    final t = test;
    final testEnded = t != null && StudyPlan.daysUntil(t.date) < 0;

    // AI のボタン（計画がないときは青い主なボタン、あるときは灰色のボタン）
    Widget? aiButton;
    if (t != null && !testEnded) {
      aiButton = hasPlan
          ? PlanAiButton(
              text: 'AIで立てなおす',
              note: 'できなかった分を、のこりの日に回します',
              primary: false,
              onTap: () => _openAi(context, t, remake: true),
            )
          : PlanAiButton(
              text: 'AIに計画を作ってもらう',
              note: '試験の日までの、毎日のやることを作ります',
              primary: true,
              onTap: () => _openAi(context, t, remake: false),
            );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(17, 4, 17, 28),
      children: [
        // 試験が2つ以上あるときだけ、上に丸を並べる
        if (row != null && tests.length > 1) ...[
          row,
          const SizedBox(height: 16),
        ],
        if (t == null)
          // すべて：試験ごとに、あと何日と、何％できたか（行の間は細い線）
          for (final a in active) ...[
            _TestSummary(test: a, items: items, onTap: () => onSelect(a.id)),
            if (a != active.last) const HairDivider(bleed: 0),
          ]
        else
          _TestCard(test: t, items: items),
        // 試験が1つだけのときは、ここから試験を足す
        if (tests.length == 1)
          Align(
            alignment: Alignment.centerLeft,
            child: PlanTextButton(
              icon: AppIcons.plus,
              text: 'ほかの試験を足す',
              onTap: () => showTestEditor(context),
            ),
          ),
        // まとまりの間は、細い線（ホームと同じ）
        const SizedBox(height: 8),
        const HairDivider(),
        const SizedBox(height: 16),
        // まだ計画がないときは、AI のボタンを先に出す
        if (!hasPlan && aiButton != null) ...[
          aiButton,
          const SizedBox(height: 18),
        ],
        if (!testEnded)
          _TodayCard(
            items: todays,
            upcoming: upcoming,
            hasPlan: hasPlan,
            tests: tests,
            planId: t?.id,
            // 全部の試験を出しているときだけ、どの試験のやることかを出す
            planNames: t == null ? names : null,
            onDone: (item, done) => _setDone(context, item, done),
          ),
        if (hasPlan && aiButton != null) ...[
          const SizedBox(height: 8),
          const HairDivider(),
          const SizedBox(height: 16),
          aiButton,
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------
// 上の、試験の丸の並び（ホームの曜日の丸と同じ形）
// ・「すべて」（まだ終わっていない試験が2つ以上のとき）
// ・試験ごとの丸（中に、あと何日）・＋（試験を足す）
// ・えらんだ丸は、青の輪
// ---------------------------------------------------------------------
class _TestRow extends StatelessWidget {
  final List<PlanTest> tests;
  final bool showAll;
  final String? selected;
  final ValueChanged<String?> onSelect;

  const _TestRow({
    required this.tests,
    required this.showAll,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final picked = tests.any((t) => t.id == selected) ? selected : null;

    Widget item({
      required String label,
      required bool active,
      required Widget inside,
      required VoidCallback onTap,
      String? semantics,
    }) {
      return Semantics(
        button: true,
        selected: active,
        label: semantics ?? label,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            width: 68,
            child: Column(
              children: [
                StoryRing(
                  size: 58,
                  active: active,
                  gapColor: HomeTone.bg(context),
                  child: ColoredBox(
                    color: HomeTone.fill(context),
                    child: Center(child: inside),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: active ? FontWeight.bold : FontWeight.normal,
                    color: active ? p.text : p.secondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // 「すべて」がないときは、えらんでいなければ、はじめのまだ終わっていない試験
    String? current = picked;
    if (current == null && !showAll) {
      for (final t in tests) {
        if (StudyPlan.daysUntil(t.date) >= 0) {
          current = t.id;
          break;
        }
      }
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showAll)
            item(
              label: 'すべて',
              active: picked == null,
              inside: AppIcon(AppIcons.calendarBlank, size: 22, color: p.text),
              onTap: () => onSelect(null),
              semantics: 'すべての試験',
            ),
          for (final t in tests)
            item(
              label: t.name.isEmpty ? '試験' : t.name,
              active: current == t.id,
              inside: _daysInside(context, t),
              onTap: () => onSelect(t.id),
              semantics:
                  '${t.name.isEmpty ? '試験' : t.name}、${StudyPlan.longLabel(t.date)}',
            ),
          if (tests.length < StudyPlan.maxTests)
            item(
              label: '試験を足す',
              active: false,
              inside: AppIcon(AppIcons.plus, size: 22, color: p.text),
              onTap: () => showTestEditor(context),
            ),
        ],
      ),
    );
  }

  // 丸の中：あと何日（今日なら「今日」、すぎたら「終了」）
  Widget _daysInside(BuildContext context, PlanTest t) {
    final p = context.pal;
    final days = StudyPlan.daysUntil(t.date);
    if (days <= 0) {
      return Text(
        days == 0 ? '今日' : '終了',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: days == 0 ? AppColors.red : p.secondary,
        ),
      );
    }
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$days',
            style: const TextStyle(
              fontFamily: 'Roboto',
              fontFeatures: [FontFeature.tabularFigures()],
              fontSize: 17,
              fontWeight: FontWeight.w500,
            ),
          ),
          const TextSpan(
            text: '日',
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
          ),
        ],
      ),
      style: TextStyle(color: p.text),
    );
  }
}

// ---------------------------------------------------------------------
// 「すべて」のときの、試験1つ分の行（押すと、その試験をえらぶ）
// ---------------------------------------------------------------------
class _TestSummary extends StatelessWidget {
  final PlanTest test;
  final List<PlanItem> items;
  final VoidCallback onTap;

  const _TestSummary({
    required this.test,
    required this.items,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final days = StudyPlan.daysUntil(test.date);
    final rate = _doneRate(test, items);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            AppIcon(AppIcons.flag, size: 22, color: AppColors.red),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    test.name.isEmpty ? '試験' : test.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: p.text,
                    ),
                  ),
                  Text(
                    StudyPlan.longLabel(test.date),
                    style: TextStyle(fontSize: 14, color: p.secondary),
                  ),
                ],
              ),
            ),
            Text.rich(
              TextSpan(
                children: days == 0
                    ? [const TextSpan(text: '今日')]
                    : [
                        const TextSpan(text: 'あと'),
                        TextSpan(
                          text: '$days',
                          style: const TextStyle(
                            fontFamily: 'Roboto',
                            fontFeatures: [FontFeature.tabularFigures()],
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const TextSpan(text: '日'),
                      ],
              ),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: p.text,
              ),
            ),
            const SizedBox(width: 14),
            SizedBox(
              width: 44,
              child: Text(
                rate == null ? '–' : '${(rate * 100).floor()}%',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontFamily: 'Roboto',
                  fontFeatures: const [FontFeature.tabularFigures()],
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: rate == null ? p.secondary : p.text,
                ),
              ),
            ),
            const SizedBox(width: 4),
            AppIcon(AppIcons.caretRight, size: 16, color: p.secondary),
          ],
        ),
      ),
    );
  }
}

// その試験の計画のうち、終わった分の割合（時間で数える）。計画がなければ null
double? _doneRate(PlanTest test, List<PlanItem> items) {
  final inRange = items.where(
    (i) =>
        i.planId == test.id &&
        i.date.compareTo(test.startDate) >= 0 &&
        i.date.compareTo(test.date) <= 0,
  );
  final total = inRange.fold<int>(0, (s, i) => s + i.minutes);
  if (total == 0) return null;
  final done = inRange
      .where((i) => i.done)
      .fold<int>(0, (s, i) => s + i.minutes);
  return done / total;
}

// ---------------------------------------------------------------------
// 試験がないときの、使い方の説明（見出し16、手順は題16・説明14）
// ---------------------------------------------------------------------
class _HowToCard extends StatelessWidget {
  const _HowToCard();

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    Widget step(IconData icon, Color color, String title, String note) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              // 線のアイコンだけ（うしろに面はつけない）
              SizedBox(width: 28, child: AppIcon(icon, size: 24, color: color)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: p.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      note,
                      style: TextStyle(fontSize: 14, color: p.secondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );

    return Column(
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
        step(AppIcons.flag, AppColors.red, '試験の日を決める', '定期テスト、受験、資格など'),
        step(
          AppIcons.sparkle,
          AppColors.primaryInk,
          'AIが計画を作る',
          'その日までの、毎日のやることを作ります',
        ),
        step(
          AppIcons.checkCircle,
          AppColors.green,
          '終わったら印をつける',
          'できなかった分は、AIが立てなおします',
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------
// 試験があるときの、上の部分（Instagram のプロフィールの形。2026-12-12）
// ・上：赤い旗と、試験の名前・日にち
// ・まん中：数字3つ（あと何日・できた分・今日のやること）。数字の下に小さな名前
// ・下：灰色の「試験を編集」ボタン（マイページの「プロフィール編集」と同じ形）
// ---------------------------------------------------------------------
class _TestCard extends StatelessWidget {
  final PlanTest test;
  final List<PlanItem> items;

  const _TestCard({required this.test, required this.items});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final days = StudyPlan.daysUntil(test.date);

    // 計画を始めた日から、試験の日までのやることのうち、終わった分（時間で数える）
    final rate = _doneRate(test, items);

    // 今日の、この試験のやることの時間
    final today = StudyPlan.todayKey;
    final todayMinutes = items
        .where((i) => i.planId == test.id && i.date == today)
        .fold<int>(0, (s, i) => s + i.minutes);

    Widget stat(String value, String label) => Expanded(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text.rich(
              TextSpan(
                children: timeSpans(
                  value,
                  color: p.text,
                  numberSize: 20,
                  unitSize: 13,
                  emptySize: 17,
                ),
              ),
            ),
            Text(
              label,
              maxLines: 1,
              style: TextStyle(fontSize: 13, color: p.secondary),
            ),
          ],
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 4),
        Row(
          children: [
            AppIcon(AppIcons.flag, size: 22, color: AppColors.red),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    test.name.isEmpty ? '試験' : test.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: p.text,
                    ),
                  ),
                  Text(
                    StudyPlan.longLabel(test.date),
                    style: TextStyle(fontSize: 14, color: p.secondary),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            stat(
              days < 0
                  ? '終了'
                  : days == 0
                  ? '今日'
                  : 'あと$days日',
              days <= 0 ? '試験の日' : '試験まで',
            ),
            stat(
              // 切り捨てる（四捨五入だと、終わっていないのに 100% になる。ホームと同じ）
              rate == null ? '–' : '${(rate * 100).floor()}%',
              'できた分',
            ),
            stat(
              todayMinutes == 0 ? '–' : StudyPlan.minutesLabel(todayMinutes),
              '今日のやること',
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 36,
          child: ElevatedButton(
            onPressed: () =>
                showTestEditor(context, current: test, items: items),
            style: ElevatedButton.styleFrom(
              backgroundColor: HomeTone.fill(context),
              foregroundColor: p.text,
              elevation: 0,
              shadowColor: Colors.transparent,
              minimumSize: const Size(0, 36),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text(
              '試験を編集',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------
// 試験がないときの、上の部分（finished：日がすぎた試験）
// ・何もないときの表示（EmptyMessage）と同じ形：20・bold の見出しと、うすい字の説明
// ---------------------------------------------------------------------
class _NoTestCard extends StatelessWidget {
  final PlanTest? finished;

  const _NoTestCard({this.finished});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final ended = finished;

    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        children: [
          Text(
            ended != null
                ? '${ended.name.isEmpty ? '試験' : ended.name}、おつかれさまでした'
                : '試験がまだありません',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              height: 1.4,
              fontWeight: FontWeight.bold,
              color: p.text,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            ended != null ? '次の試験を足しましょう' : '試験の日を決めると、その日までの計画を作れます',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, height: 1.5, color: p.secondary),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: ElevatedButton.icon(
              onPressed: () => showTestEditor(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const AppIcon(AppIcons.plus, size: 20, color: Colors.white),
              label: const Text(
                '試験を足す',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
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
// ・見出しは16・bold。「これから」の見出しの右に「すべて見る」
// ---------------------------------------------------------------------
class _TodayCard extends StatelessWidget {
  final List<PlanItem> items;
  final List<PlanItem> upcoming;
  final bool hasPlan;
  final List<PlanTest> tests;

  // えらんでいる試験（やることを足すときの、はじめの試験）
  final String? planId;

  // 試験ごとの名前（わたすと、やることの行に、どの試験のものかを出す）
  final Map<String, String>? planNames;
  final void Function(PlanItem item, bool done) onDone;

  const _TodayCard({
    required this.items,
    required this.upcoming,
    required this.hasPlan,
    required this.tests,
    this.planId,
    this.planNames,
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

    TextStyle heading() =>
        TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: p.text);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            children: [
              Expanded(child: Text('今日のやること', style: heading())),
              // できた時間／合計（押せないので、うすい字）
              if (total > 0)
                Text.rich(
                  TextSpan(
                    children: timeSpans(
                      '${StudyPlan.minutesLabel(done)} / ${StudyPlan.minutesLabel(total)}',
                      color: p.secondary,
                      numberSize: 14,
                      unitSize: 12,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 4),
            child: Text(
              hasPlan ? '今日のやることはありません' : 'AIに作ってもらうか、自分で足せます',
              style: TextStyle(fontSize: 14, height: 1.5, color: p.secondary),
            ),
          ),
        for (final item in items)
          PlanItemRow(
            item: item,
            planName: planNames?[item.planId],
            onDone: (d) => onDone(item, d),
            onTap: () => showPlanItemEditor(context, item: item, tests: tests),
          ),
        PlanTextButton(
          icon: AppIcons.plus,
          text: 'やることを足す',
          onTap: () =>
              showPlanItemEditor(context, tests: tests, planId: planId),
        ),
        if (nextDays.isNotEmpty) ...[
          const SizedBox(height: 8),
          const HairDivider(),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: Text('これから', style: heading())),
              SeeAllButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        AllPlansScreen(tests: tests, planId: planId),
                  ),
                ),
              ),
            ],
          ),
          for (final day in nextDays)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 96,
                    child: Text(
                      StudyPlan.shortLabel(day.key),
                      style: TextStyle(fontSize: 14, color: p.secondary),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      day.value
                          .map((i) => i.subject)
                          .where((s) => s.isNotEmpty)
                          .toSet()
                          .join('・'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: p.text,
                      ),
                    ),
                  ),
                  Text.rich(
                    TextSpan(
                      children: timeSpans(
                        StudyPlan.minutesLabel(
                          day.value.fold<int>(0, (s, i) => s + i.minutes),
                        ),
                        color: p.secondary,
                        numberSize: 14,
                        unitSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}
