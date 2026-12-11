// ======================================================================
// 【部品】Q&A とルームで共通に使う見た目
//
// 主なもの: LinkPill（小さな札）/ LinkFilterChips（しぼりこみ）
//          LinkSearchField（検索欄）
// 使う画面: qna_screen.dart・room/room_screen.dart・room/search_tab/search_room_tab.dart など
// ・うすい灰色の地に、白いカード（学習計画の画面と同じ形）
// ======================================================================

import 'package:flutter/material.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:study_support_app/theme/app_palette.dart';

// 札の色の組み合わせ
enum LinkPillTone { blue, orange, green, gray }

// 小さな札（「回答募集中」「回答 3件」「質問者」など）
class LinkPill extends StatelessWidget {
  final String text;
  final IconData? icon;
  final LinkPillTone tone;
  final double size;

  const LinkPill(
    this.text, {
    super.key,
    this.icon,
    this.tone = LinkPillTone.blue,
    this.size = 12,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final (bg, fg) = switch (tone) {
      // 札は、ホームと同じ灰色の面（青い字）。DESIGN.md
      LinkPillTone.blue => (HomeTone.fill(context), AppColors.primaryInk),
      // オレンジ・緑の札も、面は同じ灰色。字の色だけ変える
      // （明るい画面では、灰色の上で読める濃さのオレンジ・緑）
      LinkPillTone.orange => (
        HomeTone.fill(context),
        p.isDark ? AppColors.orange : const Color(0xFFA2500E),
      ),
      LinkPillTone.green => (
        HomeTone.fill(context),
        p.isDark ? AppColors.green : const Color(0xFF16703F),
      ),
      LinkPillTone.gray => (HomeTone.fill(context), p.secondary),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            AppIcon(icon!, size: size + 2, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: size,
              fontWeight: FontWeight.bold,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

// しぼりこみ（横に並んだ丸いボタン。1つだけえらべる）
class LinkFilterChips extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  const LinkFilterChips({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: labels.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final isSelected = i == selected;
          return Semantics(
            selected: isSelected,
            button: true,
            child: Material(
              // えらんでいないものは、ホームと同じ灰色の面（線なし・角丸10）
              color: isSelected
                  ? AppColors.primaryStrong
                  : HomeTone.fill(context),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              child: InkWell(
                customBorder: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                onTap: () => onSelected(i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  child: Center(
                    child: Text(
                      labels[i],
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: isSelected ? Colors.white : p.text,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// 検索欄（Instagram のような、両はしが丸い灰色の面。文字があるときは右に×）
class LinkSearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final ValueChanged<String>? onSubmitted;

  const LinkSearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
    required this.onClear,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(30),
      borderSide: BorderSide(color: color, width: width),
    );

    return TextField(
      controller: controller,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      style: TextStyle(fontSize: 15, color: p.text),
      cursorColor: AppColors.primary,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(fontSize: 15, color: p.muted),
        filled: true,
        fillColor: HomeTone.fill(context),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 11),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 16, right: 6),
          child: AppIcon(AppIcons.magnifyingGlass, color: p.text),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 50),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: '消す',
                onPressed: onClear,
                icon: AppIcon(AppIcons.xCircleFill, size: 20, color: p.muted),
              ),
        border: border(Colors.transparent, 0),
        enabledBorder: border(Colors.transparent, 0),
        focusedBorder: border(Colors.transparent, 0),
      ),
    );
  }
}

// 灰色の面（角丸12。ホームの面と同じ色）。押せるときは onTap をわたす
class LinkCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsets padding;
  final Color? color;

  // 箱にせず、下の細い線だけで区切る（Instagram の投稿の並びのように）
  final bool flat;

  const LinkCard({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.padding = const EdgeInsets.fromLTRB(16, 14, 16, 14),
    this.color,
    this.flat = false,
  });

  @override
  Widget build(BuildContext context) {
    // 灰色の面がいらないとき（flat）は、地のまま下に細い線だけ引く
    if (flat) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: Container(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: HomeTone.line(context), width: 0.5),
              ),
            ),
            padding: padding,
            child: child,
          ),
        ),
      );
    }

    return Material(
      color: color ?? HomeTone.fill(context),
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
