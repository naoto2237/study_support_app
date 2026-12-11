// ======================================================================
// 【部品】学習計画の画面で使う部品
//
// 主なもの: PlanCard / PlanItemRow / PlanAiButton / PlanTextButton / planSubjectColor
// 使う画面: plan_screen.dart・all_plans_screen.dart・ai_plan_screen.dart
// ======================================================================

import 'package:flutter/material.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/data/profile_options.dart';
import 'package:study_support_app/services/study_plan.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/time_spans.dart';

// 教科のアイコンの色（見分けやすいよう、教科ごとに変える）
Color planSubjectColor(String subject) => switch (subject) {
  '国語' => AppColors.red,
  '英語' => AppColors.orange,
  '理科' => AppColors.green,
  _ => AppColors.primary,
};

// 区切り（箱にはのせず、下に細い線。ホームと同じ）
// flat：箱にのせず、白い地に直接のせる（ホームと同じ。見出しのある区切り）
class PlanCard extends StatelessWidget {
  final Widget child;
  final Color? color;
  final EdgeInsets padding;
  final bool flat;

  const PlanCard({
    super.key,
    required this.child,
    this.color,
    this.padding = const EdgeInsets.all(16),
    this.flat = false,
  });

  @override
  Widget build(BuildContext context) {
    if (flat) return SizedBox(width: double.infinity, child: child);

    // 箱にはのせず、下に細い線を引いて区切る（ホームと同じ。DESIGN.md）
    return Container(
      width: double.infinity,
      padding: EdgeInsets.only(top: padding.top, bottom: padding.bottom),
      decoration: BoxDecoration(
        color: color,
        border: Border(
          bottom: BorderSide(color: HomeTone.line(context), width: 0.5),
        ),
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

  // どの試験のやることか（わたすと、やることの下に小さく出す）
  final String? planName;

  const PlanItemRow({
    super.key,
    required this.item,
    this.planName,
    required this.onDone,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    // 行は、角丸をつけずに横いっぱいを押せる（Instagram の一覧と同じ）
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            // 終わったかの丸（押しやすいよう、まわりを広くとる）
            Semantics(
              button: true,
              checked: item.done,
              label: '${item.subject} ${item.title}'.trim(),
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
                                color: HomeTone.ringOff(context),
                                width: 1.5,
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        // 教科のないやることは、やることだけ
                        if (item.subject.isNotEmpty)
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
                      fontSize: 14,
                      height: 1.35,
                      color: item.done ? p.muted : p.text,
                      decoration: item.done ? TextDecoration.lineThrough : null,
                      decorationColor: p.muted,
                    ),
                  ),
                  if (planName != null)
                    Text(
                      planName!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: p.secondary),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text.rich(
              TextSpan(
                children: timeSpans(
                  StudyPlan.minutesLabel(item.minutes),
                  color: p.secondary,
                  numberSize: 14,
                  unitSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// AI に頼むボタン（幅いっぱい・高さ44・角丸10）
// ・primary：青い主なボタン（計画がないとき）。false：灰色のボタン（立てなおすとき）
// ・note は、ボタンの下にうすい字で出す
class PlanAiButton extends StatelessWidget {
  final String text;
  final String note;
  final bool primary;
  final VoidCallback onTap;

  const PlanAiButton({
    super.key,
    required this.text,
    required this.note,
    required this.primary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final background = primary ? AppColors.primary : HomeTone.fill(context);
    final foreground = primary ? Colors.white : p.text;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 44,
          child: ElevatedButton.icon(
            onPressed: onTap,
            style: ElevatedButton.styleFrom(
              backgroundColor: background,
              foregroundColor: foreground,
              elevation: 0,
              shadowColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            icon: AppIcon(AppIcons.sparkle, size: 20, color: foreground),
            label: Text(
              text,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          note,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: p.secondary),
        ),
      ],
    );
  }
}

// 字だけの小さなボタン（「やることを足す」など）
// ・青い字（primaryInk）14・w600、押しやすい高さ48。左は、まわりの余白（17）にそろえる
class PlanTextButton extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback onTap;

  const PlanTextButton({
    super.key,
    required this.icon,
    required this.text,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primaryInk,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.only(right: 8),
        alignment: Alignment.centerLeft,
      ),
      icon: AppIcon(icon, size: 19, color: AppColors.primaryInk),
      label: Text(
        text,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    );
  }
}
