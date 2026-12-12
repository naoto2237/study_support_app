// ======================================================================
// 【部品】使い方ガイドにのせる、画面の見本（小さいスマホの形）
//
// 主なクラス: TutorialSample
// 使う場所: tutorial_screen.dart
// ・本物の画面と同じ色・形で、見本のデータを出す（通信はしない。押しても動かない）
// ・2026-12-12：今の Instagram 寄りの画面に合わせて描きなおした
//   （白い面・細い線の区切り・灰色のボタン。前の青いカードの見本はやめた）
// ・下のバーは本物と同じく、アイコンだけ。その画面のタブだけ、ぬりつぶしのアイコン
// ・本物の画面の見た目を大きく変えたら、ここも合わせる
// ======================================================================

import 'package:flutter/material.dart';
import 'package:study_support_app/screens/home/home_city_sky.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/theme/story_ring.dart';
import 'package:study_support_app/theme/time_spans.dart';

class TutorialSample extends StatelessWidget {
  // 0:ホーム 1:学習計画 2:Link 3:学習記録 4:マイページ
  final int tab;

  const TutorialSample({super.key, required this.tab});

  // 見本の大きさ（これを、あいている場所に合わせて縮める）
  static const double _width = 360;
  static const double _height = 560;

  // 画面の左右の余白（本物と同じ17）
  static const double _side = 17;

  static const _tabs = [
    (AppIcons.house, AppIcons.houseFill),
    (AppIcons.calendarBlank, AppIcons.calendarBlankFill),
    (AppIcons.usersThree, AppIcons.usersThreeFill),
    (AppIcons.chartBar, AppIcons.chartBarFill),
    (AppIcons.user, AppIcons.userFill),
  ];

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    // 見本なので、読み上げず、押せず、文字の大きさの設定でも変わらない
    return ExcludeSemantics(
      child: IgnorePointer(
        child: MediaQuery.withNoTextScaling(
          child: FittedBox(
            child: Container(
              width: _width,
              height: _height,
              clipBehavior: Clip.antiAlias,
              // スマホのふち（細い灰色の線）
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(36),
                border: Border.all(color: HomeTone.ringOff(context), width: 3),
              ),
              decoration: BoxDecoration(
                color: HomeTone.bg(context),
                borderRadius: BorderRadius.circular(36),
              ),
              child: Column(
                children: [
                  Expanded(
                    child: ClipRect(
                      child: OverflowBox(
                        alignment: Alignment.topCenter,
                        maxHeight: double.infinity,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 14),
                          child: _screen(context, p),
                        ),
                      ),
                    ),
                  ),
                  _bar(context, p),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // 下のバー（本物と同じ：アイコンだけ・黒・上にうすい影）
  Widget _bar(BuildContext context, AppPalette p) {
    return Container(
      height: 54,
      padding: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        color: HomeTone.bg(context),
        boxShadow: [
          BoxShadow(
            color: p.isDark ? const Color(0x66000000) : const Color(0x12000000),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          for (final (i, (icon, selectedIcon)) in _tabs.indexed)
            Expanded(
              child: Center(
                child: AppIcon(
                  i == tab ? selectedIcon : icon,
                  size: 27,
                  color: p.text,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _screen(BuildContext context, AppPalette p) => switch (tab) {
    0 => _home(context, p),
    1 => _plan(context, p),
    2 => _link(context, p),
    3 => _record(context, p),
    _ => _mypage(context, p),
  };

  // ---------------- 共通の部品 ----------------

  // 上の帯（左に画面の名前、右に線のアイコン）
  Widget _top(AppPalette p, String title, List<IconData> icons) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(_side, 4, _side, 14),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.bold,
                color: p.text,
              ),
            ),
          ),
          for (final icon in icons)
            Padding(
              padding: const EdgeInsets.only(left: 20),
              child: AppIcon(icon, size: 25, color: p.text),
            ),
        ],
      ),
    );
  }

  // 見出し（16・太字）
  Widget _heading(AppPalette p, String text, {String? more}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(_side, 0, _side, 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: p.text,
              ),
            ),
          ),
          if (more != null) ...[
            Text(
              more,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: AppColors.primaryInk,
              ),
            ),
            AppIcon(AppIcons.caretRight, size: 14, color: AppColors.primaryInk),
          ],
        ],
      ),
    );
  }

  // まとまりの間の、太い灰色の帯
  Widget _band(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 14),
    child: Container(height: 8, color: HomeTone.fill(context)),
  );

  // 細い区切り線
  // （indent: 0 のときは、左右とも画面のはしまで）
  Widget _line(BuildContext context, {double indent = _side}) => Container(
    margin: EdgeInsets.only(left: indent, right: indent == 0 ? 0 : _side),
    height: 0.5,
    color: HomeTone.line(context),
  );

  // 数字と、下の小さな名前（マイページ・計画の数字の形）
  Widget _stat(AppPalette p, String value, String label, {double size = 18}) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _time(value, p.text, size, 12),
          Text(label, style: TextStyle(fontSize: 13, color: p.secondary)),
        ],
      ),
    );
  }

  Widget _time(String text, Color color, double size, double unit) => Text.rich(
    TextSpan(
      children: timeSpans(text, color: color, numberSize: size, unitSize: unit),
    ),
  );

  // ボタン（filled：青。ちがうときは灰色の面に黒い字）
  Widget _button(
    BuildContext context,
    AppPalette p,
    String text, {
    IconData? icon,
    bool filled = false,
    double height = 36,
  }) {
    final fg = filled ? Colors.white : p.text;
    return Container(
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: filled ? AppColors.primary : HomeTone.fill(context),
        borderRadius: BorderRadius.circular(height >= 44 ? 10 : 8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            AppIcon(icon, size: 18, color: fg),
            const SizedBox(width: 6),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------- ホーム ----------------
  Widget _home(BuildContext context, AppPalette p) {
    Widget subject(IconData icon, Color color, String name, bool active) {
      return Padding(
        padding: const EdgeInsets.only(right: 14),
        child: Column(
          children: [
            StoryRing(
              size: 56,
              active: active,
              child: ColoredBox(
                color: HomeTone.fill(context),
                child: Center(child: AppIcon(icon, size: 24, color: color)),
              ),
            ),
            const SizedBox(height: 4),
            Text(name, style: TextStyle(fontSize: 12, color: p.text)),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _top(p, '12月8日(火)', const [
          AppIcons.image,
          AppIcons.chatCircle,
          AppIcons.bell,
        ]),
        // 景色（横いっぱい・横長 1.91:1。上には字を重ねない）
        SizedBox(
          height: _width / 1.91,
          child: HomeCitySky(
            progress: 0.6,
            // いつ見ても、灯りのきれいな夜
            now: DateTime(2026, 1, 1, 20),
            child: const SizedBox.expand(),
          ),
        ),
        const SizedBox(height: 12),
        // 教科の丸
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _side),
          child: Row(
            children: [
              subject(AppIcons.calculator, AppColors.primary, '数学', true),
              subject(AppIcons.translate, AppColors.primary, '英語', false),
              subject(AppIcons.bookOpen, AppColors.primary, '国語', false),
            ],
          ),
        ),
        const SizedBox(height: 4),
        // ストップウォッチ／タイマーの切りかえ（えらんだ方の下に黒い線）
        Row(
          children: [
            for (final (i, (icon, name)) in const [
              (AppIcons.timer, 'ストップウォッチ'),
              (AppIcons.hourglassMedium, 'タイマー'),
            ].indexed)
              Expanded(
                child: Container(
                  height: 40,
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: i == 0
                          ? BorderSide(color: p.text, width: 1.5)
                          : BorderSide(
                              color: HomeTone.line(context),
                              width: 0.5,
                            ),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AppIcon(icon, size: 17, color: i == 0 ? p.text : p.muted),
                      const SizedBox(width: 5),
                      Text(
                        name,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: i == 0 ? p.text : p.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        Center(
          child: Text(
            '00:25:30',
            style: TextStyle(
              fontFamily: 'Roboto',
              fontFeatures: const [FontFeature.tabularFigures()],
              color: p.text,
              fontSize: 60,
              // 本物のホームのタイマーと同じ細字
              fontWeight: FontWeight.w300,
              height: 1.3,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _side),
          child: Row(
            children: [
              Expanded(
                child: _button(
                  context,
                  p,
                  '開始',
                  icon: AppIcons.play,
                  filled: true,
                  height: 44,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _button(
                  context,
                  p,
                  'リセット',
                  icon: AppIcons.arrowClockwise,
                  height: 44,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------- 学習計画 ----------------
  Widget _plan(BuildContext context, AppPalette p) {
    Widget row(bool done, String subject, String title, String time) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: _side, vertical: 7),
        child: Row(
          children: [
            done
                ? AppIcon(
                    AppIcons.checkCircleFill,
                    size: 22,
                    color: AppColors.green,
                  )
                : Container(
                    width: 20,
                    height: 20,
                    margin: const EdgeInsets.all(1),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: HomeTone.ringOff(context),
                        width: 1.5,
                      ),
                    ),
                  ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '$subject　$title',
                style: TextStyle(
                  fontSize: 14,
                  color: done ? p.muted : p.text,
                  decoration: done ? TextDecoration.lineThrough : null,
                  decorationColor: p.muted,
                ),
              ),
            ),
            _time(time, p.secondary, 14, 12),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _top(p, '学習計画', const [AppIcons.chatCircle, AppIcons.bell]),
        // 試験（赤い旗と名前・日にち）
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _side),
          child: Row(
            children: [
              AppIcon(AppIcons.flag, size: 22, color: AppColors.red),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '期末テスト',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: p.text,
                    ),
                  ),
                  Text(
                    '12月22日（火）',
                    style: TextStyle(fontSize: 14, color: p.secondary),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // 数字3つ
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _side),
          child: Row(
            children: [
              _stat(p, 'あと12日', '試験まで', size: 20),
              _stat(p, '40%', 'できた分', size: 20),
              _stat(p, '1時間40分', '今日のやること', size: 20),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _side),
          child: _button(context, p, '試験を編集'),
        ),
        const SizedBox(height: 16),
        _line(context, indent: 0),
        const SizedBox(height: 14),
        _heading(p, '今日のやること'),
        row(true, '数学', '問題集 p.24〜30', '40分'),
        row(false, '英語', '単語 301〜400', '30分'),
        row(false, '理科', 'ワーク 3章', '30分'),
        const SizedBox(height: 10),
        _line(context, indent: 0),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _side),
          child: _button(
            context,
            p,
            'AIで立てなおす',
            icon: AppIcons.sparkle,
            height: 44,
          ),
        ),
      ],
    );
  }

  // ---------------- Link ----------------
  Widget _link(BuildContext context, AppPalette p) {
    // 入り口（白い面に細い線のふち）
    Widget door(IconData icon, Color color, String title, String sub) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: HomeTone.bg(context),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: HomeTone.line(context)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AppIcon(icon, size: 28, color: color),
                  const Spacer(),
                  AppIcon(AppIcons.caretRight, size: 16, color: p.muted),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: p.text,
                ),
              ),
              Text(sub, style: TextStyle(fontSize: 13, color: p.secondary)),
            ],
          ),
        ),
      );
    }

    // おすすめのユーザーのカード（丸い写真・名前・わけ・灰色の「見る」）
    Widget userCard(String name, String reason) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
          decoration: BoxDecoration(
            color: HomeTone.bg(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: HomeTone.line(context)),
          ),
          child: Column(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: HomeTone.fill(context),
                child: NoPhotoMark(diameter: 40),
              ),
              const SizedBox(height: 6),
              Text(
                name,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: p.text,
                ),
              ),
              Text(reason, style: TextStyle(fontSize: 10, color: p.secondary)),
              const SizedBox(height: 6),
              Container(
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: HomeTone.fill(context),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '見る',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: p.text,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    Widget question(String title, String name, String count, bool open) {
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: _side),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: HomeTone.line(context), width: 0.5),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '5分前',
                    style: TextStyle(fontSize: 12, color: p.muted),
                  ),
                ),
                if (open)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: HomeTone.fill(context),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '回答募集中',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: p.isDark
                            ? AppColors.orange
                            : const Color(0xFFA2500E),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: p.text,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    name,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: p.secondary,
                    ),
                  ),
                ),
                AppIcon(AppIcons.chatCircle, size: 16, color: p.muted),
                const SizedBox(width: 4),
                Text(count, style: TextStyle(fontSize: 13, color: p.secondary)),
              ],
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _top(p, 'Link', const [AppIcons.chatCircle, AppIcons.bell]),
        // 検索欄（両はしが丸い灰色の面）
        Container(
          margin: const EdgeInsets.symmetric(horizontal: _side),
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: HomeTone.fill(context),
            borderRadius: BorderRadius.circular(30),
          ),
          child: Row(
            children: [
              AppIcon(AppIcons.magnifyingGlass, size: 19, color: p.text),
              const SizedBox(width: 8),
              Text(
                '名前やユーザーIDで探す',
                style: TextStyle(fontSize: 14, color: p.muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _side),
          child: Row(
            children: [
              door(AppIcons.usersThree, AppColors.green, 'ルーム', '仲間と同じ場所で'),
              const SizedBox(width: 10),
              door(AppIcons.question, AppColors.orange, 'Q&A', '疑問を解決する'),
            ],
          ),
        ),
        // おすすめのユーザー（横に並ぶ小さなカード）
        const SizedBox(height: 14),
        _heading(p, 'おすすめのユーザー', more: 'すべて見る'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _side),
          child: Row(
            children: [
              userCard('ゆうき', '同じ目標'),
              const SizedBox(width: 8),
              userCard('さくら', '同じ学年'),
              const SizedBox(width: 8),
              userCard('はると', '同じ目標'),
            ],
          ),
        ),
        _band(context),
        _heading(p, '新しい質問', more: 'すべて見る'),
        question('英単語を覚えるコツは？', 'ゆうき', '3', false),
      ],
    );
  }

  // ---------------- 学習記録 ----------------
  Widget _record(BuildContext context, AppPalette p) {
    const bars = [
      ('月', 0.45),
      ('火', 0.7),
      ('水', 0.3),
      ('木', 0.85),
      ('金', 0.6),
      ('土', 1.0),
      ('日', 0.0),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _top(p, '学習記録', const [AppIcons.chatCircle, AppIcons.bell]),
        // 「自分の記録」「他の人と比較」のタブ（えらんだ方の下に黒い線）
        Row(
          children: [
            for (final (i, name) in const ['自分の記録', '他の人と比較'].indexed)
              Expanded(
                child: Container(
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: i == 0
                          ? BorderSide(color: p.text, width: 1.5)
                          : BorderSide(
                              color: HomeTone.line(context),
                              width: 0.5,
                            ),
                    ),
                  ),
                  child: Text(
                    name,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: i == 0 ? p.text : p.muted,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _side),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('今週の合計', style: TextStyle(fontSize: 14, color: p.secondary)),
              _time('12時間40分', p.text, 40, 18),
            ],
          ),
        ),
        _band(context),
        _heading(p, '毎日の時間'),
        const SizedBox(height: 8),
        // 棒グラフ（今日だけ濃い青）
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _side + 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (i, (day, value)) in bars.indexed)
                Column(
                  children: [
                    Container(
                      width: 24,
                      height: 24 + 96 * value,
                      decoration: BoxDecoration(
                        // 今日だけ濃い青、ほかはうすい青（本物と同じ）
                        color: i == 5
                            ? AppColors.primary
                            : AppColors.primary.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      day,
                      style: TextStyle(fontSize: 12, color: p.secondary),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------- マイページ ----------------
  Widget _mypage(BuildContext context, AppPalette p) {
    Widget row(IconData icon, Color color, String title, String value) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(_side, 8, _side, 8),
        child: Row(
          children: [
            SizedBox(width: 28, child: AppIcon(icon, size: 24, color: color)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontSize: 13, color: p.secondary),
                  ),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: p.text,
                    ),
                  ),
                ],
              ),
            ),
            AppIcon(AppIcons.caretRight, size: 20, color: p.muted),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _top(p, 'マイページ', const [AppIcons.gearSix]),
        // 左に写真、右に名前・ID・数字（本物と同じ形）
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _side),
          child: Row(
            children: [
              Container(
                width: 76,
                height: 76,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: HomeTone.fill(context),
                ),
                child: const NoPhotoMark(diameter: 76),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'あなたの名前',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: p.text,
                      ),
                    ),
                    Text(
                      '@your_id',
                      style: TextStyle(fontSize: 11, color: p.secondary),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        for (final (n, label) in [
                          ('8', '友達'),
                          ('24', '応援'),
                          ('15', '目標達成'),
                        ])
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  n,
                                  style: TextStyle(
                                    fontFamily: 'Roboto',
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: p.text,
                                  ),
                                ),
                                Text(
                                  label,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: p.secondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _side),
          child: Row(
            children: [
              Expanded(child: _button(context, p, 'プロフィール分析')),
              const SizedBox(width: 8),
              Expanded(child: _button(context, p, 'プロフィール編集')),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _line(context, indent: 0),
        const SizedBox(height: 14),
        _heading(p, 'プロフィール'),
        row(AppIcons.graduationCap, AppColors.primary, '学年・職種', '高校2年生'),
        row(AppIcons.flag, AppColors.red, '学習目標', '大学受験'),
      ],
    );
  }
}
