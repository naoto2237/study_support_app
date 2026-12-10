// ======================================================================
// 【色の一覧】アプリ全体で使う色
//
// 主なクラス: AppColors / ThemeColor
// ・色を変えたいときは、ここを変える（各画面はこの名前で色を使う）
// ・メインの色は、設定画面でえらべる（ふだんは青 #2C86D4。2026-11-10 に決定）
//   えらんだ色は AppColors.choice に入り、アプリ全体を描きなおす（main.dart）
// ・背景はうすい灰色、カードは白（白いカードが背景から浮いて見える）
// ======================================================================

import 'package:flutter/material.dart';

// えらべるメインの色（どれも、少しくすんだ落ち着いた色）
class ThemeColor {
  // 保存する名前（変えない）
  final String id;

  // 設定画面に出す名前
  final String name;

  final Color base;

  // 暗い画面で使う色（決めていない色は、見分けられる明るさまで自動で上げる）
  final Color? dark;

  const ThemeColor(this.id, this.name, this.base, {this.dark});

  static const blue = ThemeColor('blue', 'ブルー', Color(0xFF2C86D4));

  // 6色（2026-12-10 に決定）
  // ・どれも少しくすませて、大人っぽく落ち着いた色にする
  // ・意味のある色（赤：なくなる操作、緑：うまくいった、オレンジ：アイコン）と
  //   見分けにくい色は入れない（そのため、緑と、明るいピンクは入れない）
  // ・ボタンの上の白い文字が読める濃さにする
  static const all = [
    blue,
    // 暗い画面では、明るくすると青とにてしまうので、少しくすませる
    ThemeColor('navy', 'ネイビー', Color(0xFF34558B), dark: Color(0xFF5B76A6)),
    ThemeColor('teal', 'ティール', Color(0xFF2F8A8A)),
    ThemeColor('purple', 'パープル', Color(0xFF7A62B8)),
    ThemeColor('rose', 'ローズ', Color(0xFFB85C7A)),
    // 暗い画面では、灰色のタブや文字とまざらないよう、少し青みのある明るい灰色にする
    // （ボタンの上の白い文字の読みやすさは、ふだんの青と同じくらい。コントラスト比 3.9）
    ThemeColor('charcoal', 'チャコール', Color(0xFF55606E), dark: Color(0xFF71839C)),
  ];

  static ThemeColor byId(String? id) =>
      all.firstWhere((c) => c.id == id, orElse: () => blue);
}

class AppColors {
  AppColors._();

  // 今えらんでいるメインの色
  static final ValueNotifier<ThemeColor> choice = ValueNotifier(
    ThemeColor.blue,
  );

  // 暗い画面かどうか（main.dart が入れる）
  static bool isDark = false;

  // 青（ふだんの色）で決めた色を、えらんだ色に合わせて置きかえる
  // ・色あいは、えらんだ色にする
  // ・明るさは、青とえらんだ色の明るさの差に合わせてずらす
  //   （青より暗い色は、より暗く。青より明るい色は、白に近づくほど差を小さく。
  //    濃い色が元の色より明るくなる、という逆転がおきない）
  // ・青をえらんでいるときは、元の色のまま
  static Color tint(Color blue) {
    final now = choice.value.base;
    if (now == ThemeColor.blue.base) return blue;

    final from = HSLColor.fromColor(ThemeColor.blue.base);
    final to = HSLColor.fromColor(now);
    final c = HSLColor.fromColor(blue);

    final l = c.lightness <= from.lightness
        ? c.lightness * to.lightness / from.lightness
        : to.lightness +
              (c.lightness - from.lightness) *
                  (1 - to.lightness) /
                  (1 - from.lightness);

    return c
        .withHue(to.hue)
        .withSaturation(
          (c.saturation * to.saturation / from.saturation).clamp(0.0, 1.0),
        )
        .withLightness(l.clamp(0.0, 1.0))
        .toColor()
        .withValues(alpha: blue.a);
  }

  // 暗い画面では、カードの色（#1E1E1E）の上で見分けられる明るさまで上げる
  // （コントラスト比 3 以上。上げても、白い文字はのせられる明るさにとどまる）
  static Color _readableOnDark(Color c) {
    const card = Color(0xFF1E1E1E);
    var hsl = HSLColor.fromColor(c);

    double ratio(Color x) =>
        (x.computeLuminance() + 0.05) / (card.computeLuminance() + 0.05);

    while (ratio(hsl.toColor()) < 3.2 && hsl.lightness < 0.9) {
      hsl = hsl.withLightness(hsl.lightness + 0.02);
    }
    return hsl.toColor();
  }

  // ---------------- メインの色 ----------------
  // ボタン・選んでいるタブ・リンク・グラフなど
  static Color get primary => shown(choice.value);

  // その色が、今の画面（明るい・暗い）で実際に出る色（設定画面の見本の丸にも使う）
  static Color shown(ThemeColor c) =>
      isDark ? (c.dark ?? _readableOnDark(c.base)) : c.base;

  // 白やうすい面にのせる、メインの色の文字（「保存」「閉じる」など）
  // 明るい画面では、メインの色のままだと白との見やすさの比が 4.5 に届かないので、濃い側を使う
  static Color get primaryInk => isDark ? primary : primaryDeep;

  // 下のタブで選んでいるものの色
  // 暗い画面では、選んでいない灰色より明るく見えるよう、白を少しまぜる
  static Color get navSelected =>
      isDark ? Color.lerp(primary, Colors.white, 0.35)! : primary;

  // 下のタブで選んでいないものの色（アイコンと名前）
  // 暗い画面では、灰色を少し暗くして、選んでいる色との差をつける
  // 明るい画面の灰色は、白との見やすさの比が 4.5 をこえる濃さ
  static Color get navUnselectedIcon =>
      isDark ? Colors.white38 : const Color(0xFF6A7480);
  static Color get navUnselectedText =>
      isDark ? Colors.white54 : const Color(0xFF6A7480);

  // 白い小さな文字をのせる面（学習記録のまとめのカードなど）
  // メインの色を、白い文字との見やすさの比が 4.5 をこえるまで少しずつ濃くする
  static Color get primaryStrong {
    var hsl = HSLColor.fromColor(primary);
    double ratio(Color x) => 1.05 / (x.computeLuminance() + 0.05);
    while (ratio(hsl.toColor()) < 4.6 && hsl.lightness > 0.05) {
      hsl = hsl.withLightness(hsl.lightness - 0.01);
    }
    return hsl.toColor();
  }

  // primaryStrong の上に置く、もう一段濃い面（週・月・年の切りかえなど）
  static Color get primaryStrongDeep {
    final hsl = HSLColor.fromColor(primaryStrong);
    return hsl.withLightness((hsl.lightness - 0.08).clamp(0.0, 1.0)).toColor();
  }

  // グラデーションの明るい側・濃い側（タイマーのカードなど）
  static Color get primaryLight => tint(const Color(0xFF4A9DE3));
  static Color get primaryDeep => tint(const Color(0xFF1F6FB8));

  // うすい面（アイコンの丸・選んでいる行など）
  static Color get primarySoft => tint(const Color(0xFFEAF3FC));

  // 進み具合のバーなどの土台
  static Color get primaryTrack => tint(const Color(0xFFD4E6F8));

  // 文字を選んだときの色
  static Color get selection => primary.withValues(alpha: 0x55 / 255);

  // ---------------- 赤と緑（2026-11-17 に決定） ----------------
  // メインの色が中心。次のところにだけ使う
  //   文字：タブから開く画面の要所
  //     赤：取り消す・やめる・拒否など「なくなる」操作
  //     緑：「友達になりました」・合計など「うまくいった・たまった」こと
  //   アイコン：中身に合わせた色分け（下の orange と同じ使い方）
  //     どのアイコンに緑や赤を使うかは、決まりを作らず、見た目で選ぶ（2026-12-10 に決定）
  // （応援・目標達成の数字や、上の帯・ボタンの色には使わない）
  // 明るい画面では少し濃く、暗い画面では少し明るくして、どちらでも読みやすくする
  // （文字の見やすさの比：明るい画面の白に 4.8、暗い画面のカードに 5.2）
  static Color get red =>
      isDark ? const Color(0xFFF06065) : const Color(0xFFCF3A3F);

  // （文字の見やすさの比：明るい画面の白に 5.0、暗い画面のカードに 5.8）
  static Color get green =>
      isDark ? const Color(0xFF2EAD6B) : const Color(0xFF1A8049);

  // ---------------- アイコンに使うほかの色（2026-11-17 に決定） ----------------
  // アイコンがメインの色ばかりにならないよう、中身に合わせて使い分ける
  // （オレンジは Q&A など。緑と赤のアイコンの使い方は、上の red / green を見る）
  // （文字・数字・上の帯・ボタンには使わない）
  // 明るい画面では、うすい青の面の上でも見えるよう少し濃くする
  static Color get orange =>
      isDark ? const Color(0xFFF2994A) : const Color(0xFFD06A1D);

  // ---------------- 背景・線 ----------------
  // 画面の背景（うすい灰色）
  static const Color background = Color(0xFFF5F7FA);

  // カードの枠線
  static const Color border = Color(0xFFE5E8EC);

  // 一覧の行と行の間の線
  static const Color divider = Color(0xFFEEF0F3);
}
