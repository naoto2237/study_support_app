// ======================================================================
// 【データ】えらぶ項目の一覧（学年・職種／学習目標／教科）
//
// 主なクラス: ProfileOptions
// 使う場所: 登録（onboarding_screen.dart）／プロフィール編集（profile_edit_screen.dart）
//           タイマーの教科（subject_picker.dart）
//           絞り込み（ユーザー検索・ルームを探す・比較の相手選び）
//
// ・自由入力ではなく、この一覧からえらんでもらう（絞り込みで、同じ言葉どうしを比べられるように）
// ・保存するのは、ここの文字そのもの（例：users/{uid}.grade = "高校2年"）
// ・一覧を変えるときは、前に保存された文字と合わなくなるので、消さずに足すようにする
// ======================================================================

import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';

class ProfileOptions {
  ProfileOptions._();

  // 学年・職種（1つえらぶ）
  static const List<String> grades = [
    '中学1年',
    '中学2年',
    '中学3年',
    '高校1年',
    '高校2年',
    '高校3年',
    '大学1年',
    '大学2年',
    '大学3年',
    '大学4年',
    '大学院',
    '専門学校',
    '社会人',
    'その他',
  ];

  // 学習目標の種類（1つえらぶ）
  static const List<String> goals = [
    '定期テスト',
    '高校受験',
    '大学受験',
    '資格試験',
    '語学',
    'プログラミング',
    '趣味・教養',
    'その他',
  ];

  // 教科（タイマーで、今から勉強するものを1つえらぶ／学習計画のやることの教科）
  // 「その他」は置かない（2026-12-11 に決定）。タイマーでえらばなければ「指定なし」
  static const List<String> subjects = [
    '国語',
    '数学',
    '英語',
    '理科',
    '社会',
    '情報',
    'プログラミング',
    '資格',
  ];

  // ルームのタグ（いくつかえらぶ。ルームを探すときの絞り込みに使う）
  // カテゴリごとに分けて、えらぶ画面では見出しをつけてならべる
  static const int maxRoomTags = 5;
  static const Map<String, List<String>> roomTagCategories = {
    // 大きな分け方（国語・理科・社会）と、くわしい科目の両方をおく
    '教科': [
      '国語',
      '現代文',
      '古文',
      '漢文',
      '数学',
      '英語',
      '理科',
      '物理',
      '化学',
      '生物',
      '地学',
      '社会',
      '日本史',
      '世界史',
      '地理',
      '公民',
      '情報',
      'プログラミング',
      '語学',
    ],
    'テスト・受験': ['定期テスト', '高校受験', '大学受験'],
    // よく知られているもの。どれにも当てはまらないときは「資格試験」（いちばん後ろ）
    '資格・検定': [
      '英検',
      'TOEIC',
      'TOEFL',
      '漢検',
      '数検',
      '簿記',
      'FP',
      '宅建',
      'ITパスポート',
      '基本情報技術者',
      'MOS',
      '秘書検定',
      '公務員試験',
      '資格試験',
    ],
    // 短い言葉で、ほかのアプリでもよく見る言い方にそろえる
    '雰囲気': ['集中', 'わいわい', 'ゆるく', '質問歓迎', '教え合い', '朝活', '夜活'],
  };

  // すべてのタグ（カテゴリの順）
  static final List<String> roomTags = [
    for (final tags in roomTagCategories.values) ...tags,
  ];

  // ルームの保存された値から、タグを取り出す
  // （前の「学習目標」だけのルームは、その目標をタグとしてあつかう）
  static List<String> roomTagsOf(Map<String, dynamic>? data) {
    final raw = data?['tags'];
    if (raw is List) {
      return [
        for (final t in raw) t.toString(),
      ].where((t) => t.isNotEmpty).toList();
    }
    final goal = (data?['goal'] ?? '').toString();
    return goal.isEmpty ? const [] : [goal];
  }

  // 教科ごとのアイコンと色（記録の画面などで使う）
  // 色は青がメイン。ほかの色は、アイコンだけに使う
  static IconData subjectIcon(String subject) {
    switch (subject) {
      case '国語':
        return AppIcons.bookOpen;
      case '数学':
        return AppIcons.calculator;
      case '英語':
        return AppIcons.translate;
      case '理科':
        return AppIcons.flask;
      case '社会':
        return AppIcons.globe;
      case '情報':
        return AppIcons.desktop;
      case 'プログラミング':
        return AppIcons.code;
      case '資格':
        return AppIcons.medal;
      default:
        return AppIcons.dotsThree;
    }
  }

  // 保存されている値が、一覧の中にあるか（前の自由入力の人は、ない）
  static bool isGrade(String? value) => grades.contains(value);
  static bool isGoal(String? value) => goals.contains(value);
}
