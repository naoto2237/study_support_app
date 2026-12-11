// ======================================================================
// 【部品】ホーム画面の上の、空と街の景色
//
// 主なクラス: HomeCitySky
// 使う場所: home_screen.dart（上の帯のすぐ下。横長 1.91:1 の枠）
// ・細い線で描いた街（2026-12-11。前のぬりつぶしの青い街は ccaf160）
// ・今日の目標に近づくほど、街の窓がぬられていく（達成すると全部）。空も少し色づく
// ・昼（6〜17時）はうすい灰色の空に、アプリの青の窓。夜は紺色の空と月に、黄色っぽい白の窓
// ・暗い画面（ダークモード）では、昼も夜も暗い地にする（まぶしくしない）
// ======================================================================

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:study_support_app/theme/app_colors.dart';

class HomeCitySky extends StatelessWidget {
  // 目標の達成率（0〜1）
  final double progress;

  // 今の時刻（昼と夜を決める）
  final DateTime now;

  final Widget child;

  // 街の高さ（この分、child の下をあける）
  final double cityHeight;

  // 街の高さの、ふだんの値と、いちばん低くしたときの値
  static const double maxCityHeight = 168;
  static const double minCityHeight = 110;

  // 昼の景色になる時刻
  static const int morningHour = 6;

  // 夜の景色になる時刻（日の入りに合わせて、季節で変える）
  // ・11〜2月：17時　・3〜4月と9〜10月：18時　・5〜8月：19時
  static int nightHourOf(DateTime day) => switch (day.month) {
    11 || 12 || 1 || 2 => 17,
    3 || 4 || 9 || 10 => 18,
    _ => 19,
  };

  const HomeCitySky({
    super.key,
    required this.progress,
    required this.now,
    required this.child,
    this.cityHeight = maxCityHeight,
  });

  @override
  Widget build(BuildContext context) {
    final isNight = now.hour < morningHour || now.hour >= nightHourOf(now);

    // ともっている窓の数が変わったときだけ描きなおす
    final lit = (progress.clamp(0.0, 1.0) * _CityPainter.windowCount).floor();

    final isDark = Theme.of(context).brightness == Brightness.dark;

    // 新しくともる窓は、0.6秒かけて少しずつ明るくする（ぱっと切りかえない）
    return RepaintBoundary(
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: lit.toDouble()),
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeOut,
        child: Padding(
          padding: EdgeInsets.only(bottom: cityHeight),
          child: child,
        ),
        builder: (context, shown, child) => CustomPaint(
          painter: _CityPainter(
            lit: shown,
            isNight: isNight,
            isDark: isDark,
            cityHeight: cityHeight,
          ),
          child: child,
        ),
      ),
    );
  }
}

// 建物1つ（左の位置・幅は画面の幅に対する割合、高さは街の高さに対する割合）
enum _Roof { flat, step, slope, antenna, tank }

class _Building {
  final double x, w, h;
  final _Roof roof;
  final int cols, rows;

  const _Building(
    this.x,
    this.w,
    this.h, {
    this.roof = _Roof.flat,
    this.cols = 0,
    this.rows = 0,
  });
}

class _CityPainter extends CustomPainter {
  // ともっている窓の数（動いている途中は、はんぱな数。はんぱな分の窓は、うすく光る）
  final double lit;
  final bool isNight;

  // 暗い画面（ダークモード）か
  final bool isDark;

  final double cityHeight;

  // メインの色（変わったら描きなおす）
  final Color tone = AppColors.primary;

  _CityPainter({
    required this.lit,
    required this.isNight,
    required this.isDark,
    required this.cityHeight,
  });

  static const _far = [
    _Building(-0.02, 0.12, 0.62),
    _Building(0.10, 0.07, 0.86, roof: _Roof.antenna),
    _Building(0.19, 0.13, 0.70, roof: _Roof.step),
    _Building(0.36, 0.08, 0.96, roof: _Roof.slope),
    _Building(0.44, 0.11, 0.74),
    _Building(0.60, 0.09, 0.90, roof: _Roof.step),
    _Building(0.70, 0.12, 0.66),
    _Building(0.84, 0.08, 1.0, roof: _Roof.antenna),
    _Building(0.92, 0.12, 0.76),
  ];

  // 手前の建物。この窓に灯りがともる
  static const _near = [
    _Building(0, 0.13, 0.48, cols: 3, rows: 4),
    _Building(0.135, 0.12, 0.66, roof: _Roof.tank, cols: 2, rows: 6),
    _Building(0.265, 0.17, 0.50, roof: _Roof.slope, cols: 3, rows: 3),
    _Building(0.445, 0.13, 0.76, roof: _Roof.antenna, cols: 3, rows: 7),
    _Building(0.585, 0.17, 0.46, cols: 4, rows: 4),
    _Building(0.765, 0.12, 0.62, roof: _Roof.step, cols: 2, rows: 5),
    _Building(0.89, 0.11, 0.44, roof: _Roof.tank, cols: 2, rows: 4),
  ];

  // 3×4 + 2×6 + 3×3 + 3×7 + 4×4 + 2×5 + 2×4
  static const int windowCount = 88;

  Path _shape(_Building b, double w, double bottom, double cityH) {
    final l = b.x * w;
    final r = l + b.w * w;
    final t = bottom - b.h * cityH;
    final bw = r - l;
    final path = Path();

    switch (b.roof) {
      case _Roof.slope:
        path
          ..moveTo(l, bottom)
          ..lineTo(l, t + bw * 0.32)
          ..lineTo(r, t)
          ..lineTo(r, bottom)
          ..close();
      case _Roof.step:
        path
          ..moveTo(l, bottom)
          ..lineTo(l, t + 12)
          ..lineTo(l + bw * 0.28, t + 12)
          ..lineTo(l + bw * 0.28, t)
          ..lineTo(r, t)
          ..lineTo(r, bottom)
          ..close();
      case _Roof.antenna:
        // アンテナは1本の線
        path
          ..addRect(Rect.fromLTRB(l, t, r, bottom))
          ..moveTo(l + bw / 2, t)
          ..lineTo(l + bw / 2, t - 18);
      case _Roof.tank:
        path
          ..addRect(Rect.fromLTRB(l, t, r, bottom))
          ..addRect(Rect.fromLTRB(l + bw * 0.56, t - 9, l + bw * 0.86, t));
      case _Roof.flat:
        path.addRect(Rect.fromLTRB(l, t, r, bottom));
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cityH = cityHeight;

    canvas.clipRect(Offset.zero & size);

    // 達成率（窓の数から。空の色を少しずつ変えるのに使う）
    final rate = lit / windowCount;

    // ---------------- 色（昼・夜 × 明るい画面・暗い画面） ----------------
    final Color skyTop, skyEnd, farLine, nearFill, nearLine, winOff, orb;
    Color winOn;
    if (!isNight && !isDark) {
      skyTop = const Color(0xFFF6F8FA);
      skyEnd = const Color(0xFFE3EEF9);
      farLine = const Color(0xFFD5DCE3);
      nearFill = Colors.white;
      nearLine = const Color(0xFFA9B4BF);
      winOff = const Color(0xFFD5DCE3);
      winOn = tone;
      orb = const Color(0xFFC9D2DB);
    } else if (isNight && !isDark) {
      skyTop = const Color(0xFF141C28);
      skyEnd = const Color(0xFF22324A);
      farLine = const Color(0xFF2E3B4D);
      nearFill = const Color(0xFF1A2433);
      nearLine = const Color(0xFF4F617A);
      winOff = const Color(0xFF33435A);
      winOn = const Color(0xFFFFE3A3);
      orb = const Color(0xFFE6ECF3);
    } else if (!isNight) {
      skyTop = const Color(0xFF1A1D22);
      skyEnd = const Color(0xFF1E2A38);
      farLine = const Color(0xFF2E333B);
      nearFill = const Color(0xFF1A1D22);
      nearLine = const Color(0xFF4A525D);
      winOff = const Color(0xFF353B44);
      winOn = tone;
      orb = const Color(0xFF4A525D);
    } else {
      skyTop = const Color(0xFF0F131A);
      skyEnd = const Color(0xFF1A2534);
      farLine = const Color(0xFF232B37);
      nearFill = const Color(0xFF121821);
      nearLine = const Color(0xFF3B4757);
      winOff = const Color(0xFF2A3340);
      winOn = const Color(0xFFFFE3A3);
      orb = const Color(0xFFD5DCE5);
    }

    Paint line(Color color, double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeJoin = StrokeJoin.round
      ..color = color;

    // ---------------- 空（勉強するほど、下のほうが少しずつ色づく） ----------------
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [skyTop, Color.lerp(skyTop, skyEnd, rate)!],
        ).createShader(Offset.zero & size),
    );

    // 太陽と月の場所
    final center = Offset(w * 0.80, h * 0.24);

    if (isNight) {
      // 星
      const stars = [
        (0.08, 0.20),
        (0.30, 0.08),
        (0.47, 0.18),
        (0.62, 0.07),
        (0.93, 0.38),
        (0.04, 0.44),
        (0.56, 0.30),
      ];
      for (final (x, y) in stars) {
        canvas.drawCircle(
          Offset(w * x, h * y),
          1.1,
          Paint()..color = orb.withValues(alpha: 0.6),
        );
      }

      // 三日月（線だけ）
      canvas.drawPath(
        Path.combine(
          PathOperation.difference,
          Path()..addOval(Rect.fromCircle(center: center, radius: 16)),
          Path()..addOval(
            Rect.fromCircle(center: center + const Offset(-8, -5), radius: 14),
          ),
        ),
        line(orb, 1.4),
      );
    } else {
      // 太陽（中を空より明るくぬって、線でふちどる）
      // （明るい画面では、ただの白い丸に見えないよう、うすい青にする）
      canvas.drawCircle(
        center,
        13,
        Paint()
          ..color = isDark
              ? nearFill
              : Color.alphaBlend(tone.withValues(alpha: 0.12), Colors.white),
      );
      canvas.drawCircle(center, 13, line(orb, 1.4));
    }

    // ---------------- 遠くの街（うすい線だけ） ----------------
    for (final b in _far) {
      canvas.drawPath(_shape(b, w, h, cityH * 0.94), line(farLine, 1));
    }

    // ---------------- 手前の街と窓 ----------------
    // 明るい画面の昼は、青を少しおさえる（下の青い「開始」ボタンより目立たないように）
    if (!isNight && !isDark) winOn = winOn.withValues(alpha: 0.8);
    final onPaint = Paint()..color = winOn;
    final offPaint = line(winOff, 1);

    var index = 0;
    for (final b in _near) {
      final shape = _shape(b, w, h, cityH * 0.94);
      canvas.drawPath(shape, Paint()..color = nearFill);
      canvas.drawPath(shape, line(nearLine, 1.3));

      final l = b.x * w;
      final bw = b.w * w;
      final top =
          h -
          b.h * cityH * 0.94 +
          (b.roof == _Roof.slope ? bw * 0.32 + 8 : 14) +
          (b.roof == _Roof.step ? 6 : 0);
      final cell = bw / (b.cols + 0.6);
      final winW = cell * 0.52;
      final gap = (h - 4 - top) / b.rows;
      // 街を低くしたときも、上下の窓がくっつかないように
      final winH = math.min(8.0, gap * 0.72);

      for (var row = 0; row < b.rows; row++) {
        for (var col = 0; col < b.cols; col++) {
          // ばらばらの順にともるよう、番号をまぜる（37と88は同じ数で割れない）
          final order = (index * 37) % windowCount;
          index++;

          final window = RRect.fromRectAndRadius(
            Rect.fromLTWH(
              l + cell * (col + 0.3) + (cell - winW) / 2,
              top + gap * row,
              winW,
              winH,
            ),
            const Radius.circular(1.5),
          );
          // ともった窓はぬる。まだの窓は、線のわくだけ
          // ともる途中の窓は、わくの上に、うすくぬる
          final on = (lit - order).clamp(0.0, 1.0);
          if (on < 1) canvas.drawRRect(window.deflate(0.5), offPaint);
          if (on > 0) {
            canvas.drawRRect(
              window,
              on >= 1
                  ? onPaint
                  : (Paint()..color = winOn.withValues(alpha: on)),
            );
          }
        }
      }
    }

    // 地面の線
    canvas.drawLine(Offset(0, h - 0.5), Offset(w, h - 0.5), line(nearLine, 1));
  }

  @override
  bool shouldRepaint(_CityPainter old) =>
      old.lit != lit ||
      old.isNight != isNight ||
      old.isDark != isDark ||
      old.cityHeight != cityHeight ||
      old.tone != tone;
}
