// ======================================================================
// 【部品】今日の景色（街の灯り、または利用者がえらんだ写真のパズル）
//
// 主なクラス: HomeBackdrop
// 使う場所: home_screen.dart（いちばん上）
// ・今日の目標に近づくほど、灯りがともる・写真に色がつく
// ======================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:study_support_app/main.dart' as app;
import 'package:study_support_app/screens/home/home_city_sky.dart';
import 'package:study_support_app/screens/home/wallpaper_puzzle.dart';
import 'package:study_support_app/services/home_wallpaper.dart';

class HomeBackdrop extends StatefulWidget {
  // 街の高さ
  final double cityHeight;

  const HomeBackdrop({super.key, this.cityHeight = HomeCitySky.maxCityHeight});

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
    final next = [HomeCitySky.morningHour, HomeCitySky.nightHourOf(now), 24]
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
      builder: (context, _) {
        final goal = app.dailyTargetHours.value * 3600;

        // 目標を決めていない日は、2時間で全部
        final progress = app.todayStudySeconds.value / (goal > 0 ? goal : 7200);
        final wallpaper = HomeWallpaper.path.value;
        return SizedBox.expand(
          child: wallpaper == null
              ? HomeCitySky(
                  progress: progress,
                  cityHeight: widget.cityHeight,
                  now: DateTime.now(),
                  child: const SizedBox.expand(),
                )
              : WallpaperPuzzle(
                  imagePath: wallpaper,
                  progress: progress,
                  today: DateTime.now(),
                ),
        );
      },
    );
  }
}
