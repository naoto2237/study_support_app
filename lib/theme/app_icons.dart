// ======================================================================
// 【アイコン】アプリで使うアイコン（Phosphor Icons）
//
// 主なクラス: AppIcons / AppIcon
// ・Instagram のような、細めの線のアイコン（2026-12-10 に決定）
//   上の帯と下のメニューは黒（2026-12-12、Instagram に合わせた）。ほかは色をつけてよい
//   アイコンの後ろに、色つきの丸は置かない
// ・名前の後ろが Fill のものは塗り（下のタブで選んでいるとき、チェックなど）
// ・フォントは assets/fonts の Phosphor-Regular.ttf（線）と Phosphor-Fill.ttf（塗り）。
//   使うアイコンを足すときは、https://phosphoricons.com で名前をさがし、
//   フォントの中の番号（codepoint）を書く（線と塗りで同じ番号）
// ・Phosphor Icons は MIT ライセンス（assets/fonts/Phosphor-LICENSE.txt）
// ======================================================================

import 'package:flutter/material.dart';
import 'package:study_support_app/theme/app_colors.dart';

class AppIcons {
  AppIcons._();

  static const arrowBendUpLeft = IconData(
    0xe024,
    fontFamily: 'PhosphorRegular',
  );
  static const arrowClockwise = IconData(0xe036, fontFamily: 'PhosphorRegular');
  static const arrowLeft = IconData(0xe058, fontFamily: 'PhosphorRegular');
  static const arrowRight = IconData(0xe06c, fontFamily: 'PhosphorRegular');
  static const arrowUp = IconData(0xe08e, fontFamily: 'PhosphorRegular');
  static const bell = IconData(0xe0ce, fontFamily: 'PhosphorRegular');
  static const bookOpen = IconData(0xe0e6, fontFamily: 'PhosphorRegular');
  static const buildings = IconData(0xe102, fontFamily: 'PhosphorRegular');
  static const calculator = IconData(0xe538, fontFamily: 'PhosphorRegular');
  static const calendarBlank = IconData(0xe10a, fontFamily: 'PhosphorRegular');
  static const calendarBlankFill = IconData(0xe10a, fontFamily: 'PhosphorFill');
  static const camera = IconData(0xe10e, fontFamily: 'PhosphorRegular');
  static const caretDown = IconData(0xe136, fontFamily: 'PhosphorRegular');
  static const caretLeft = IconData(0xe138, fontFamily: 'PhosphorRegular');
  static const caretRight = IconData(0xe13a, fontFamily: 'PhosphorRegular');
  static const chartBar = IconData(0xe150, fontFamily: 'PhosphorRegular');
  static const chartBarFill = IconData(0xe150, fontFamily: 'PhosphorFill');
  static const chatCircle = IconData(0xe168, fontFamily: 'PhosphorRegular');
  static const chatCircleSlash = IconData(
    0xe16a,
    fontFamily: 'PhosphorRegular',
  );
  // 丸い吹き出しが2つ（ルームのチャット。角ばった形はやめた。2026-12-11 に決定）
  static const chatsCircle = IconData(0xe17e, fontFamily: 'PhosphorRegular');
  static const check = IconData(0xe182, fontFamily: 'PhosphorRegular');
  static const checkCircle = IconData(0xe184, fontFamily: 'PhosphorRegular');
  static const checkCircleFill = IconData(0xe184, fontFamily: 'PhosphorFill');
  static const circleFill = IconData(0xe18a, fontFamily: 'PhosphorFill');
  static const clock = IconData(0xe19a, fontFamily: 'PhosphorRegular');
  static const clockCounterClockwise = IconData(
    0xe1a0,
    fontFamily: 'PhosphorRegular',
  );
  static const cloudSlash = IconData(0xe1b6, fontFamily: 'PhosphorRegular');
  static const code = IconData(0xe1bc, fontFamily: 'PhosphorRegular');
  static const desktop = IconData(0xe560, fontFamily: 'PhosphorRegular');
  static const dotsThree = IconData(0xe1fe, fontFamily: 'PhosphorRegular');
  static const dotsThreeVertical = IconData(
    0xe208,
    fontFamily: 'PhosphorRegular',
  );
  static const eye = IconData(0xe220, fontFamily: 'PhosphorRegular');
  // リングつきのメモ帳（共有ノート。2026-12-11 に決定）
  static const notepad = IconData(0xe63e, fontFamily: 'PhosphorRegular');
  static const flag = IconData(0xe244, fontFamily: 'PhosphorRegular');
  static const flagFill = IconData(0xe244, fontFamily: 'PhosphorFill');
  static const flask = IconData(0xe79e, fontFamily: 'PhosphorRegular');
  static const gearSix = IconData(0xe272, fontFamily: 'PhosphorRegular');
  static const globe = IconData(0xe288, fontFamily: 'PhosphorRegular');
  static const graduationCap = IconData(0xe62c, fontFamily: 'PhosphorRegular');
  static const heart = IconData(0xe2a8, fontFamily: 'PhosphorRegular');
  static const heartFill = IconData(0xe2a8, fontFamily: 'PhosphorFill');
  static const hourglass = IconData(0xe2b2, fontFamily: 'PhosphorRegular');
  static const hourglassMedium = IconData(
    0xe2b8,
    fontFamily: 'PhosphorRegular',
  );
  static const house = IconData(0xe2c2, fontFamily: 'PhosphorRegular');
  static const houseFill = IconData(0xe2c2, fontFamily: 'PhosphorFill');
  static const image = IconData(0xe2ca, fontFamily: 'PhosphorRegular');
  static const images = IconData(0xe836, fontFamily: 'PhosphorRegular');
  static const imageSquare = IconData(0xe2cc, fontFamily: 'PhosphorRegular');
  static const info = IconData(0xe2ce, fontFamily: 'PhosphorRegular');
  static const link = IconData(0xe2e2, fontFamily: 'PhosphorRegular');
  static const lock = IconData(0xe2fa, fontFamily: 'PhosphorRegular');
  static const lockOpen = IconData(0xe306, fontFamily: 'PhosphorRegular');
  static const magnifyingGlass = IconData(
    0xe30c,
    fontFamily: 'PhosphorRegular',
  );
  static const magnifyingGlassMinus = IconData(
    0xe30e,
    fontFamily: 'PhosphorRegular',
  );
  static const medal = IconData(0xe320, fontFamily: 'PhosphorRegular');
  static const minusCircle = IconData(0xe32c, fontFamily: 'PhosphorRegular');
  static const moon = IconData(0xe330, fontFamily: 'PhosphorRegular');
  static const palette = IconData(0xe6c8, fontFamily: 'PhosphorRegular');
  static const paperPlaneRightFill = IconData(
    0xe396,
    fontFamily: 'PhosphorFill',
  );
  static const pause = IconData(0xe39e, fontFamily: 'PhosphorRegular');
  static const pauseFill = IconData(0xe39e, fontFamily: 'PhosphorFill');
  static const pencilSimple = IconData(0xe3b4, fontFamily: 'PhosphorRegular');
  static const play = IconData(0xe3d0, fontFamily: 'PhosphorRegular');
  static const playFill = IconData(0xe3d0, fontFamily: 'PhosphorFill');
  static const plus = IconData(0xe3d4, fontFamily: 'PhosphorRegular');
  static const prohibit = IconData(0xe3de, fontFamily: 'PhosphorRegular');
  static const question = IconData(0xe3e8, fontFamily: 'PhosphorRegular');
  static const shieldCheck = IconData(0xe40c, fontFamily: 'PhosphorRegular');
  static const signIn = IconData(0xe428, fontFamily: 'PhosphorRegular');
  static const signOut = IconData(0xe42a, fontFamily: 'PhosphorRegular');
  static const slidersHorizontal = IconData(
    0xe434,
    fontFamily: 'PhosphorRegular',
  );
  static const sparkle = IconData(0xe6a2, fontFamily: 'PhosphorRegular');
  static const sparkleFill = IconData(0xe6a2, fontFamily: 'PhosphorFill');
  static const textAlignLeft = IconData(0xe484, fontFamily: 'PhosphorRegular');
  static const timer = IconData(0xe492, fontFamily: 'PhosphorRegular');
  static const translate = IconData(0xe4a2, fontFamily: 'PhosphorRegular');
  static const trash = IconData(0xe4a6, fontFamily: 'PhosphorRegular');
  static const trendDown = IconData(0xe4ac, fontFamily: 'PhosphorRegular');
  static const trendUp = IconData(0xe4ae, fontFamily: 'PhosphorRegular');
  static const user = IconData(0xe4c2, fontFamily: 'PhosphorRegular');
  static const userCheck = IconData(0xeafa, fontFamily: 'PhosphorRegular');
  static const userFill = IconData(0xe4c2, fontFamily: 'PhosphorFill');
  static const userFocus = IconData(0xe6fc, fontFamily: 'PhosphorRegular');
  static const userMinus = IconData(0xe4ce, fontFamily: 'PhosphorRegular');
  static const userPlus = IconData(0xe4d0, fontFamily: 'PhosphorRegular');
  static const users = IconData(0xe4d6, fontFamily: 'PhosphorRegular');
  static const usersThree = IconData(0xe68e, fontFamily: 'PhosphorRegular');
  static const usersThreeFill = IconData(0xe68e, fontFamily: 'PhosphorFill');
  static const wifiSlash = IconData(0xe4f2, fontFamily: 'PhosphorRegular');
  static const x = IconData(0xe4f6, fontFamily: 'PhosphorRegular');
  static const xCircleFill = IconData(0xe4f8, fontFamily: 'PhosphorFill');
}

// アイコンを描く（使い方は Icon と同じ：AppIcon(AppIcons.house, size: 24)）
// 色をわたさないときは、まわりの文字の色（IconTheme）になる
// 画面の上で、どのアイコンも同じ大きさに見えるようにする倍率
// アイコンの外側をぐるっと囲んだ形の面積ではかり、ふつうの大きさにそろえる
// （四角くつまった形は大きく、星や三角のようにすき間の多い形は小さく見えるため）
// 矢印・×・…・チェックなど、記号のようなものは、そのままにする
final Map<IconData, double> _inkScale = {
  AppIcons.bookOpen: 0.9,
  AppIcons.buildings: 0.92,
  AppIcons.calculator: 0.93,
  AppIcons.calendarBlank: 0.91,
  AppIcons.calendarBlankFill: 0.91,
  AppIcons.camera: 0.95,
  AppIcons.chartBar: 1.05,
  AppIcons.chartBarFill: 1.06,
  AppIcons.chatCircle: 0.94,
  AppIcons.chatCircleSlash: 0.91,
  AppIcons.chatsCircle: 0.97,
  AppIcons.checkCircle: 0.97,
  AppIcons.checkCircleFill: 0.97,
  AppIcons.clock: 0.97,
  AppIcons.clockCounterClockwise: 1.03,
  AppIcons.cloudSlash: 0.91,
  AppIcons.code: 1.11,
  AppIcons.desktop: 0.93,
  AppIcons.eye: 1.07,
  AppIcons.notepad: 0.96,
  AppIcons.flask: 1.05,
  AppIcons.gearSix: 0.93,
  AppIcons.globe: 0.97,
  AppIcons.graduationCap: 0.95,
  AppIcons.hourglass: 1.04,
  AppIcons.hourglassMedium: 1.04,
  AppIcons.house: 1.03,
  AppIcons.houseFill: 1.03,
  AppIcons.image: 0.94,
  AppIcons.imageSquare: 0.94,
  AppIcons.images: 0.96,
  AppIcons.info: 0.97,
  AppIcons.link: 1.1,
  AppIcons.lock: 0.95,
  AppIcons.lockOpen: 0.95,
  AppIcons.magnifyingGlass: 1.04,
  AppIcons.magnifyingGlassMinus: 1.04,
  AppIcons.medal: 0.96,
  AppIcons.moon: 1.07,
  AppIcons.paperPlaneRightFill: 1.1,
  AppIcons.pencilSimple: 1.22,
  AppIcons.play: 1.21,
  AppIcons.playFill: 1.21,
  AppIcons.prohibit: 0.97,
  AppIcons.question: 0.97,
  AppIcons.signIn: 1.11,
  AppIcons.signOut: 1.09,
  AppIcons.sparkle: 1.04,
  AppIcons.sparkleFill: 1.04,
  AppIcons.trash: 0.96,
  AppIcons.user: 1.22,
  // 自作の人の形（2人・＋・－・チェック）も、ほかのアイコンと同じ大きさに見えるように
  AppIcons.users: 1.08,
  AppIcons.userPlus: 1.08,
  AppIcons.userMinus: 1.08,
  AppIcons.userCheck: 1.08,
  AppIcons.userFill: 1.22,
  AppIcons.usersThree: 1.1,
  // 3人の形は、下のタブでほかの4つと同じ大きさに見えるように
  AppIcons.usersThreeFill: 1.1,
  AppIcons.wifiSlash: 1.05,
  AppIcons.xCircleFill: 0.97,
};

// 人の形の置きかえ先（線と塗り）
// 人の形（案C：丸みのある人。2026-12-10 に決定）は、自分で描く
// ・形は Material の person / people（rounded）と同じ
// ・線は、ほかの線のアイコン（Phosphor Regular）と同じ太さにする
//   （Material の線の形は線が太く、タブの中で目立つため）
// chart は学習記録の棒グラフ（真ん中の棒がいちばん高い形。2026-12-10 に決定）
// pair・personPlus などは、人の形を自作の人とそろえたもの（2026-12-10 に決定）
enum _People {
  person,
  people,
  chart,
  pair,
  personPlus,
  personMinus,
  personCheck,
  personFocus,
  calendar,
}

final Map<IconData, (_People, bool)> _people = {
  AppIcons.user: (_People.person, false),
  AppIcons.userFill: (_People.person, true),
  AppIcons.usersThree: (_People.people, false),
  AppIcons.usersThreeFill: (_People.people, true),
  AppIcons.chartBar: (_People.chart, false),
  AppIcons.chartBarFill: (_People.chart, true),
  // 学習計画は、線だけのときも色つきも自分で描く（形をそろえ、線の太さもほかとそろえる）
  AppIcons.calendarBlank: (_People.calendar, false),
  AppIcons.calendarBlankFill: (_People.calendar, true),
  AppIcons.users: (_People.pair, false),
  AppIcons.userPlus: (_People.personPlus, false),
  AppIcons.userMinus: (_People.personMinus, false),
  AppIcons.userCheck: (_People.personCheck, false),
  AppIcons.userFocus: (_People.personFocus, false),
};

// 写真のない人のアイコンの中の、人の形
// 丸の直径に対して、どの画面でも同じ割合の大きさで描く（2026-12-10 にそろえた。直径の 0.53 倍）
// 色は、暗い画面でも明るい画面と同じ濃い色（丸の背景が、どちらでもうすい色のため）
class NoPhotoMark extends StatelessWidget {
  const NoPhotoMark({super.key, required this.diameter, this.semanticLabel});

  // 丸の直径
  final double diameter;

  // 画面の読み上げで読む名前（横に名前が出ていない所でつける）
  final String? semanticLabel;

  // 人の形の大きさ ÷ 丸の直径
  static const ratio = 0.53;

  @override
  Widget build(BuildContext context) {
    return AppIcon(
      AppIcons.userFill,
      size: diameter * ratio,
      color: AppColors.choice.value.base,
      semanticLabel: semanticLabel,
    );
  }
}

class AppIcon extends StatelessWidget {
  final IconData? icon;
  final double? size;
  final Color? color;
  final String? semanticLabel;
  final List<Shadow>? shadows;

  const AppIcon(
    this.icon, {
    super.key,
    this.size,
    this.color,
    this.semanticLabel,
    this.shadows,
  });

  @override
  Widget build(BuildContext context) {
    final k = _inkScale[icon];
    if (k != null) {
      final s = size ?? IconTheme.of(context).size ?? 24;
      return SizedBox.square(
        dimension: s,
        // 置き場所の大きさは変えず、絵だけを大きく・小さく描く（はみ出しても真ん中）
        child: OverflowBox(
          minWidth: 0,
          minHeight: 0,
          maxWidth: s * k,
          maxHeight: s * k,
          child: _draw(context, s * k, k),
        ),
      );
    }
    return _draw(context, size, 1);
  }

  // scale：上の倍率。自分で描くアイコンは、絵を大きく・小さくしても線の太さを変えない
  // （大きくした分だけ細く、小さくした分だけ太く描く。2026-12-11 に決定）
  Widget _draw(BuildContext context, double? size, double scale) {
    final people = _people[icon];
    if (people != null) {
      final theme = IconTheme.of(context);
      final s = size ?? theme.size ?? 24;
      return Semantics(
        label: semanticLabel,
        excludeSemantics: semanticLabel == null,
        child: CustomPaint(
          size: Size.square(s),
          painter: _PeoplePainter(
            kind: people.$1,
            fill: people.$2,
            scale: scale,
            // ふつうの Icon と同じく、IconTheme の透明度もかける
            color: () {
              final c = color ?? theme.color ?? const Color(0xFF16181C);
              return c.withValues(alpha: c.a * (theme.opacity ?? 1));
            }(),
          ),
        ),
      );
    }
    return Icon(
      icon,
      size: size,
      color: color,
      semanticLabel: semanticLabel,
      shadows: shadows,
    );
  }
}

// 線の太さ（Phosphor Regular と同じ。24 の目もりで 1.5）
const double _line = 1.5;

class _PeoplePainter extends CustomPainter {
  const _PeoplePainter({
    required this.kind,
    required this.fill,
    required this.color,
    this.scale = 1,
  });

  final _People kind;
  final bool fill;
  final Color color;

  // 絵を大きく・小さくした倍率（線の太さは、この分を打ち消す）
  final double scale;

  // 肩の形（Material の person と同じ曲線。l, t, r, b は 24 の目もり）
  static Path _body(double u, double l, double t, double r, double b) {
    final cx = (l + r) / 2, w = r - l, h = b - t, c = h / 6;
    return Path()
      ..moveTo(u * cx, u * t)
      ..cubicTo(
        u * (cx - w * 0.167),
        u * t,
        u * l,
        u * (t + h * 0.223),
        u * l,
        u * (t + h * 0.667),
      )
      ..lineTo(u * l, u * (b - c))
      ..quadraticBezierTo(u * l, u * b, u * (l + c), u * b)
      ..lineTo(u * (r - c), u * b)
      ..quadraticBezierTo(u * r, u * b, u * r, u * (b - c))
      ..lineTo(u * r, u * (t + h * 0.667))
      ..cubicTo(
        u * r,
        u * (t + h * 0.223),
        u * (cx + w * 0.167),
        u * t,
        u * cx,
        u * t,
      )
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    // 半透明の色（暗い画面の選んでいないタブなど）では、線の重なる所だけ濃くならないよう、
    // いったん濃い色で全部描いてから、まとめて薄くする
    if (color.a < 1) {
      canvas.saveLayer(
        (Offset.zero & size).inflate(size.width * 0.2),
        Paint()..color = Color.fromRGBO(0, 0, 0, color.a),
      );
      _PeoplePainter(
        kind: kind,
        fill: fill,
        scale: scale,
        color: color.withValues(alpha: 1),
      )._draw(canvas, size);
      canvas.restore();
      return;
    }
    _draw(canvas, size);
  }

  void _draw(Canvas canvas, Size size) {
    final u = size.width / 24;
    // Phosphor Regular と同じ太さ。絵を大きくした分だけ細くして、見た目の太さをそろえる
    final line = _line / scale;
    // 線のときは、線の外側が塗りの形と同じ大きさになるよう、線の太さの半分だけ内側に描く
    final i = fill ? 0.0 : line / 2;
    final paint = Paint()
      ..color = color
      ..isAntiAlias = true
      ..style = fill ? PaintingStyle.fill : PaintingStyle.stroke
      ..strokeWidth = u * line
      ..strokeJoin = StrokeJoin.round;

    if (kind == _People.chart) {
      _chart(canvas, size, u, line, paint);
      return;
    }
    if (kind == _People.calendar) {
      _calendar(canvas, size, u, line);
      return;
    }

    Offset o(double x, double y) => Offset(u * x, u * y);
    final pen = Paint()
      ..color = color
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = u * line
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // 人と、右の小さな印（＋・－・チェック）。人は左に少し小さく
    if (kind == _People.personPlus ||
        kind == _People.personMinus ||
        kind == _People.personCheck) {
      canvas.drawCircle(o(9.5, 8), u * (3.6 - i), paint);
      canvas.drawPath(_body(u, 2.5 + i, 13.5 + i, 16.5 - i, 20 - i), paint);
      if (kind == _People.personCheck) {
        canvas.drawPath(
          Path()
            ..moveTo(u * 17.8, u * 11.5)
            ..lineTo(u * 19.6, u * 13.3)
            ..lineTo(u * 23, u * 9.9),
          pen,
        );
      } else {
        canvas.drawLine(o(18, 11.5), o(23, 11.5), pen);
        if (kind == _People.personPlus) {
          canvas.drawLine(o(20.5, 9), o(20.5, 14), pen);
        }
      }
      return;
    }

    // 四すみの枠の中の人（ユーザー検索・相手をえらぶ）
    if (kind == _People.personFocus) {
      canvas.drawCircle(o(12, 9.6), u * (2.9 - i), paint);
      canvas.drawPath(_body(u, 6.6 + i, 13.4 + i, 17.4 - i, 18 - i), paint);
      for (final (a, b, c) in const [
        ((3.0, 7.5), (3.0, 3.0), (7.5, 3.0)),
        ((16.5, 3.0), (21.0, 3.0), (21.0, 7.5)),
        ((21.0, 16.5), (21.0, 21.0), (16.5, 21.0)),
        ((7.5, 21.0), (3.0, 21.0), (3.0, 16.5)),
      ]) {
        canvas.drawPath(
          Path()
            ..moveTo(u * a.$1, u * a.$2)
            ..lineTo(u * b.$1, u * b.$2)
            ..lineTo(u * c.$1, u * c.$2),
          pen,
        );
      }
      return;
    }

    // 2人：右の人をうしろに、左の人を前に描き、前の人のまわりを少しあける
    if (kind == _People.pair) {
      canvas.saveLayer(Offset.zero & size, Paint());
      canvas.drawCircle(o(16, 8), u * (3 - i), paint);
      canvas.drawPath(_body(u, 9 + i, 13 + i, 23 - i, 19 - i), paint);
      final clear = Paint()
        ..blendMode = BlendMode.clear
        ..style = PaintingStyle.stroke
        ..strokeWidth = u * 2.4
        ..strokeJoin = StrokeJoin.round;
      final clearFill = Paint()..blendMode = BlendMode.clear;
      for (final c in [clear, clearFill]) {
        canvas.drawCircle(o(8, 8), u * 3, c);
        canvas.drawPath(_body(u, 1, 13, 15, 19), c);
      }
      canvas.drawCircle(o(8, 8), u * (3 - i), paint);
      canvas.drawPath(_body(u, 1 + i, 13 + i, 15 - i, 19 - i), paint);
      canvas.restore();
      return;
    }

    if (kind == _People.person) {
      canvas.drawCircle(Offset(u * 12, u * 8), u * (4 - i), paint);
      canvas.drawPath(_body(u, 4 + i, 14 + i, 20 - i, 20 - i), paint);
      return;
    }

    // 3人（案A。2026-12-10 に決定）：真ん中の人を前に大きく、左右の人をうしろに小さく描き、
    // 前の人のまわりを少しあける
    canvas.saveLayer(Offset.zero & size, Paint());
    final clear = Paint()
      ..blendMode = BlendMode.clear
      ..style = PaintingStyle.stroke
      ..strokeWidth = u * 2.4
      ..strokeJoin = StrokeJoin.round;
    final clearFill = Paint()..blendMode = BlendMode.clear;
    void person(
      double cx,
      double headY,
      double headR,
      double l,
      double t,
      double r,
      double b, {
      bool front = false,
    }) {
      if (front) {
        for (final c in [clear, clearFill]) {
          canvas.drawCircle(Offset(u * cx, u * headY), u * headR, c);
          canvas.drawPath(_body(u, l, t, r, b), c);
        }
      }
      canvas.drawCircle(Offset(u * cx, u * headY), u * (headR - i), paint);
      canvas.drawPath(_body(u, l + i, t + i, r - i, b - i), paint);
    }

    person(4.6, 8.2, 2.5, 0, 12.6, 9.4, 18.6);
    person(19.4, 8.2, 2.5, 14.6, 12.6, 24, 18.6);
    person(12, 8.6, 3.3, 5.2, 13.6, 18.8, 20.2, front: true);
    canvas.restore();
  }

  // 学習計画（カレンダー）。色つきのときは、線だけのときと同じ形で、
  // 区切りの線より下だけをぬる（上の部分は白いまま。2026-12-11 に決定）
  // 形は Phosphor の calendar-blank（256 の目もり：四角 40〜216、角 8、
  // 上の2本 x=80・176 の y=24〜56、区切り y=88）を 24 の目もりにしたもの
  void _calendar(Canvas canvas, Size size, double u, double line) {
    final pen = Paint()
      ..color = color
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = u * line
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final frame = RRect.fromLTRBR(
      u * 3.75,
      u * 3.75,
      u * 20.25,
      u * 20.25,
      Radius.circular(u * 0.75),
    );

    // 区切りの線より下をぬる（色つきのときだけ）
    if (fill) {
      canvas.save();
      canvas.clipRRect(frame);
      canvas.drawRect(
        Rect.fromLTRB(0, u * 8.25, size.width, size.height),
        Paint()
          ..color = color
          ..isAntiAlias = true,
      );
      canvas.restore();
    }

    // 外わく・区切りの線・上の2本（線だけのときと同じ）
    canvas.drawRRect(frame, pen);
    canvas.drawLine(
      Offset(u * 3.75, u * 8.25),
      Offset(u * 20.25, u * 8.25),
      pen,
    );
    canvas.drawLine(Offset(u * 7.5, u * 2.25), Offset(u * 7.5, u * 5.25), pen);
    canvas.drawLine(
      Offset(u * 16.5, u * 2.25),
      Offset(u * 16.5, u * 5.25),
      pen,
    );
  }

  // 棒グラフ：左・真ん中・右の3本（真ん中がいちばん高い）
  // 3本は離して描く（くっつけない。下の横線も使わない。2026-12-11 に決定）
  void _chart(Canvas canvas, Size size, double u, double line, Paint paint) {
    // 棒の外がわ（左・右・上。下はどれも 20）
    const bars = [(3.0, 8.0, 12.5), (9.5, 14.5, 4.0), (16.0, 21.0, 9.5)];
    const bottom = 20.0;

    final brush = Paint()
      ..color = color
      ..isAntiAlias = true;

    if (!fill) {
      brush
        ..style = PaintingStyle.stroke
        ..strokeWidth = u * line
        ..strokeJoin = StrokeJoin.round;
    }

    // 線のときは、線の太さの半分だけ内がわを通して、外の大きさをそろえる
    final inset = fill ? 0.0 : line / 2;

    for (final (l, r, top) in bars) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          u * (l + inset),
          u * (top + inset),
          u * (r - inset),
          u * (bottom - inset),
          Radius.circular(u * (fill ? 0.6 + line / 2 : 0.6)),
        ),
        brush,
      );
    }
  }

  @override
  bool shouldRepaint(_PeoplePainter old) =>
      old.kind != kind ||
      old.fill != fill ||
      old.color != color ||
      old.scale != scale;
}
