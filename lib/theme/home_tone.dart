// ======================================================================
// 【色】アプリ全体の地・線・灰色の面（Instagram・Threads に寄せた、はっきりした灰色）
//
// 主なもの: HomeTone.bg / line / fill / ringOff、HairDivider（細い区切り線）
// 使う場所: ホームから始めて、2026-12-11 からは全画面（決まりは DESIGN.md）
// ・区切り線や灰色のボタンが白の上でも見えるように、app_palette.dart より少し濃い
// ======================================================================

import 'package:flutter/material.dart';
import 'package:study_support_app/theme/app_colors.dart';

// 暗い画面の色も Instagram（ダークモード）の画面から取った（2026-12-12）
// ・地 #0D1014（少し青みのある黒）、灰色の面・線 #2C3035、太い帯 #26292E
class HomeTone {
  HomeTone._();

  static bool _dark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  // 地の色（暗い画面は、ほぼ黒）
  static Color bg(BuildContext context) =>
      _dark(context) ? const Color(0xFF0D1014) : Colors.white;

  // 区切り線・えらんでいないタブの下の線
  static Color line(BuildContext context) =>
      _dark(context) ? const Color(0xFF2C3035) : const Color(0xFFDCDFE3);

  // 灰色のボタン・丸の中
  static Color fill(BuildContext context) =>
      _dark(context) ? const Color(0xFF2C3035) : const Color(0xFFF0F2F5);

  // context がない所で使う地の色
  static Color get bgNow =>
      AppColors.isDark ? const Color(0xFF0D1014) : Colors.white;

  // context がない所で使う区切り線の色
  static Color get lineNow =>
      AppColors.isDark ? const Color(0xFF2C3035) : const Color(0xFFDCDFE3);

  // context がない所で使う灰色の面（アプリ全体の明るい・暗いに合わせる）
  static Color get fillNow =>
      AppColors.isDark ? const Color(0xFF2C3035) : const Color(0xFFF0F2F5);

  // えらんでいない輪
  static Color ringOff(BuildContext context) =>
      _dark(context) ? const Color(0xFF3A3F45) : const Color(0xFFC7C7C7);
}

// ======================================================================
// 細い区切り線（0.5）。まわりの左右の余白（ふつう 17）をこえて、画面のはしまで引く
// ・ホームと同じ、箱でなく線で分ける形（DESIGN.md）
// ======================================================================
// 大きなまとまりの間の、太い灰色の帯（Instagram のメッセージ画面の「おすすめ」の上と同じ）
// ・左右の余白（bleed）をこえて、画面のはしからはしまで引く
class SectionBand extends StatelessWidget {
  final double bleed;

  const SectionBand({super.key, this.bleed = 17});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) => SizedBox(
        height: 8,
        child: OverflowBox(
          maxWidth: box.maxWidth + bleed * 2,
          minWidth: box.maxWidth + bleed * 2,
          child: ColoredBox(
            color: Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF26292E)
                : const Color(0xFFF0F2F5),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}

class HairDivider extends StatelessWidget {
  // こえて引く、左右の余白
  final double bleed;

  const HairDivider({super.key, this.bleed = 17});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) => SizedBox(
        height: 1,
        child: OverflowBox(
          maxWidth: box.maxWidth + bleed * 2,
          minWidth: box.maxWidth + bleed * 2,
          child: Divider(
            height: 1,
            thickness: 0.5,
            color: HomeTone.line(context),
          ),
        ),
      ),
    );
  }
}
