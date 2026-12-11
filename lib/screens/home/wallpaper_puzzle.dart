// ======================================================================
// 【部品】ホームの壁紙（パズル）
//
// 主なクラス: WallpaperPuzzle
// 使う場所: home_screen.dart（景色の場所。横長 1.91:1 の枠）
// ・はじめは白黒の写真。勉強した分だけ、色のついたピースが1つずつはまって、写真に色がついていく
//   （達成すると、写真がぜんぶ色つきになる。台にはピースの形を出さない）
// ・はまる順番は、日ごとに変わる
// ======================================================================

import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/home_tone.dart';

class WallpaperPuzzle extends StatelessWidget {
  // 横長の枠（1.91:1）に合わせて、ピースがほぼ正方形になる数（2026-12-11。前は縦長用の 5×7）
  static const int cols = 7;
  static const int rows = 4;
  static const int pieceCount = cols * rows;

  final String imagePath;

  // 目標の達成率（0〜1）
  final double progress;

  // 今日（ピースのはまる順番を決める）
  final DateTime today;

  const WallpaperPuzzle({
    super.key,
    required this.imagePath,
    required this.progress,
    required this.today,
  });

  // はまっているピースの数
  static int placedCount(double progress) =>
      (progress.clamp(0.0, 1.0) * pieceCount).floor();

  // その日の、ピースのはまる順番（同じ日なら、いつも同じ）
  static List<int> orderOf(DateTime day) =>
      List.generate(pieceCount, (i) => i)
        ..shuffle(Random(day.year * 10000 + day.month * 100 + day.day));

  @override
  Widget build(BuildContext context) {
    final image = FileImage(File(imagePath));
    final order = orderOf(today);

    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;

          return TweenAnimationBuilder<double>(
            tween: Tween(end: placedCount(progress).toDouble()),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (_, placed, _) {
              return Stack(
                fit: StackFit.expand,
                children: [
                  // 台（ピースの形は出さない）
                  DecoratedBox(
                    decoration: BoxDecoration(
                      // うすい灰色（白い画面の中で、濃い青の板が目立たないように）
                      color: HomeTone.fill(context),
                    ),
                  ),

                  // 同じ写真を白黒で出しておく（ピースがはまると、そこだけ色がつく）
                  // 2026-12-12：「見えてくる」より「色がついていく」に見えるよう、白黒の写真をはっきり出す
                  Opacity(
                    opacity: 0.75,
                    child: ColorFiltered(
                      colorFilter: const ColorFilter.matrix([
                        0.2126,
                        0.7152,
                        0.0722,
                        0,
                        0,
                        0.2126,
                        0.7152,
                        0.0722,
                        0,
                        0,
                        0.2126,
                        0.7152,
                        0.0722,
                        0,
                        0,
                        0,
                        0,
                        0,
                        1,
                        0,
                      ]),
                      child: _photo(image),
                    ),
                  ),

                  // はまり終わったピース。1つの形にまとめて、写真を1回だけ切り抜く
                  // （1つずつ切り抜くと、ふちのすき間から台が線のように見える）
                  if (placed >= pieceCount)
                    _photo(image)
                  else if (placed >= 1)
                    ClipPath(
                      clipper: _PlacedClipper(
                        order.take(placed.floor()).toList(),
                      ),
                      child: _photo(image),
                    ),

                  // はまる途中のピース（少し大きく・うすく、上から落ちてくる）
                  for (
                    var i = placed.floor();
                    i < order.length && i < placed;
                    i++
                  )
                    _buildPiece(
                      image,
                      order[i],
                      size,
                      (placed - i).clamp(0, 1),
                    ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _photo(ImageProvider image) {
    return Image(
      image: image,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => ColoredBox(color: AppColors.primaryDeep),
    );
  }

  // 写真のピース1つ。t：はまりぐあい（0：これから、1：はまった）
  Widget _buildPiece(ImageProvider image, int index, Size size, double t) {
    final w = size.width / cols;
    final h = size.height / rows;
    final center = Offset((index % cols + 0.5) * w, (index ~/ cols + 0.5) * h);

    Widget piece = ClipPath(
      clipper: _PlacedClipper([index]),
      child: _photo(image),
    );

    final left = 1 - t;
    piece = Transform.translate(
      offset: Offset(0, -h * 0.35 * left),
      child: Transform.scale(
        scale: 1 + 0.25 * left,
        origin: center - size.center(Offset.zero),
        child: piece,
      ),
    );

    return Opacity(opacity: t.clamp(0.0, 1.0), child: piece);
  }
}

// えらんだピースを、1つの形にまとめて切り抜く
class _PlacedClipper extends CustomClipper<Path> {
  final List<int> pieces;

  const _PlacedClipper(this.pieces);

  @override
  Path getClip(Size size) {
    var path = Path();
    for (final index in pieces) {
      path = Path.combine(
        PathOperation.union,
        path,
        _PieceShape.of(index, size),
      );
    }
    return path;
  }

  @override
  bool shouldReclip(_PlacedClipper old) =>
      old.pieces.join(',') != pieces.join(',');
}

// ピースの形（となりのピースと、でっぱり・へこみがかみ合う）
class _PieceShape {
  _PieceShape._();

  // でっぱりのある辺の形（長さ1の線の上の点。縦は辺の外向きがマイナス）
  static const _knob = [
    Offset(0.25, 0),
    Offset(0.44, 0.04),
    Offset(0.40, -0.04),
    Offset(0.35, -0.14),
    Offset(0.36, -0.22),
    Offset(0.50, -0.22),
    Offset(0.64, -0.22),
    Offset(0.65, -0.14),
    Offset(0.60, -0.04),
    Offset(0.56, 0.04),
    Offset(0.75, 0),
    Offset(1, 0),
  ];

  // a から b までの辺をつなげる。となりのピースと同じ線になるよう、
  // でっぱりの向き（side）は a→b を左から右・上から下に見たときの向き
  static void _edge(
    Path path,
    Offset a,
    Offset b,
    int side,
    double depth,
    bool back,
  ) {
    if (side == 0) {
      final end = back ? a : b;
      path.lineTo(end.dx, end.dy);
      return;
    }

    final along = b - a;
    final normal = Offset(-along.dy, along.dx) / along.distance;
    var pts = [
      a,
      for (final k in _knob) a + along * k.dx + normal * (k.dy * depth * side),
    ];
    if (back) pts = pts.reversed.toList();

    for (var i = 1; i < pts.length; i += 3) {
      path.cubicTo(
        pts[i].dx,
        pts[i].dy,
        pts[i + 1].dx,
        pts[i + 1].dy,
        pts[i + 2].dx,
        pts[i + 2].dy,
      );
    }
  }

  static Path of(int index, Size size) {
    final col = index % WallpaperPuzzle.cols;
    final row = index ~/ WallpaperPuzzle.cols;
    final w = size.width / WallpaperPuzzle.cols;
    final h = size.height / WallpaperPuzzle.rows;

    const cols = WallpaperPuzzle.cols;
    const rows = WallpaperPuzzle.rows;
    final depth = min(w, h);

    // 横の線・縦の線の、でっぱりの向き（画面のふちはまっすぐ）
    int hSide(int c, int line) =>
        line == 0 || line == rows ? 0 : ((c * 3 + line * 5) % 4 < 2 ? 1 : -1);
    int vSide(int line, int r) =>
        line == 0 || line == cols ? 0 : ((line * 5 + r * 3) % 4 < 2 ? 1 : -1);

    final tl = Offset(col * w, row * h);
    final tr = Offset((col + 1) * w, row * h);
    final bl = Offset(col * w, (row + 1) * h);
    final br = Offset((col + 1) * w, (row + 1) * h);

    final path = Path()..moveTo(tl.dx, tl.dy);
    _edge(path, tl, tr, hSide(col, row), depth, false);
    _edge(path, tr, br, vSide(col + 1, row), depth, false);
    _edge(path, bl, br, hSide(col, row + 1), depth, true);
    _edge(path, tl, bl, vSide(col, row), depth, true);
    return path..close();
  }
}
