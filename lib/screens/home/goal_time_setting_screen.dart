// ======================================================================
// 【画面】曜日ごとの目標時間の設定
//
// 主なクラス: GoalTimeSettingScreen
// 開き方: ホーム画面の「曜日ごとの目標を設定」ボタン
// ・月〜日の目標時間（分）を選び、Firestore の users に保存する
// ・旧ファイル名: goaltime_setting_screen.dart
// ======================================================================

import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/theme/time_spans.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/main.dart' as app;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:study_support_app/services/save_or_queue.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/confirm_dialog.dart';
import 'package:study_support_app/theme/error_dialog.dart';

class GoalTimeSettingScreen extends StatefulWidget {
  const GoalTimeSettingScreen({super.key});

  @override
  State<GoalTimeSettingScreen> createState() => _GoalTimeSettingScreenState();
}

class _GoalTimeSettingScreenState extends State<GoalTimeSettingScreen> {
  static Color get primaryBlue => AppColors.primary;

  final List<String> weekdays = const [
    '月曜日',
    '火曜日',
    '水曜日',
    '木曜日',
    '金曜日',
    '土曜日',
    '日曜日',
  ];

  // 月〜日の目標時間（分）
  List<int> goalMinutes = List<int>.filled(7, 0);

  // 保存ずみの目標時間（変えたかどうかを調べるため）
  List<int> _saved = List<int>.filled(7, 0);

  // 戻る前に、変えた内容があれば確かめる
  Future<void> _confirmLeave() async {
    if (!listEquals(goalMinutes, _saved)) {
      final leave = await showConfirmDialog(
        context,
        title: '保存しないで戻る',
        message: '変えた内容は保存されません。戻りますか？',
        okText: '戻る',
        okColor: AppColors.red,
      );
      if (leave != true) return;
    }

    if (mounted) Navigator.pop(context);
  }

  // 全曜日に設定する時間
  int sameTimeMinutes = 0;

  @override
  void initState() {
    super.initState();
    _loadGoals();
  }

  // ==============================================================
  // 保存済みの目標時間を読み込む
  // ==============================================================

  Future<void> _loadGoals() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) return;

    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();

    final data = doc.data();

    if (data == null) return;

    final goaltime = data['goaltime'] as Map<String, dynamic>?;

    if (goaltime == null) return;

    final loadedGoals = [
      (goaltime['monday'] as num?)?.toInt() ?? 0,
      (goaltime['tuesday'] as num?)?.toInt() ?? 0,
      (goaltime['wednesday'] as num?)?.toInt() ?? 0,
      (goaltime['thursday'] as num?)?.toInt() ?? 0,
      (goaltime['friday'] as num?)?.toInt() ?? 0,
      (goaltime['saturday'] as num?)?.toInt() ?? 0,
      (goaltime['sunday'] as num?)?.toInt() ?? 0,
    ];

    if (!mounted) return;

    setState(() {
      goalMinutes = loadedGoals;
      _saved = [...loadedGoals];
    });
  }

  // ==============================================================
  // 時間選択
  // ==============================================================

  Future<void> _selectTime({
    required int currentMinutes,
    required ValueChanged<int> onSelected,
  }) async {
    int selectedHours = currentMinutes ~/ 60;
    int selectedMinutes = currentMinutes % 60;

    final result = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: HomeTone.bg(context),
      isScrollControlled: true,
      // 上の角は16（ほかの下から出る画面と同じ）
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        int tempHours = selectedHours;
        int tempMinutes = selectedMinutes;

        final hourController = FixedExtentScrollController(
          initialItem: selectedHours,
        );

        final minuteController = FixedExtentScrollController(
          initialItem: selectedMinutes,
        );

        return StatefulBuilder(
          builder: (context, setModalState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 上のバー
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: HomeTone.ringOff(context),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),

                    const SizedBox(height: 16),

                    Text(
                      '目標時間を設定',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: context.pal.text,
                      ),
                    ),

                    const SizedBox(height: 18),

                    // ==================================================
                    // 時間・分 Picker
                    // ==================================================
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // 時間
                        SizedBox(
                          width: 90,
                          height: 150,
                          child: ListWheelScrollView.useDelegate(
                            controller: hourController,
                            itemExtent: 45,
                            perspective: 0.002,
                            diameterRatio: 1.5,
                            physics: const FixedExtentScrollPhysics(),
                            onSelectedItemChanged: (index) {
                              setModalState(() {
                                tempHours = index;
                              });
                            },
                            childDelegate: ListWheelChildBuilderDelegate(
                              childCount: 25,
                              builder: (context, index) {
                                final isSelected = index == tempHours;

                                return Center(
                                  child: Text(
                                    '$index',
                                    // 数字はほかの時間と同じ Roboto。えらんでいる数は黒く大きく
                                    style: TextStyle(
                                      fontFamily: 'Roboto',
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                      fontSize: isSelected ? 26 : 18,
                                      fontWeight: FontWeight.w500,
                                      color: isSelected
                                          ? context.pal.text
                                          : context.pal.muted,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),

                        const SizedBox(width: 4),

                        const Text(
                          '時間',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),

                        const SizedBox(width: 18),

                        // 分
                        SizedBox(
                          width: 90,
                          height: 150,
                          child: ListWheelScrollView.useDelegate(
                            controller: minuteController,
                            itemExtent: 45,
                            perspective: 0.002,
                            diameterRatio: 1.5,
                            physics: const FixedExtentScrollPhysics(),
                            onSelectedItemChanged: (index) {
                              setModalState(() {
                                tempMinutes = index;
                              });
                            },
                            childDelegate: ListWheelChildBuilderDelegate(
                              childCount: 60,
                              builder: (context, index) {
                                final isSelected = index == tempMinutes;

                                return Center(
                                  child: Text(
                                    '$index',
                                    // 数字はほかの時間と同じ Roboto。えらんでいる数は黒く大きく
                                    style: TextStyle(
                                      fontFamily: 'Roboto',
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                      fontSize: isSelected ? 26 : 18,
                                      fontWeight: FontWeight.w500,
                                      color: isSelected
                                          ? context.pal.text
                                          : context.pal.muted,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),

                        const SizedBox(width: 4),

                        const Text(
                          '分',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 8),

                    // 選択中の時間
                    Text(
                      tempHours == 0 && tempMinutes == 0
                          ? '未設定'
                          : '$tempHours時間$tempMinutes分',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryInk,
                      ),
                    ),

                    const SizedBox(height: 18),

                    // 設定する
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(context, tempHours * 60 + tempMinutes);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text(
                          '適用する',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 4),

                    // 未設定
                    TextButton(
                      onPressed: () {
                        Navigator.pop(context, 0);
                      },
                      child: Text(
                        '目標時間を未設定にする',
                        style: TextStyle(
                          fontSize: 13,
                          color: context.pal.secondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (result != null) {
      onSelected(result);
    }
  }

  // ==============================================================
  // 全曜日に同じ時間を設定
  // ==============================================================

  /*void _applySameTime() {
    setState(() {
      goalMinutes = List<int>.filled(7, sameTimeMinutes);
    });
  }*/

  // ==============================================================
  // 保存
  // ==============================================================

  bool _isSaving = false;

  Future<void> _saveGoals() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null || _isSaving) return;

    _isSaving = true;

    final goaltime = {
      'monday': goalMinutes[0],
      'tuesday': goalMinutes[1],
      'wednesday': goalMinutes[2],
      'thursday': goalMinutes[3],
      'friday': goalMinutes[4],
      'saturday': goalMinutes[5],
      'sunday': goalMinutes[6],
    };

    try {
      await saveOrQueue(
        FirebaseFirestore.instance.collection('users').doc(user.uid).set({
          'goaltime': goaltime,
        }, SetOptions(merge: true)),
        wait: const Duration(seconds: 2),
      );
    } catch (e) {
      debugPrint('目標を保存できませんでした: $e');
      _isSaving = false;
      if (mounted) showErrorDialog(context, '目標を保存できませんでした。もう一度お試しください。');
      return;
    }

    // 今日の目標をすぐホーム画面にも反映
    final todayMinutes = goalMinutes[DateTime.now().weekday - 1];

    app.dailyTargetHours.value = todayMinutes / 60.0;

    if (!mounted) return;

    Navigator.pop(context);
  }

  // ==============================================================
  // UI
  // ==============================================================

  // 曜日ごとの色（土曜は青、日曜は赤、それ以外は黒）
  static Color get _sundayRed => AppColors.red;

  Color _dayColor(int index) {
    if (index == 6) return _sundayRed;
    if (index == 5) return primaryBlue;
    return context.pal.text;
  }

  // 「1時間30分」のような書き方（分が0なら「1時間」だけ）
  String _minutesText(int minutes) {
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    if (hours == 0) return '$rest分';
    return rest == 0 ? '$hours時間' : '$hours時間$rest分';
  }

  // 時間の表示（設定済みは青の太字、未設定は灰色）
  Widget _buildTimeValue(int minutes, {double numberSize = 17, Color? color}) {
    if (minutes <= 0) {
      return Text(
        '未設定',
        style: TextStyle(fontSize: 14, color: color ?? context.pal.secondary),
      );
    }

    return Text.rich(
      TextSpan(
        // 数字は大きく・単位は小さく（みんなで使う部品。数字は Roboto）
        children: timeSpans(
          _minutesText(minutes),
          color: color ?? primaryBlue,
          numberSize: numberSize + 2,
          unitSize: 11,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final weeklyTotal = goalMinutes.fold<int>(
      0,
      (total, value) => total + value,
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        backgroundColor: HomeTone.bg(context),

        // ============================================================
        // AppBar
        // ============================================================
        appBar: AppBar(
          titleSpacing: 0,
          backgroundColor: HomeTone.bg(context),
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          elevation: 0,

          leading: IconButton(
            icon: AppIcon(AppIcons.arrowLeft, color: context.pal.text),
            onPressed: _confirmLeave,
          ),

          title: Text(
            '曜日ごとの目標設定',
            // 字を大きくする設定でも、右のアイコンにぶつからないよう 1.3倍まで
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.3),
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.bold,
              color: context.pal.text,
            ),
          ),
        ),

        // ============================================================
        // Body（画面が小さくても下まで見られるよう、スクロールできる）
        // ============================================================
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(17, 4, 17, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '曜日ごとに学習目標時間を設定できます。',
                style: TextStyle(fontSize: 14, color: context.pal.secondary),
              ),

              const SizedBox(height: 4),

              // ======================================================
              // 全て同じ時間を設定（箱にせず、行全体を押せる。下は太い灰色の帯で区切る）
              // ======================================================
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    _selectTime(
                      currentMinutes: sameTimeMinutes,
                      onSelected: (value) {
                        setState(() {
                          sameTimeMinutes = value;
                          goalMinutes = List<int>.filled(7, value);
                        });
                      },
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 28,
                          child: AppIcon(
                            AppIcons.calendarBlank,
                            size: 24,
                            color: primaryBlue,
                          ),
                        ),

                        const SizedBox(width: 12),

                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '全て同じ時間を設定',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: context.pal.text,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'すべての曜日をまとめて設定',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: context.pal.secondary,
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(width: 8),

                        _buildTimeValue(sameTimeMinutes),

                        AppIcon(
                          AppIcons.caretRight,
                          size: 22,
                          color: context.pal.muted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 4),
              const SectionBand(),
              const SizedBox(height: 18),

              // ======================================================
              // 曜日ごとの目標時間
              // ======================================================
              Text(
                '曜日ごとの目標時間',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: context.pal.text,
                ),
              ),

              const SizedBox(height: 8),

              // 枠や線は使わず、白い面に直接並べる（行全体を押せる）
              Column(
                children: List.generate(7, (index) {
                  final dayColor = _dayColor(index);

                  return Column(
                    children: [
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () {
                            _selectTime(
                              currentMinutes: goalMinutes[index],

                              onSelected: (value) {
                                setState(() {
                                  goalMinutes[index] = value;
                                });
                              },
                            );
                          },
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 56),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(0, 8, 0, 8),
                              child: Row(
                                children: [
                                  // 曜日の名前（土日は色つき。うしろに丸はつけない）
                                  Expanded(
                                    child: Text(
                                      weekdays[index],
                                      style: TextStyle(
                                        color: dayColor,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),

                                  _buildTimeValue(goalMinutes[index]),

                                  const SizedBox(width: 2),

                                  AppIcon(
                                    AppIcons.caretRight,
                                    size: 22,
                                    color: context.pal.muted,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ],
          ),
        ),

        // ============================================================
        // 下に固定：今週の合計と保存ボタン（いつでも押せる）
        // ============================================================
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: HomeTone.bg(context),
            border: Border(
              top: BorderSide(color: HomeTone.line(context), width: 0.5),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(17, 12, 17, 12),
              child: Row(
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '今週の目標合計',
                        style: TextStyle(
                          fontSize: 12,
                          color: context.pal.secondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      _buildTimeValue(weeklyTotal, numberSize: 20),
                    ],
                  ),

                  const SizedBox(width: 16),

                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: ElevatedButton(
                        onPressed: _saveGoals,

                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryBlue,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),

                        child: const Text(
                          '保存する',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
