// ======================================================================
// 【部品】ルームのタグ（「#数学」「#集中」など）
//
// 主なクラス: RoomTagsField / RoomTagChips
// ・RoomTagsField：ルームを作るときの欄。押すとタグの一覧が出て、いくつかえらぶ
//   （使う場所: room_making_screen.dart）
// ・RoomTagChips：ルームのカードに出す小さなタグ（使う場所: room_card_body.dart）
// ・タグの一覧は profile_options.dart の roomTags。保存は rooms/{id}.tags（文字の配列）
// ======================================================================

import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/data/profile_options.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/option_picker.dart';

// ルームを作るときの、タグをえらぶ欄
class RoomTagsField extends StatelessWidget {
  final List<String> tags;
  final ValueChanged<List<String>> onChanged;

  const RoomTagsField({super.key, required this.tags, required this.onChanged});

  Future<void> _pick(BuildContext context) async {
    final picked = await showMultiOptionPicker(
      context,
      title: 'ルームのタグ',
      options: ProfileOptions.roomTags,
      groups: ProfileOptions.roomTagCategories,
      selected: tags,
      max: ProfileOptions.maxRoomTags,
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => _pick(context),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(18, 13, 14, 13),
        decoration: BoxDecoration(
          color: p.field,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            Expanded(
              child: tags.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Text(
                        'えらぶと、ルームを探す人が絞り込めます',
                        style: TextStyle(fontSize: 14, color: p.muted),
                      ),
                    )
                  : RoomTagChips(tags: tags),
            ),
            const SizedBox(width: 4),
            AppIcon(AppIcons.plus, color: p.secondary, size: 22),
          ],
        ),
      ),
    );
  }
}

// ルームのカードなどに出す、小さなタグのならび
class RoomTagChips extends StatelessWidget {
  final List<String> tags;

  const RoomTagChips({super.key, required this.tags});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final tag in tags)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              // うすい青の面に、青い文字（ダークモードでは少し濃い面）
              color: p.isDark
                  ? AppColors.primary.withValues(alpha: 0.22)
                  : AppColors.primarySoft,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '#$tag',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: p.isDark ? Colors.white : AppColors.primaryDeep,
              ),
            ),
          ),
      ],
    );
  }
}
