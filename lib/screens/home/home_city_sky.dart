// ======================================================================
// 【部品】ホーム画面の上の、空と街の景色
//
// 主なクラス: HomeCitySky
// 使う場所: home_screen.dart（日付とタイマーの後ろ）
// ・今日の目標に近づくほど、街の窓に灯りがともる（達成すると全部つく）
// ・昼（6〜17時）は明るい空、夜は濃い青の空と月。どちらもアプリの青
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

  // 太陽と月の中心の高さ（上から）。なければ景色の高さの2割
  // （右上のアイコンと重ならないように、ホームでは「教科をえらぶ」の横にする）
  final double? orbY;

  // 街の高さの、ふだんの値と、いちばん低くしたときの値
  static const double maxCityHeight = 168;
  static const double minCityHeight = 110;

  // 昼の景色になる時刻と、夜の景色になる時刻
  static const int morningHour = 6;
  static const int nightHour = 17;

  const HomeCitySky({
    super.key,
    required this.progress,
    required this.now,
    required this.child,
    this.cityHeight = maxCityHeight,
    this.orbY,
  });

  @override
  Widget build(BuildContext context) {
    final isNight = now.hour < morningHour || now.hour >= nightHour;

    // ともっている窓の数が変わったときだけ描きなおす
    final lit = (progress.clamp(0.0, 1.0) * _CityPainter.windowCount).floor();

    return RepaintBoundary(
      child: CustomPaint(
        painter: _CityPainter(
          lit: lit,
          isNight: isNight,
          cityHeight: cityHeight,
          orbY: orbY,
        ),
        child: Padding(
          padding: EdgeInsets.only(bottom: cityHeight),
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
  final int lit;
  final bool isNight;

  final double cityHeight;
  final double? orbY;

  // メインの色（変わったら描きなおす）
  final Color tone = AppColors.primary;

  _CityPainter({
    required this.lit,
    required this.isNight,
    required this.cityHeight,
    this.orbY,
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
          ..lineTo(r, bottom);
      case _Roof.step:
        path
          ..moveTo(l, bottom)
          ..lineTo(l, t + 12)
          ..lineTo(l + bw * 0.28, t + 12)
          ..lineTo(l + bw * 0.28, t)
          ..lineTo(r, t)
          ..lineTo(r, bottom);
      case _Roof.antenna:
        path
          ..addRect(Rect.fromLTRB(l, t, r, bottom))
          ..addRect(Rect.fromLTRB(l + bw / 2 - 1, t - 18, l + bw / 2 + 1, t));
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

    // ---------------- 空 ----------------
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isNight
              ? [
                  AppColors.tint(Color(0xFF0E3158)),
                  AppColors.tint(Color(0xFF1F6FB8)),
                  AppColors.tint(const Color(0xFF4A9DE3)),
                ]
              : [
                  AppColors.primaryDeep,
                  AppColors.primary,
                  AppColors.tint(const Color(0xFF9CCDF4)),
                ],
          stops: const [0, 0.58, 1],
        ).createShader(Offset.zero & size),
    );

    final white = Paint()..color = Colors.white;

    // 太陽と月の場所
    final orb = Offset(w * 0.80, orbY ?? h * 0.2);

    if (isNight) {
      // 星
      const stars = [
        (0.08, 0.20, 1.2),
        (0.30, 0.07, 1.0),
        (0.47, 0.19, 1.4),
        (0.62, 0.06, 1.0),
        (0.93, 0.36, 1.2),
        (0.55, 0.30, 0.9),
        (0.04, 0.44, 1.0),
        (0.97, 0.56, 1.0),
        (0.38, 0.25, 0.9),
      ];
      for (final (x, y, r) in stars) {
        canvas.drawCircle(
          Offset(w * x, h * y),
          r,
          Paint()..color = Colors.white.withValues(alpha: 0.7),
        );
      }

      // 三日月（右上のアイコンと、タイマーの間）
      final c = orb;
      canvas.drawPath(
        Path.combine(
          PathOperation.difference,
          Path()..addOval(Rect.fromCircle(center: c, radius: 21)),
          Path()..addOval(
            Rect.fromCircle(center: c + const Offset(-10, -6), radius: 18.5),
          ),
        ),
        Paint()..color = AppColors.tint(const Color(0xFFEAF3FC)),
      );
    } else {
      // 太陽
      canvas.drawCircle(
        orb,
        22,
        Paint()..color = Colors.white.withValues(alpha: 0.9),
      );
    }

    // ---------------- 遠くの街 ----------------
    final far = Paint()
      ..color = isNight
          ? AppColors.tint(const Color(0xFF2E7CC2))
          : AppColors.tint(const Color(0xFF7DB9EC));
    for (final b in _far) {
      canvas.drawPath(_shape(b, w, h, cityH * 0.94), far);
    }

    // ---------------- 手前の街と窓 ----------------
    final near = Paint()
      ..color = isNight
          ? AppColors.tint(const Color(0xFF123D6B))
          : AppColors.tint(const Color(0xFF2069AD));
    final off = Paint()
      ..color = isNight
          ? AppColors.tint(const Color(0xFF285A8E))
          : AppColors.tint(const Color(0xFF4388C8));

    var index = 0;
    for (final b in _near) {
      canvas.drawPath(_shape(b, w, h, cityH * 0.94), near);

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

          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(
                l + cell * (col + 0.3) + (cell - winW) / 2,
                top + gap * row,
                winW,
                winH,
              ),
              const Radius.circular(1.5),
            ),
            order < lit ? white : off,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_CityPainter old) =>
      old.lit != lit ||
      old.isNight != isNight ||
      old.cityHeight != cityHeight ||
      old.orbY != orbY ||
      old.tone != tone;
}
