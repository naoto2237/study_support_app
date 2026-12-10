// ======================================================================
// 【部品】学習計画の画面で使う部品
//
// 主なもの: PlanCard / PlanItemRow / PlanAiCard / planSubjectColor
// 使う画面: plan_screen.dart・all_plans_screen.dart・ai_plan_screen.dart
// ======================================================================

import 'package:flutter/material.dart';
import 'package:study_support_app/data/profile_options.dart';
import 'package:study_support_app/services/study_plan.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:study_support_app/theme/app_palette.dart';

// 教科のアイコンの色（見分けやすいよう、教科ごとに変える）
Color planSubjectColor(String subject) => switch (subject) {
  '国語' => AppColors.red,
  '英語' => AppColors.orange,
  '理科' => AppColors.green,
  _ => AppColors.primary,
};

// 白い角丸のカード（色をわたすと、その色の面）
class PlanCard extends StatelessWidget {
  final Widget child;
  final Color? color;
  final EdgeInsets padding;

  const PlanCard({
    super.key,
    required this.child,
    this.color,
    this.padding = const EdgeInsets.fromLTRB(18, 16, 18, 16),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? context.pal.card,
        borderRadius: BorderRadius.circular(22),
      ),
      child: child,
    );
  }
}

// やること1行：左の丸を押すと「終わった」、行を押すと直す
class PlanItemRow extends StatelessWidget {
  final PlanItem item;
  final ValueChanged<bool> onDone;
  final VoidCallback? onTap;

  const PlanItemRow({
    super.key,
    required this.item,
    required this.onDone,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            // 終わったかの丸（押しやすいよう、まわりを広くとる）
            Semantics(
              button: true,
              checked: item.done,
              label: '${item.subject} ${item.title}',
              excludeSemantics: true,
              child: InkResponse(
                onTap: () => onDone(!item.done),
                radius: 22,
                child: SizedBox.square(
                  dimension: 40,
                  child: Center(
                    child: item.done
                        ? AppIcon(
                            AppIcons.checkCircleFill,
                            size: 24,
                            color: AppColors.green,
                          )
                        : Container(
                            width: 21,
                            height: 21,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: p.isDark
                                    ? Colors.white38
                                    : const Color(0xFF9AA3AE),
                                width: 1.6,
                              ),
                            ),
                          ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            AppIcon(
              ProfileOptions.subjectIcon(item.subject),
              size: 21,
              color: planSubjectColor(item.subject),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '${item.subject}　',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    TextSpan(text: item.title),
                  ],
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14.5,
                  height: 1.35,
                  color: item.done ? p.muted : p.text,
                  decoration: item.done ? TextDecoration.lineThrough : null,
                  decorationColor: p.muted,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              StudyPlan.minutesLabel(item.minutes),
              style: TextStyle(fontSize: 13, color: p.secondary),
            ),
          ],
        ),
      ),
    );
  }
}

// AI に頼むボタン（うすい色の面）
class PlanAiCard extends StatelessWidget {
  final String title;
  final String note;
  final VoidCallback onTap;

  const PlanAiCard({
    super.key,
    required this.title,
    required this.note,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return Material(
      color: p.primarySoft,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
          child: Row(
            children: [
              AppIcon(AppIcons.sparkle, size: 26, color: AppColors.primaryInk),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryInk,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      note,
                      style: TextStyle(fontSize: 12.5, color: p.secondary),
                    ),
                  ],
                ),
              ),
              AppIcon(
                AppIcons.caretRight,
                size: 20,
                color: AppColors.primaryInk,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// 文字だけの小さなボタン（「やることを足す」「すべての計画を見る」など）
class PlanTextButton extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback onTap;
  final bool iconAfter;

  const PlanTextButton({
    super.key,
    required this.icon,
    required this.text,
    required this.onTap,
    this.iconAfter = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = AppColors.primaryInk;
    final iconWidget = AppIcon(icon, size: 19, color: color);
    final label = Text(
      text,
      style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color),
    );

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: iconAfter
              ? [label, const SizedBox(width: 4), iconWidget]
              : [iconWidget, const SizedBox(width: 8), label],
        ),
      ),
    );
  }
}
