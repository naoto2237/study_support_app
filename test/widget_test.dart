// ======================================================================
// 【テスト】アプリの小さな部品が、思ったとおりに動くかを確かめる
//
// 動かし方: flutter test
// ・Firebase を使う画面は、ここではテストしない（つながる先が必要なため）
// ・時間の表示、日付の形、何もないときの表示など、計算と見た目の部品だけを見る
// ======================================================================

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:study_support_app/screens/mypage/custom_profile_fields.dart';
import 'package:study_support_app/screens/mypage/profile_activity.dart';
import 'package:study_support_app/screens/record/my_record/study_record_row.dart';
import 'package:study_support_app/data/profile_options.dart';
import 'package:study_support_app/data/user_id.dart';
import 'package:study_support_app/services/qna_notifier.dart';
import 'package:study_support_app/theme/empty_message.dart';
import 'package:study_support_app/theme/option_picker.dart';

void main() {
  group('学習時間の表示（StudyRecordRow.formatStudyTime）', () {
    test('1分より短いときは、秒だけ', () {
      expect(StudyRecordRow.formatStudyTime(0), '0秒');
      expect(StudyRecordRow.formatStudyTime(45), '45秒');
    });

    test('1時間より短いときは、分と秒', () {
      expect(StudyRecordRow.formatStudyTime(60), '1分0秒');
      expect(StudyRecordRow.formatStudyTime(125), '2分5秒');
    });

    test('1時間以上のときは、時間と分（秒は出さない）', () {
      expect(StudyRecordRow.formatStudyTime(3600), '1時間0分');
      expect(StudyRecordRow.formatStudyTime(3 * 3600 + 25 * 60 + 9), '3時間25分');
    });
  });

  test('ユーザーIDは、英数字と_で3文字以上。@は自動でつく', () {
    expect(normalizeUserId('study_1'), '@study_1');
    expect(normalizeUserId('@study_1'), '@study_1');
    expect(userIdProblem('@study_1'), isNull);
    for (final bad in ['', '@', '@ab', '@たろう', '@@abc', 'a b c']) {
      expect(userIdProblem(bad), isNotNull, reason: bad);
    }
  });

  test('Q&Aの通知は、自分をのぞき、同じ人には1回だけ届く', () {
    expect(QnaNotifier.receivers(['a', 'a', '', 'me'], 'me'), {'a'});
    expect(QnaNotifier.receivers(['me'], 'me'), isEmpty);
  });

  group('日付（ProfileActivity）', () {
    test('日付は "2026-01-05" の形になる', () {
      expect(ProfileActivity.dateIdOf(DateTime(2026, 1, 5)), '2026-01-05');
      expect(
        ProfileActivity.dateIdOf(DateTime(2026, 11, 19, 23, 59)),
        '2026-11-19',
      );
    });

    test('今週の始まりは、月曜日の0時', () {
      // 2026-11-19 は木曜日
      expect(
        ProfileActivity.weekStartOf(DateTime(2026, 11, 19, 15, 30)),
        DateTime(2026, 11, 16),
      );
      // 月曜日なら、その日
      expect(
        ProfileActivity.weekStartOf(DateTime(2026, 11, 16, 0, 1)),
        DateTime(2026, 11, 16),
      );
      // 日曜日なら、前の月曜日
      expect(
        ProfileActivity.weekStartOf(DateTime(2026, 11, 22, 23)),
        DateTime(2026, 11, 16),
      );
    });

    test('今月の始まりは、1日の0時', () {
      expect(
        ProfileActivity.monthStartOf(DateTime(2026, 11, 19, 8)),
        DateTime(2026, 11, 1),
      );
    });
  });

  group('えらぶ項目（ProfileOptions）', () {
    test('一覧にあるものだけ、学年・目標としてあつかう', () {
      expect(ProfileOptions.isGrade('高校2年'), isTrue);
      expect(ProfileOptions.isGrade('高2'), isFalse); // 前の自由入力
      expect(ProfileOptions.isGoal('大学受験'), isTrue);
      expect(ProfileOptions.isGoal(null), isFalse);
    });

    test('ルームのタグを取り出す（前の「学習目標」だけのルームは、それをタグにする）', () {
      expect(
        ProfileOptions.roomTagsOf({
          'tags': ['数学', '集中'],
        }),
        ['数学', '集中'],
      );
      expect(ProfileOptions.roomTagsOf({'goal': '大学受験'}), ['大学受験']);
      expect(ProfileOptions.roomTagsOf({'title': 'タグなし'}), isEmpty);
    });

    test('教科に「その他」がなく、同じものが2回ない', () {
      expect(ProfileOptions.subjects, isNot(contains('その他')));
      expect(
        ProfileOptions.subjects.toSet().length,
        ProfileOptions.subjects.length,
      );
    });
  });

  group('1日分の行の、教科ごとの時間（StudyRecordRow）', () {
    test('記録から、教科ごとの時間を取り出す（0秒の教科は出さない）', () {
      expect(
        StudyRecordRow.subjectsOf({
          'studyTime': 5400,
          'subjects': {'数学': 4200, '英語': 1200, '国語': 0},
        }),
        {'数学': 4200, '英語': 1200},
      );
      expect(StudyRecordRow.subjectsOf({'studyTime': 60}), isEmpty);
    });

    test('教科をえらばずに計った分は「指定なし」になる', () {
      expect(
        StudyRecordRow.subjectsOf({
          'studyTime': 6000,
          'subjects': {'数学': 4200},
        }),
        {'数学': 4200, '指定なし': 1800},
      );
    });

    testWidgets('「指定なし」も、時間の多い順に並ぶ', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StudyRecordRow(
              dateId: '2026-11-18',
              seconds: 4000,
              maxSeconds: 4000,
              textColor: Colors.black,
              secondaryColor: Colors.grey,
              subjects: {'指定なし': 3000, '英語': 1000},
            ),
          ),
        ),
      );

      // 指定なし（50分）のほうが多いので、英語（16分）より前
      expect(
        tester.getTopLeft(find.text('指定なし 50分0秒')).dx,
        lessThan(tester.getTopLeft(find.text('英語 16分40秒')).dx),
      );
    });

    testWidgets('多い順に、教科と時間が出る', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StudyRecordRow(
              dateId: '2026-11-18',
              seconds: 5400,
              maxSeconds: 5400,
              textColor: Colors.black,
              secondaryColor: Colors.grey,
              subjects: {'英語': 1200, '数学': 4200},
            ),
          ),
        ),
      );

      expect(find.text('数学 1時間10分'), findsOneWidget);
      expect(find.text('英語 20分0秒'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('数学 1時間10分')).dx,
        lessThan(tester.getTopLeft(find.text('英語 20分0秒')).dx),
      );
    });
  });

  group('プロフィールの自由項目（CustomProfileField）', () {
    test('読むとき、空のものや形がちがうものはとばし、最大3こまで', () {
      final items = CustomProfileField.read([
        {'label': '趣味', 'value': '読書'},
        {'label': '', 'value': '中身だけ'},
        'こわれたデータ',
        for (int i = 0; i < 10; i++) {'label': '項目$i', 'value': '中身$i'},
      ]);

      expect(items.length, 3);
      expect(items.first.label, '趣味');
      expect(items.first.value, '読書');
      expect(CustomProfileField.read(null), isEmpty);
    });

    test('保存するとき、見出しか中身が空の行は入れない', () {
      final fields = [
        CustomProfileField(label: ' 好きな教科 ', value: '数学'),
        CustomProfileField(label: '空の中身', value: '  '),
      ];

      expect(CustomProfileField.toSave(fields), [
        {'label': '好きな教科', 'value': '数学'},
      ]);

      for (final f in fields) {
        f.dispose();
      }
    });
  });

  group('タグをえらぶ画面（showMultiOptionPicker）', () {
    testWidgets('カテゴリをえらぶと、そのカテゴリのタグだけが出る', (tester) async {
      List<String>? result;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await showMultiOptionPicker(
                    context,
                    title: 'ルームのタグ',
                    options: const ['数学', '英語', '英検'],
                    groups: const {
                      '教科': ['数学', '英語'],
                      '資格・検定': ['英検'],
                    },
                  );
                },
                child: const Text('開く'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('開く'));
      await tester.pumpAndSettle();

      // はじめは、いちばん前のカテゴリ（教科）だけ
      expect(find.text('#数学'), findsOneWidget);
      expect(find.text('#英検'), findsNothing);

      await tester.tap(find.text('#数学'));
      await tester.pump();

      // 資格・検定に切りかえる
      await tester.tap(find.text('資格・検定'));
      await tester.pump();
      expect(find.text('#数学'), findsNothing);
      expect(find.text('#英検'), findsOneWidget);

      await tester.tap(find.text('#英検'));
      await tester.pump();
      await tester.tap(find.text('決定'));
      await tester.pumpAndSettle();

      // ほかのカテゴリでえらんだものも、のこっている（一覧の順）
      expect(result, ['数学', '英検']);
    });
  });

  group('何もないときの表示（EmptyMessage）', () {
    testWidgets('文と説明が出る', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: EmptyMessage(
              icon: Icons.people_outline_rounded,
              text: 'まだ友達がいません',
              subText: '友達になると、ここに表示されます',
            ),
          ),
        ),
      );

      expect(find.text('まだ友達がいません'), findsOneWidget);
      expect(find.text('友達になると、ここに表示されます'), findsOneWidget);
      // Instagram と同じく、アイコンは出さない（2026-12-12）
      expect(find.byIcon(Icons.people_outline_rounded), findsNothing);
    });

    testWidgets('暗い画面でも、文が出る', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: Brightness.dark),
          home: const Scaffold(
            body: EmptyMessage(
              icon: Icons.chat_outlined,
              text: 'まだメッセージはありません',
            ),
          ),
        ),
      );

      expect(find.text('まだメッセージはありません'), findsOneWidget);
    });
  });
}
