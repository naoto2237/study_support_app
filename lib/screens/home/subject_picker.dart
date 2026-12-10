// ======================================================================
// 【部品】タイマーの近くに置く「教科をえらぶ」ボタン
//
// 主なクラス: SubjectPicker
// 使う場所: home_screen.dart（タイマーの上）
// ・押すと教科の一覧が出て、1つえらぶ（current_subject.dart に覚える）
// ・タイマーが動いている間は押せない（鍵のマークを出す）
// ======================================================================

import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/data/profile_options.dart';
import 'package:study_support_app/services/current_subject.dart';
import 'package:study_support_app/services/study_timer_remote.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/option_picker.dart';

class SubjectPicker extends StatelessWidget {
  // ホームの青い空・写真の上に置くか（まだえらんでいないとき、すけた紺色にする）
  final bool onSky;

  const SubjectPicker({super.key, this.onSky = false});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return ValueListenableBuilder<bool>(
      valueListenable: StudyTimerRemote.isRunning,
      builder: (context, running, _) {
        return ValueListenableBuilder<String?>(
          valueListenable: CurrentSubject.value,
          builder: (context, subject, _) {
            final hasSubject = subject != null;
            final sky = onSky && !hasSubject;
            final color = sky
                ? Colors.white
                : (hasSubject ? AppColors.primaryDeep : p.secondary);

            return Material(
              color: sky
                  ? AppColors.tint(const Color(0x66103A66))
                  : (hasSubject ? AppColors.primarySoft : p.card),
              shape: StadiumBorder(
                side: sky
                    ? BorderSide.none
                    : BorderSide(
                        color: hasSubject ? AppColors.primary : p.border,
                      ),
              ),
              child: InkWell(
                customBorder: const StadiumBorder(),
                // 計測中は変えられない
                onTap: running
                    ? null
                    : () async {
                        final picked = await showOptionPicker(
                          context,
                          title: '勉強する教科',
                          options: ProfileOptions.subjects,
                          selected: subject,
                          allowClear: true,
                          iconOf: ProfileOptions.subjectIcon,
                        );
                        if (picked == null) return;
                        await CurrentSubject.set(picked);
                      },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppIcon(
                        hasSubject
                            ? ProfileOptions.subjectIcon(subject)
                            : AppIcons.bookOpen,
                        size: 17,
                        shadows: const [],
                        color: sky ? Colors.white : AppColors.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        hasSubject ? subject : '教科をえらぶ',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          // うすい青の上は、ダークモードでも濃い青の文字
                          color: color,
                        ),
                      ),
                      const SizedBox(width: 2),
                      AppIcon(
                        running ? AppIcons.lock : AppIcons.caretDown,
                        size: running ? 15 : 19,
                        shadows: const [],
                        color: color,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
