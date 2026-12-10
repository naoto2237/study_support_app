// ======================================================================
// 【部品】今日の景色（街の灯り、または利用者がえらんだ写真のパズル）
//
// 主なクラス: HomeBackdrop
// 使う場所: home_screen.dart（いちばん上）
// ・今日の目標に近づくほど、灯りがともる・ピースが外れる
// ・child は景色の上にのせる白い文字など。child の下にも景色を見せる
// ======================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:study_support_app/main.dart' as app;
import 'package:study_support_app/screens/home/home_city_sky.dart';
import 'package:study_support_app/screens/home/wallpaper_puzzle.dart';
import 'package:study_support_app/services/home_wallpaper.dart';

class HomeBackdrop extends StatefulWidget {
  final Widget child;

  // 下に見せる景色の高さ
  final double cityHeight;

  const HomeBackdrop({
    super.key,
    required this.child,
    this.cityHeight = HomeCitySky.maxCityHeight,
  });

  @override
  State<HomeBackdrop> createState() => _HomeBackdropState();
}

class _HomeBackdropState extends State<HomeBackdrop>
    with WidgetsBindingObserver {
  // 次に景色が変わる時刻を待つタイマー
  Timer? _changeTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleChange();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _changeTimer?.cancel();
    super.dispose();
  }

  // アプリに戻ってきたときも、今の時刻の景色にする
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  void _refresh() {
    if (!mounted) return;
    setState(() {});
    _scheduleChange();
  }

  // 朝・夜・日付の変わり目（の少しあと）に、景色を描きなおす
  void _scheduleChange() {
    _changeTimer?.cancel();

    final now = DateTime.now();
    final next = [HomeCitySky.morningHour, HomeCitySky.nightHour, 24]
        .map((hour) => DateTime(now.year, now.month, now.day, hour))
        .firstWhere((time) => time.isAfter(now));

    _changeTimer = Timer(
      next.difference(now) + const Duration(seconds: 1),
      _refresh,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        app.dailyTargetHours,
        app.todayStudySeconds,
        HomeWallpaper.path,
      ]),
      // 景色が変わっても、child は作りなおさない
      child: widget.child,
      builder: (context, child) {
        final goal = app.dailyTargetHours.value * 3600;

        // 目標を決めていない日は、2時間で全部
        final progress = app.todayStudySeconds.value / (goal > 0 ? goal : 7200);
        final wallpaper = HomeWallpaper.path.value;
        final shadows = wallpaper == null
            ? const <Shadow>[]
            : WallpaperPuzzle.textShadows;

        // 壁紙を変えてもタイマーが作りなおされないように、
        // 後ろの景色だけを入れかえる
        return Stack(
          children: [
            Positioned.fill(
              child: wallpaper == null
                  ? HomeCitySky(
                      progress: progress,
                      cityHeight: widget.cityHeight,
                      // 右上のアイコンの下、「教科をえらぶ」の横
                      // （上の余白4・アイコン48・すき間10・教科の札の半分17）
                      orbY: MediaQuery.paddingOf(context).top + 79,
                      now: DateTime.now(),
                      child: const SizedBox.expand(),
                    )
                  : WallpaperPuzzle(
                      imagePath: wallpaper,
                      progress: progress,
                      today: DateTime.now(),
                    ),
            ),
            Padding(
              padding: EdgeInsets.only(bottom: widget.cityHeight),
              child: DefaultTextStyle.merge(
                style: TextStyle(shadows: shadows),
                child: IconTheme.merge(
                  data: IconThemeData(shadows: shadows),
                  child: child!,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
