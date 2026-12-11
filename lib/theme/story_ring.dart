// ======================================================================
// 【部品】ストーリーの丸のような輪（Instagram に寄せた形）
//
// 主なクラス: StoryRing
// 使う場所: ホームの曜日の丸、タイマーの上の教科の丸
// ・active のときは、アプリの青の輪（色とりどりはやめた。2026-12-11）
// ・active でないときは、細い灰色の輪（白の上でも見える濃さ。home_tone.dart）
// ・輪と中の丸の間に、地の色のすき間をあける（ストーリーの丸と同じ）
// ======================================================================

import 'package:flutter/material.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/home_tone.dart';

class StoryRing extends StatelessWidget {
  final Widget child;
  final double size;
  final bool active;

  // 輪と中の丸のすき間の色（ふつうは画面の地の色）
  final Color? gapColor;

  const StoryRing({
    super.key,
    required this.child,
    required this.size,
    this.active = true,
    this.gapColor,
  });

  @override
  Widget build(BuildContext context) {
    final ring = active ? 2.2 : 1.0;

    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(ring),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: active ? AppColors.primary : HomeTone.ringOff(context),
      ),
      child: Container(
        padding: EdgeInsets.all(active ? 2.2 : 3.4),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: gapColor ?? HomeTone.bg(context),
        ),
        child: ClipOval(child: child),
      ),
    );
  }
}
