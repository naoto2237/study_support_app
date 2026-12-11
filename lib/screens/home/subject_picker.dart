// ======================================================================
// 【部品】タイマーの近くに置く「教科をえらぶ」ボタン
//
// 主なクラス: SubjectPicker
// 使う場所: SubjectPicker はルームの中、SubjectStoryHeader はホームのタイマーの上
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
import 'package:study_support_app/theme/story_ring.dart';
import 'package:study_support_app/theme/home_tone.dart';

class SubjectPicker extends StatelessWidget {
  // 青い面の上に置くか（ルームの中）（まだえらんでいないとき、すけた紺色にする）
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
                onTap: running ? null : () => _pickSubject(context, subject),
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

// ======================================================================
// ホームのタイマーの上に出す「教科」（Instagram のストーリーの上の、丸いアイコンと名前の形）
// ・白い地の上に置く（壁紙の上には、字もアイコンも重ねない。2026-12-11）
// ・左：輪の中に教科のマーク（えらぶと青い輪）、右に教科の名前と「▼」
// ・押すと教科の一覧が出る（計測中は鍵のマークで、押せない）
// ・2026-12-11：前の「教科をえらぶ」の札から変えた
// ======================================================================
class SubjectStoryHeader extends StatelessWidget {
  const SubjectStoryHeader({super.key});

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

            return Row(
              children: [
                Semantics(
                  button: true,
                  label: hasSubject ? '教科：$subject' : '教科をえらぶ',
                  excludeSemantics: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: running
                        ? null
                        : () => _pickSubject(context, subject),
                    child: Padding(
                      // 押しやすいよう、高さは48（丸36＋上下6）
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          StoryRing(
                            size: 36,
                            active: hasSubject,
                            child: ColoredBox(
                              color: HomeTone.fill(context),
                              child: Center(
                                child: AppIcon(
                                  hasSubject
                                      ? ProfileOptions.subjectIcon(subject)
                                      : AppIcons.bookOpen,
                                  size: 16,
                                  shadows: const [],
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            hasSubject ? subject : '教科をえらぶ',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: p.text,
                            ),
                          ),
                          const SizedBox(width: 2),
                          // 計測中は鍵。大きさをそろえて、横がずれないようにする
                          SizedBox(
                            width: 18,
                            child: AppIcon(
                              running ? AppIcons.lock : AppIcons.caretDown,
                              size: 16,
                              color: p.text,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

// 教科の一覧を出して、えらんだ教科を覚える
Future<void> _pickSubject(BuildContext context, String? subject) async {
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
}
