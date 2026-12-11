// ======================================================================
// 【部品】絞り込みのボタン（「学年・職種 ▼」など）
//
// 主なクラス: FilterButton
// 使う場所: ユーザー検索／ルームを探す／比較の相手選び
// ・押すと一覧（option_picker.dart）が出て、1つえらぶ。「指定しない」で外せる
// ・えらんでいるときは、青い丸いボタンに、えらんだものを出す
// ======================================================================

import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/option_picker.dart';

class FilterButton extends StatelessWidget {
  // 何で絞り込むか（「学年・職種」など）
  final String title;
  final List<String> options;

  // えらんでいるもの（指定しないときは null）
  final String? value;
  final ValueChanged<String?> onChanged;

  // 青いカードの上に置くか（えらんでいるものを白、ほかを濃い青にする）
  final bool onBlue;

  const FilterButton({
    super.key,
    required this.title,
    required this.options,
    required this.value,
    required this.onChanged,
    this.onBlue = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final active = value != null;

    final background = onBlue
        ? (active ? Colors.white : AppColors.primaryDeep)
        // えらんでいないときは、ホームと同じ灰色の面
        : (active ? AppColors.primary : HomeTone.fill(context));
    final foreground = onBlue
        ? (active ? AppColors.primaryDeep : Colors.white)
        : (active ? Colors.white : p.text);

    return Material(
      color: background,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: InkWell(
        customBorder: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        onTap: () async {
          final picked = await showOptionPicker(
            context,
            title: '$titleで絞り込む',
            options: options,
            selected: value ?? '',
            allowClear: true,
          );
          if (picked == null) return;
          onChanged(picked.isEmpty ? null : picked);
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value ?? title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: foreground,
                ),
              ),
              const SizedBox(width: 2),
              AppIcon(AppIcons.caretDown, size: 18, color: foreground),
            ],
          ),
        ),
      ),
    );
  }
}
