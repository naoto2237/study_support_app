// ======================================================================
// 【部品】Q&A とルームで共通に使う見た目
//
// 主なもの: LinkPill（小さな札）/ LinkFilterChips（しぼりこみ）
//          LinkSegmented（2つの切りかえ）/ LinkSearchField（検索欄）
// 使う画面: qna_screen.dart・room/room_screen.dart・room/search_tab/search_room_tab.dart など
// ・うすい灰色の地に、白いカード（学習計画の画面と同じ形）
// ======================================================================

import 'package:flutter/material.dart';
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
      LinkPillTone.blue => (p.primarySoft, p.primaryText),
      LinkPillTone.orange => (
        AppColors.orange.withValues(alpha: p.isDark ? 0.18 : 0.13),
        p.isDark ? AppColors.orange : const Color(0xFFA2500E),
      ),
      LinkPillTone.green => (
        AppColors.green.withValues(alpha: p.isDark ? 0.18 : 0.12),
        p.isDark ? AppColors.green : const Color(0xFF16703F),
      ),
      LinkPillTone.gray => (p.page, p.secondary),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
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
              color: isSelected ? AppColors.primaryStrong : p.card,
              shape: StadiumBorder(
                side: isSelected
                    ? BorderSide.none
                    : BorderSide(color: p.border),
              ),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: () => onSelected(i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  child: Center(
                    child: Text(
                      labels[i],
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: isSelected ? Colors.white : p.secondary,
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

// 2つ（以上）の切りかえ（白い枠の中で、えらんだほうが青くなる）
class LinkSegmented extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  const LinkSegmented({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return Container(
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Semantics(
                selected: i == selected,
                button: true,
                child: Material(
                  color: i == selected
                      ? AppColors.primaryStrong
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(19),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(19),
                    onTap: () => onSelected(i),
                    child: Center(
                      child: Text(
                        labels[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: i == selected ? Colors.white : p.secondary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// 検索欄（白い丸い欄。文字があるときは右に×）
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
      borderRadius: BorderRadius.circular(24),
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
        fillColor: p.card,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 13),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 12, right: 4),
          child: AppIcon(AppIcons.magnifyingGlass, color: p.muted),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 44),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: '消す',
                onPressed: onClear,
                icon: AppIcon(AppIcons.xCircleFill, size: 20, color: p.muted),
              ),
        border: border(p.border, 1),
        enabledBorder: border(p.border, 1),
        focusedBorder: border(AppColors.primary, 1.5),
      ),
    );
  }
}

// 白いカード（角丸20）。押せるときは onTap をわたす
class LinkCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsets padding;
  final Color? color;

  const LinkCard({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.padding = const EdgeInsets.fromLTRB(16, 14, 16, 14),
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color ?? context.pal.card,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
