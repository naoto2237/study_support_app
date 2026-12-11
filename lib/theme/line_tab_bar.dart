// ======================================================================
// 【部品】ホームと同じ形のタブ（字の下に細い線）
//
// 主なクラス: LineTabBar
// 使う場所: 学習記録・チャットの一覧など、上の帯の下のタブ
// ・えらんだタブ：濃い字と、下に 1.5 の濃い線
// ・えらんでいないタブ：うすい字
// ・タブ全体の下に、0.5 の灰色の線（DESIGN.md）
// ・AppBar の bottom にそのまま入れられる（高さ 48）
// ======================================================================

import 'package:flutter/material.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/home_tone.dart';

class LineTabBar extends StatelessWidget implements PreferredSizeWidget {
  final List<String> labels;

  // DefaultTabController を使わないときだけ渡す
  final TabController? controller;

  const LineTabBar({super.key, required this.labels, this.controller});

  @override
  Size get preferredSize => const Size.fromHeight(48);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 17),
      child: TabBar(
        controller: controller,
        indicatorSize: TabBarIndicatorSize.tab,
        indicator: UnderlineTabIndicator(
          borderSide: BorderSide(color: p.text, width: 1.5),
        ),
        dividerColor: HomeTone.line(context),
        dividerHeight: 0.5,
        labelColor: p.text,
        unselectedLabelColor: p.secondary,
        labelStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        unselectedLabelStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        overlayColor: WidgetStatePropertyAll(p.text.withValues(alpha: 0.04)),
        tabs: [for (final label in labels) Tab(height: 48, text: label)],
      ),
    );
  }
}
