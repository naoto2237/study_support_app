// ======================================================================
// 【テスト】学習計画のしくみ（lib/services/study_plan.dart）
// ・日にちの形、AI の答えから計画を読みとる、AI に送る文
// 動かし方: flutter test
// ======================================================================

import 'package:flutter_test/flutter_test.dart';
import 'package:study_support_app/services/study_plan.dart';

void main() {
  final now = DateTime(2026, 12, 10, 18);

  test('日にちの形と、のこりの日数', () {
    expect(StudyPlan.dayKey(DateTime(2026, 1, 5)), '2026-01-05');
    expect(StudyPlan.parseDay('2026-02-30'), isNull);
    expect(StudyPlan.shortLabel('2026-12-11'), '12/11（金）');
    expect(StudyPlan.longLabel('2026-12-22'), '12月22日（火）');
    expect(StudyPlan.daysUntil('2026-12-22', now: now), 12);
    expect(StudyPlan.daysUntil('2026-12-10', now: now), 0);
    expect(StudyPlan.minutesLabel(100), '1時間40分');
    expect(StudyPlan.minutesLabel(120), '2時間');
    expect(StudyPlan.minutesLabel(40), '40分');
  });

  test('AI の答えから、計画の行だけを読みとる', () {
    const answer = '''
月・水は30分にしました。
計画|2026-12-11|数学|問題集 p.24〜30|40
・計画｜2026/12/12｜英語｜単語 301〜400｜３０
計画|2026-12-09|国語|昨日の分|30
計画|2026-12-13|体育|ストレッチ|20
計画|2026-12-14|理科|ワーク|9999
がんばろう！''';

    final plan = StudyPlan.parseAiPlan(answer, now: now);

    expect(plan.map((p) => p.date), [
      '2026-12-11',
      '2026-12-12',
      '2026-12-13',
      '2026-12-14',
    ]);
    expect(plan[0].subject, '数学');
    expect(plan[0].title, '問題集 p.24〜30');
    expect(plan[0].minutes, 40);
    // 全角の数字と記号も読める
    expect(plan[1].minutes, 30);
    // 一覧にない教科は、教科なし（空）
    expect(plan[2].subject, '');
    // 長すぎる時間は、上限まで
    expect(plan[3].minutes, StudyPlan.maxMinutes);

    // 画面に出す文からは、計画の行を外す
    expect(StudyPlan.aiMessageText(answer), '月・水は30分にしました。\nがんばろう！');
  });

  test('試験の日より後の行は、とばす', () {
    const answer = '計画|2026-12-22|数学|まとめ|30\n計画|2026-12-23|数学|あと|30';
    final plan = StudyPlan.parseAiPlan(answer, now: now, until: '2026-12-22');
    expect(plan.map((p) => p.date), ['2026-12-22']);
  });

  test('計画の行がない答えは、計画なし', () {
    expect(StudyPlan.parseAiPlan('今日はゆっくり休みましょう。', now: now), isEmpty);
  });

  test('AI に送る文に、試験と今の計画をつける', () {
    final text = StudyPlan.aiRequest(
      userText: '部活のある日は30分まで',
      test: const PlanTest(
        name: '期末テスト',
        date: '2026-12-22',
        startDate: '2026-12-01',
      ),
      items: const [
        PlanItem(date: '2026-12-10', subject: '数学', title: '問題集', minutes: 40),
        PlanItem(
          date: '2026-12-10',
          subject: '英語',
          title: '単語',
          minutes: 30,
          done: true,
        ),
      ],
      now: now,
    );

    expect(text, startsWith('部活のある日は30分まで'));
    expect(text, contains('期末テスト・2026-12-22（あと12日）'));
    expect(text, contains('2026-12-10 数学 問題集 40分'));
    // 終わったものは送らない
    expect(text, isNot(contains('単語')));
    expect(text, contains('計画|日にち|教科|やること|分'));
    expect(text, contains('試験の日（2026-12-22）まで'));
  });

  test('ほかの試験のやることは、日ごとの合計だけを AI に知らせる', () {
    final text = StudyPlan.aiRequest(
      userText: '計画を作って',
      test: const PlanTest(
        id: 'a',
        name: '英検',
        date: '2026-12-22',
        startDate: '2026-12-10',
      ),
      items: const [],
      otherItems: const [
        PlanItem(
          planId: 'b',
          date: '2026-12-12',
          subject: '数学',
          title: 'ワーク',
          minutes: 30,
        ),
        PlanItem(
          planId: 'b',
          date: '2026-12-12',
          subject: '理科',
          title: 'まとめ',
          minutes: 20,
        ),
      ],
      now: now,
    );
    expect(text, contains('計画を作る試験：英検・2026-12-22'));
    expect(text, contains('2026-12-12 50分'));
    // ほかの試験のやることの中身は送らない
    expect(text, isNot(contains('ワーク')));
  });

  test('どの試験のやることかを保存する（なければ保存しない）', () {
    const item = PlanItem(
      planId: 'a',
      date: '2026-12-12',
      subject: '数学',
      title: 'ワーク',
      minutes: 30,
    );
    expect(item.toMap()['planId'], 'a');
    const none = PlanItem(
      date: '2026-12-12',
      subject: '数学',
      title: 'ワーク',
      minutes: 30,
    );
    expect(none.toMap().containsKey('planId'), isFalse);
  });
}
