// ======================================================================
// 【画面】はじめての人向けのアプリの使い方（チュートリアル）
//
// 主なクラス: TutorialScreen
// 開き方: 初回登録画面（onboarding_screen.dart）で「保存してはじめる」を押したあと
//         設定画面（settings_screen.dart）の「使い方ガイド」
// ・設定から開いたときは、最後まで見るか「閉じる」で、設定画面へ戻る
// ・横にめくって、画面の見本（tutorial_samples.dart）を見せながら、
//   下のタブ（ホーム／学習計画／Link／学習記録／マイページ）を順に紹介する
// ・「スキップ」か最後の「はじめる」で、メイン画面へ進む
// ======================================================================

import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/main.dart';
import 'package:study_support_app/screens/start/tutorial_samples.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_palette.dart';

class TutorialScreen extends StatefulWidget {
  // 設定画面から開いたとき true（終わったらメイン画面へ進まず、もとの画面へ戻る）
  final bool fromSettings;

  const TutorialScreen({super.key, this.fromSettings = false});

  @override
  State<TutorialScreen> createState() => _TutorialScreenState();
}

// 1ページ分の中身
class _TutorialPage {
  final String tabName;
  final String title;
  final List<String> points;

  const _TutorialPage({
    required this.tabName,
    required this.title,
    required this.points,
  });
}

const _pages = [
  _TutorialPage(
    tabName: "ようこそ",
    title: "勉強を、記録して、\nみんなと続けよう",
    points: ["勉強時間をはかって自動で記録", "AIと計画づくり、友達との比較も", "下のタブで5つの画面を切りかえ"],
  ),
  _TutorialPage(
    tabName: "ホーム",
    title: "タイマーで勉強時間をはかる",
    points: ["「開始」で勉強時間をはかる", "目標時間は曜日ごとに決められる", "勉強するほど、街に灯りがともる"],
  ),
  _TutorialPage(
    tabName: "学習計画",
    title: "試験までの計画を立てる",
    points: ["試験の日を決めて、毎日のやることを管理", "AIに計画を作ってもらえる"],
  ),
  _TutorialPage(
    tabName: "Link",
    title: "ほかの人とつながる",
    points: ["名前やユーザーIDで人を探せる", "Q&Aで質問、ルームで交流", "友達とはチャットもできる"],
  ),
  _TutorialPage(
    tabName: "学習記録",
    title: "がんばりをグラフで見る",
    points: ["週・月・年ごとにグラフで見られる", "全体の平均や友達と比べられる"],
  ),
  _TutorialPage(
    tabName: "マイページ",
    title: "自分のプロフィールと友達",
    points: ["名前やアイコンを変えられる", "見た人や応援の数がわかる", "ダークモードは右上の設定から"],
  ),
];

class _TutorialScreenState extends State<TutorialScreen> {
  final _pageController = PageController();
  int _currentPage = 0;

  bool get _isLastPage => _currentPage == _pages.length - 1;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  // 終わったとき：はじめての人はメイン画面へ進む（この画面には戻れないように置きかえる）
  // 設定から開いたときは、設定画面へ戻る
  void _finish() {
    if (widget.fromSettings) {
      Navigator.of(context).pop();
      return;
    }

    // それまでの画面は、すべて閉じてからホームへ（上の帯に「←」が出ないように）
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const MainNavigationScreen()),
      (_) => false,
    );
  }

  void _next() {
    if (_isLastPage) {
      _finish();
      return;
    }

    _pageController.nextPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return Scaffold(
      backgroundColor: p.card,
      body: SafeArea(
        child: Column(
          children: [
            // 右上の「スキップ」（最後のページでは出さない）
            SizedBox(
              height: 52,
              child: Align(
                alignment: Alignment.centerRight,
                child: _isLastPage
                    ? null
                    : TextButton(
                        onPressed: _finish,
                        style: TextButton.styleFrom(
                          foregroundColor: p.secondary,
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                        ),
                        child: Text(
                          widget.fromSettings ? "閉じる" : "スキップ",
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
              ),
            ),

            // めくるページ
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _pages.length,
                onPageChanged: (index) {
                  setState(() {
                    _currentPage = index;
                  });
                },
                itemBuilder: (context, index) =>
                    _buildPage(_pages[index], index),
              ),
            ),

            // 今どのページかを表す点
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_pages.length, (index) {
                final isCurrent = index == _currentPage;

                return AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: isCurrent ? 22 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: isCurrent
                        ? AppColors.primary
                        : (p.isDark ? Colors.white24 : AppColors.primaryTrack),
                    borderRadius: BorderRadius.circular(4),
                  ),
                );
              }),
            ),

            // 「次へ」／「はじめる」
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _next,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(26),
                    ),
                  ),
                  child: Text(
                    _isLastPage ? (widget.fromSettings ? "閉じる" : "はじめる") : "次へ",
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 1ページ目のアイコンの大きさ（見本の高さに収める）
  double _iconSize(int index) => _sampleHeight(index) < 130 ? 80 : 130;

  // 見本の高さ（小さい画面や、文字を大きくしている人は、説明が見えるように小さく）
  double _sampleHeight(int index) {
    final height = MediaQuery.sizeOf(context).height;
    final bigText = MediaQuery.textScalerOf(context).scale(10) > 12;
    final small = height < 680 || bigText;

    // 小さい画面で文字も大きいときは、説明が下の点にかくれないよう、もっと小さく
    final tiny = height < 680 && bigText;

    if (index == 0) return tiny ? 96 : (small ? 140 : height * 0.28);
    if (tiny) return height * 0.2;
    return small ? height * 0.29 : (height * 0.42).clamp(200, 400);
  }

  // ============================================================
  // 1ページ分
  // ============================================================

  Widget _buildPage(_TutorialPage page, int index) {
    final p = context.pal;

    // 下のはしを少しぼかして、続きがあることがわかるようにする
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const [Colors.white, Colors.white, Colors.transparent],
        stops: [0, 1 - 28 / bounds.height.clamp(56, double.infinity), 1],
      ).createShader(bounds),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(17, 4, 17, 28),
        child: Column(
          children: [
            // 最初はアプリのアイコン、そのあとは、その画面の見本
            SizedBox(
              height: _sampleHeight(index),
              child: index == 0
                  ? Center(
                      // 明るい画面でも背景にとけこまないように、青い影をつける
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(
                            _iconSize(index) * 0.28,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.25),
                              blurRadius: _iconSize(index) * 0.2,
                              offset: Offset(0, _iconSize(index) * 0.06),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(
                            _iconSize(index) * 0.28,
                          ),
                          child: Image.asset(
                            'assets/images/app_icon4.png',
                            width: _iconSize(index),
                            height: _iconSize(index),
                          ),
                        ),
                      ),
                    )
                  : TutorialSample(tab: index - 1),
            ),

            const SizedBox(height: 18),

            // タブの名前（最初のページ以外は「何番目のタブか」も出す）
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: p.primarySoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                index == 0 ? page.tabName : "下のタブ「${page.tabName}」",
                style: TextStyle(
                  color: p.primaryText,
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),

            const SizedBox(height: 14),

            // 文字を大きくしていても、変なところで改行しないように、
            // 1行ずつのまま、入りきらない分だけ小さくする
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                page.title,
                textAlign: TextAlign.center,
                softWrap: false,
                style: TextStyle(
                  color: p.text,
                  fontSize: index == 0 ? 23 : 20,
                  fontWeight: FontWeight.bold,
                  height: 1.4,
                ),
              ),
            ),

            const SizedBox(height: 16),

            // できること（うすい面に並べる）
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
              decoration: BoxDecoration(
                color: p.field,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < page.points.length; i++) ...[
                    if (i > 0) const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: EdgeInsets.only(top: 1),
                          child: AppIcon(
                            AppIcons.checkCircleFill,
                            color: AppColors.primary,
                            size: 19,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            page.points[i],
                            style: TextStyle(
                              color: p.text,
                              fontSize: 14,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
