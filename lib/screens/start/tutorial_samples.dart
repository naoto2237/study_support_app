// ======================================================================
// 【部品】使い方ガイドにのせる、画面の見本（小さいスマホの形）
//
// 主なクラス: TutorialSample
// 使う場所: tutorial_screen.dart
// ・本物の画面と同じ色・形で、見本のデータを出す（通信はしない。押しても動かない）
// ・下のバーは、その画面のタブだけ青くする（どのタブかがわかるように）
// ・本物の画面の見た目を大きく変えたら、ここも合わせる
// ======================================================================

import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:study_support_app/screens/home/home_city_sky.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/time_spans.dart';

class TutorialSample extends StatelessWidget {
  // 0:ホーム 1:学習計画 2:Link 3:学習記録 4:マイページ
  final int tab;

  const TutorialSample({super.key, required this.tab});

  // 見本の大きさ（これを、あいている場所に合わせて縮める）
  static const double _width = 360;
  static const double _height = 560;

  static const _tabs = [
    (AppIcons.house, AppIcons.houseFill, 'ホーム'),
    (AppIcons.calendarBlank, AppIcons.calendarBlankFill, '学習計画'),
    (AppIcons.usersThree, AppIcons.usersThreeFill, 'Link'),
    (AppIcons.chartBar, AppIcons.chartBarFill, '学習記録'),
    (AppIcons.user, AppIcons.userFill, 'マイページ'),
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
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(36),
                border: Border.all(
                  color: p.isDark ? Colors.white24 : AppColors.primaryTrack,
                  width: 4,
                ),
              ),
              decoration: BoxDecoration(
                color: p.card,
                borderRadius: BorderRadius.circular(36),
              ),
              child: Column(
                children: [
                  Expanded(
                    child: ClipRect(
                      child: OverflowBox(
                        alignment: Alignment.topCenter,
                        maxHeight: double.infinity,
                        child: _screen(p),
                      ),
                    ),
                  ),
                  _bar(p),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // 下のバー
  Widget _bar(AppPalette p) {
    return Container(
      height: 70,
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
      decoration: BoxDecoration(
        color: p.card,
        border: Border(top: BorderSide(color: p.border)),
      ),
      child: Row(
        children: [
          for (final (i, (icon, selectedIcon, label)) in _tabs.indexed)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AppIcon(
                    i == tab ? selectedIcon : icon,
                    size: 26,
                    color: i == tab
                        ? AppColors.navSelected
                        : AppColors.navUnselectedIcon,
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: i == tab ? FontWeight.bold : null,
                      color: i == tab
                          ? AppColors.navSelected
                          : AppColors.navUnselectedText,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _screen(AppPalette p) => switch (tab) {
    0 => _home(p),
    1 => _plan(p),
    2 => _link(p),
    3 => _record(p),
    _ => _mypage(p),
  };

  // 上に画面の名前がある画面
  Widget _page(
    AppPalette p,
    String title,
    List<IconData> icons,
    List<Widget> children,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: p.text,
                  ),
                ),
              ),
              for (final icon in icons)
                Padding(
                  padding: const EdgeInsets.only(left: 18),
                  child: AppIcon(icon, size: 25, color: p.text),
                ),
            ],
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  static const _white = TextStyle(
    color: Colors.white,
    fontSize: 13,
    fontWeight: FontWeight.w600,
  );

  Widget _time(String text, Color color, double size, double unit) => Text.rich(
    TextSpan(
      children: timeSpans(text, color: color, numberSize: size, unitSize: unit),
    ),
  );

  // 青いカード
  Widget _blueCard(List<Widget> children, {Color? color}) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: color ?? AppColors.primary,
      borderRadius: BorderRadius.circular(24),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  );

  // ---------------- ホーム ----------------
  Widget _home(AppPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 404,
          child: Stack(
            fit: StackFit.expand,
            children: [
              HomeCitySky(
                progress: 0.6,
                // いつ見ても、灯りのきれいな夜
                now: DateTime(2026, 1, 1, 20),
                child: const SizedBox.expand(),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Row(
                      children: [
                        Expanded(
                          child: Text(
                            '12月8日(火)',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        AppIcon(AppIcons.image, size: 25, color: Colors.white),
                        SizedBox(width: 18),
                        AppIcon(
                          AppIcons.chatCircle,
                          size: 25,
                          color: Colors.white,
                        ),
                        SizedBox(width: 18),
                        AppIcon(AppIcons.bell, size: 25, color: Colors.white),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: _skyChip(
                        AppIcons.bookOpen,
                        '教科をえらぶ',
                        end: AppIcons.caretDown,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.tint(const Color(0x66103A66)),
                          borderRadius: BorderRadius.circular(21),
                        ),
                        padding: const EdgeInsets.all(3),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _skyChip(
                              AppIcons.timer,
                              'ストップウォッチ',
                              selected: true,
                            ),
                            _skyChip(
                              AppIcons.hourglassMedium,
                              'タイマー',
                              flat: true,
                            ),
                          ],
                        ),
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '00:25:30',
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 66,
                          height: 1.15,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: 54,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(29),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                AppIcon(
                                  AppIcons.playFill,
                                  color: AppColors.primary,
                                  size: 28,
                                ),
                                SizedBox(width: 6),
                                Text(
                                  '開始',
                                  style: TextStyle(
                                    color: AppColors.primaryInk,
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        CircleAvatar(
                          radius: 27,
                          backgroundColor: AppColors.tint(
                            const Color(0x99103A66),
                          ),
                          child: AppIcon(
                            AppIcons.arrowClockwise,
                            color: Colors.white,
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
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '今日の学習時間',
                      style: TextStyle(fontSize: 13, color: p.secondary),
                    ),
                  ),
                  _time('1時間12分', p.text, 26, 13),
                ],
              ),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: 0.6,
                  minHeight: 8,
                  color: AppColors.primary,
                  backgroundColor: p.isDark
                      ? Colors.grey.shade800
                      : AppColors.primaryTrack,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // 空の上の小さな札
  Widget _skyChip(
    IconData icon,
    String text, {
    IconData? end,
    bool selected = false,
    bool flat = false,
  }) {
    final color = selected ? AppColors.primaryDeep : Colors.white;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: selected
            ? Colors.white
            : (flat
                  ? Colors.transparent
                  : AppColors.tint(const Color(0x66103A66))),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(icon, size: 16, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          if (end != null) AppIcon(end, size: 18, color: color),
        ],
      ),
    );
  }

  // ---------------- 学習計画 ----------------
  Widget _plan(AppPalette p) {
    Widget row(bool done, String subject, String title, String time) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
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
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: p.muted, width: 1.6),
                    ),
                  ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '$subject　$title',
                style: TextStyle(
                  fontSize: 14.5,
                  color: done ? p.muted : p.text,
                  decoration: done ? TextDecoration.lineThrough : null,
                  decorationColor: p.muted,
                ),
              ),
            ),
            Text(time, style: TextStyle(fontSize: 13, color: p.secondary)),
          ],
        ),
      );
    }

    return _page(
      p,
      '学習計画',
      const [AppIcons.chatCircle, AppIcons.bell],
      [
        _blueCard([
          Row(
            children: [
              AppIcon(AppIcons.flag, size: 19, color: Colors.white),
              const SizedBox(width: 6),
              const Text('期末テスト・12月22日（火）', style: _white),
            ],
          ),
          const Text(
            'あと12日',
            style: TextStyle(
              color: Colors.white,
              fontSize: 30,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: 0.4,
              minHeight: 8,
              color: Colors.white,
              backgroundColor: AppColors.primaryStrongDeep,
            ),
          ),
        ], color: AppColors.primaryStrong),
        const SizedBox(height: 18),
        Text(
          '今日のやること',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: p.text,
          ),
        ),
        const SizedBox(height: 4),
        row(true, '数学', '問題集 p.24〜30', '40分'),
        row(false, '英語', '単語 301〜400', '30分'),
        row(false, '理科', 'ワーク 3章', '30分'),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(
            color: p.primarySoft,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              AppIcon(AppIcons.sparkle, size: 24, color: AppColors.primaryInk),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'AIに計画を立てなおしてもらう',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryInk,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------- Link ----------------
  Widget _link(AppPalette p) {
    Widget tile(IconData icon, Color color, String title, String sub) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: p.primarySoft,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppIcon(icon, size: 30, color: color),
              const SizedBox(height: 10),
              Text(
                title,
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: p.text,
                ),
              ),
              Text(sub, style: TextStyle(fontSize: 12.5, color: p.secondary)),
            ],
          ),
        ),
      );
    }

    return _page(
      p,
      'Link',
      const [AppIcons.chatCircle, AppIcons.bell],
      [
        _blueCard([
          const Text(
            '一緒に学ぶ\n仲間を見つけよう',
            style: TextStyle(
              color: Colors.white,
              fontSize: 24,
              height: 1.35,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
            ),
            child: Row(
              children: [
                AppIcon(AppIcons.userFocus, color: AppColors.primary, size: 22),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'ユーザー検索',
                    style: TextStyle(
                      color: AppColors.primaryDeep,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                AppIcon(
                  AppIcons.arrowRight,
                  color: AppColors.primary,
                  size: 20,
                ),
              ],
            ),
          ),
        ]),
        const SizedBox(height: 14),
        Row(
          children: [
            tile(AppIcons.question, AppColors.orange, 'Q&A', '疑問を解決する'),
            const SizedBox(width: 14),
            tile(AppIcons.usersThree, AppColors.green, 'ルーム', '仲間と交流する'),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          '新しい質問',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: p.text,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: p.field,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Text(
            '英単語を覚えるコツは？',
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.bold,
              color: p.text,
            ),
          ),
        ),
      ],
    );
  }

  // ---------------- 学習記録 ----------------
  Widget _record(AppPalette p) {
    const bars = [
      ('月', 0.45),
      ('火', 0.7),
      ('水', 0.3),
      ('木', 0.85),
      ('金', 0.6),
      ('土', 1.0),
      ('日', 0.5),
    ];

    Widget item(String label, String value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: _white),
          _time(value, Colors.white, 20, 12),
        ],
      ),
    );

    return _page(
      p,
      '学習記録',
      const [AppIcons.chatCircle, AppIcons.bell],
      [
        _switch(
          const ['自分の記録', '他の人と比較'],
          p.primarySoft,
          AppColors.primaryStrong,
          Colors.white,
          p.primaryText,
        ),
        const SizedBox(height: 12),
        _blueCard(color: AppColors.primaryStrong, [
          _switch(
            const ['週', '月', '年'],
            AppColors.primaryStrongDeep,
            Colors.white,
            AppColors.primaryStrongDeep,
            Colors.white,
          ),
          const SizedBox(height: 10),
          const Text('今週の学習時間', style: _white),
          _time('12時間40分', Colors.white, 38, 17),
          const SizedBox(height: 4),
          Row(
            children: [
              item('1日の平均', '1時間48分'),
              const SizedBox(width: 10),
              item('目標達成', '4日'),
            ],
          ),
        ]),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final (day, value) in bars)
              Column(
                children: [
                  Container(
                    width: 26,
                    height: 110,
                    alignment: Alignment.bottomCenter,
                    decoration: BoxDecoration(
                      color: p.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: FractionallySizedBox(
                      heightFactor: value,
                      widthFactor: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: [
                              AppColors.primaryDeep,
                              AppColors.primaryLight,
                            ],
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(day, style: TextStyle(fontSize: 13, color: p.secondary)),
                ],
              ),
          ],
        ),
      ],
    );
  }

  // 横にならんだ切りかえ（いちばん左をえらんでいる）
  Widget _switch(
    List<String> names,
    Color base,
    Color on,
    Color onText,
    Color offText,
  ) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: base,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          for (final (i, name) in names.indexed)
            Expanded(
              child: Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(vertical: 5),
                decoration: BoxDecoration(
                  color: i == 0 ? on : Colors.transparent,
                  borderRadius: BorderRadius.circular(17),
                ),
                child: Text(
                  name,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: i == 0 ? onText : offText,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ---------------- マイページ ----------------
  Widget _mypage(AppPalette p) {
    Widget stat(String count, String label) => Expanded(
      child: Column(
        children: [
          Text(
            count,
            style: GoogleFonts.outfit(
              color: Colors.white,
              fontSize: 24,
              height: 1.2,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(label, style: _white),
        ],
      ),
    );

    Widget row(IconData icon, Color color, String title, String value) {
      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Row(
          children: [
            SizedBox(width: 28, child: AppIcon(icon, size: 24, color: color)),
            const SizedBox(width: 14),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontSize: 12.5, color: p.muted)),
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
          ],
        ),
      );
    }

    return _page(
      p,
      'マイページ',
      const [AppIcons.gearSix],
      [
        _blueCard([
          Row(
            children: [
              CircleAvatar(
                radius: 36,
                backgroundColor: Colors.white,
                child: CircleAvatar(
                  radius: 33,
                  backgroundColor: AppColors.primarySoft,
                  child: NoPhotoMark(diameter: 66),
                ),
              ),
              SizedBox(width: 16),
              Expanded(
                child: Text(
                  'あなたの名前',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.primaryDeep,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [stat('8', '友達'), stat('24', '応援'), stat('15', '目標達成')],
            ),
          ),
        ]),
        const SizedBox(height: 14),
        Row(
          children: [
            for (final (i, text) in const ['プロフィール分析', 'プロフィール編集'].indexed)
              Expanded(
                child: Container(
                  margin: EdgeInsets.only(left: i == 0 ? 0 : 10),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: p.primarySoft,
                    borderRadius: BorderRadius.circular(23),
                  ),
                  child: Text(
                    text,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: p.primaryText,
                    ),
                  ),
                ),
              ),
          ],
        ),
        row(AppIcons.graduationCap, AppColors.primary, '学年・職種', '高校2年生'),
        row(AppIcons.flag, AppColors.red, '学習目標', '大学受験'),
      ],
    );
  }
}
