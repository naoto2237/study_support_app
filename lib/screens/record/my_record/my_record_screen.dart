// ======================================================================
// 【タブ】学習記録の「自分の記録」タブ
//
// 主なクラス: MyRecordScreen
// ・青いカード：週・月・年の切りかえ、前後の期間への移動、合計、今日、1日の平均、目標達成日数
// ・その下にグラフ（study_time_chart_section.dart）を表示
// ・使うデータ: users, studyRecords
// ・旧ファイル名: record_myrecord_screen.dart
// ======================================================================

import 'package:study_support_app/screens/record/my_record/study_time_chart_section.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/main.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:study_support_app/services/save_or_queue.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/services/achievement_counter.dart';
import 'package:study_support_app/screens/record/my_record/subject_time_section.dart';

class MyRecordScreen extends StatefulWidget {
  final String userId;

  const MyRecordScreen({super.key, required this.userId});

  Future<int> getThisWeekStudySeconds() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return 0;
    }

    final now = DateTime.now();

    // 月曜日を取得
    final monday = now.subtract(Duration(days: now.weekday - 1));

    int totalSeconds = 0;

    for (int i = 0; i < 7; i++) {
      final date = monday.add(Duration(days: i));

      final dateId =
          "${date.year.toString().padLeft(4, '0')}-"
          "${date.month.toString().padLeft(2, '0')}-"
          "${date.day.toString().padLeft(2, '0')}";

      final doc = await FirebaseFirestore.instance
          .collection("users")
          .doc(user.uid)
          .collection("studyRecords")
          .doc(dateId)
          .get();

      if (doc.exists) {
        final data = doc.data();

        totalSeconds += (data?["studyTime"] as num?)?.toInt() ?? 0;
      }
    }

    return totalSeconds;
  }

  @override
  State<MyRecordScreen> createState() => _MyRecordScreenState();
}

class _MyRecordScreenState extends State<MyRecordScreen> {
  @override
  void initState() {
    super.initState();

    _checkDateChange();
    loadPeriodStudyTime();

    // 日付が変わったら（ホーム画面が知らせる）、集計を読み直す
    currentDay.addListener(_onDayChanged);
  }

  @override
  void dispose() {
    currentDay.removeListener(_onDayChanged);
    super.dispose();
  }

  // 日付が変わったとき
  // ・昨日の分を「今日」としてではなく、保存済みの記録として数え直す
  // ・昨日の目標達成を確定する
  // ・今日をふくむ週・月・年を見ていたときは、新しい今日をふくむ期間へ移る
  Future<void> _onDayChanged() async {
    final oldDay = _shownDay;
    final newDay = currentDay.value;
    _shownDay = DateTime(newDay.year, newDay.month, newDay.day);

    if (selectedWeekStart == _weekStartOf(oldDay)) {
      selectedWeekStart = _weekStartOf(newDay);
    }
    if (selectedMonth == DateTime(oldDay.year, oldDay.month, 1)) {
      selectedMonth = DateTime(newDay.year, newDay.month, 1);
    }
    if (selectedYear == oldDay.year) selectedYear = newDay.year;

    await _checkDateChange();

    if (!mounted) return;

    loadPeriodStudyTime();
  }

  String formatStudyTime(int totalSeconds) {
    // 100時間以上
    if (totalSeconds >= 100 * 3600) {
      // 小数第1位まで、四捨五入せず切り捨て
      final tenthsOfHour = (totalSeconds * 10) ~/ 3600;

      final wholeHours = tenthsOfHour ~/ 10;
      final decimal = tenthsOfHour % 10;

      return "$wholeHours.$decimal時間";
    }

    // 1時間未満
    if (totalSeconds < 3600) {
      final minutes = totalSeconds ~/ 60;
      final seconds = totalSeconds % 60;

      return "$minutes分$seconds秒";
    }

    // 1時間以上100時間未満
    final wholeHours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;

    return "$wholeHours時間$minutes分";
  }

  String formatPeriodStudyTime(int totalSeconds) {
    // 100時間以上
    if (totalSeconds >= 100 * 3600) {
      final tenthsOfHour = (totalSeconds * 10) ~/ 3600;

      final wholeHours = tenthsOfHour ~/ 10;
      final decimal = tenthsOfHour % 10;

      return "$wholeHours.$decimal時間";
    }

    // 1時間未満は、今日の学習時間と同じく秒まで出す（「0分44秒」「23分12秒」）
    if (totalSeconds < 3600) {
      final minutes = totalSeconds ~/ 60;
      final seconds = totalSeconds % 60;

      return "$minutes分$seconds秒";
    }

    // 1時間以上100時間未満
    final wholeHours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;

    return "$wholeHours時間$minutes分";
  }

  String _dateId(DateTime date) {
    return "${date.year.toString().padLeft(4, '0')}-"
        "${date.month.toString().padLeft(2, '0')}-"
        "${date.day.toString().padLeft(2, '0')}";
  }

  // ==============================================================
  // 週 / 月 / 年
  // ==============================================================

  // 青いカードとグラフで、同じ期間を見せる（0: 週／1: 月／2: 年）
  int selectedPeriod = 0;

  // 表示している週・月・年
  DateTime selectedWeekStart = _weekStartOf(DateTime.now());

  DateTime selectedMonth = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    1,
  );

  int selectedYear = DateTime.now().year;

  // この画面が「今日」として扱っている日（日付が変わったときに使う）
  DateTime _shownDay = DateTime.now();

  // その日をふくむ週の月曜日
  static DateTime _weekStartOf(DateTime day) {
    return DateTime(day.year, day.month, day.day - (day.weekday - 1));
  }

  // 表示している期間の、最初の日と最後の日
  (DateTime, DateTime) get _periodRange {
    if (selectedPeriod == 0) {
      final w = selectedWeekStart;
      return (w, DateTime(w.year, w.month, w.day + 6));
    }
    if (selectedPeriod == 1) {
      return (
        selectedMonth,
        DateTime(selectedMonth.year, selectedMonth.month + 1, 0),
      );
    }
    return (DateTime(selectedYear, 1, 1), DateTime(selectedYear, 12, 31));
  }

  // ==============================================================
  // 学習記録
  // ==============================================================

  // 表示している期間の、日ごとの学習時間（秒）
  final Map<String, int> studyRecords = {};

  // 表示している期間の、目標を達成した日数
  int achievedDays = 0;

  // 読みこみ中か（読みこみ中は数字の代わりに「--」を出す）
  bool isLoadingPeriod = true;

  // 何回目の読みこみか（続けて切りかえたとき、古い結果を捨てるため）
  int _loadCount = 0;

  double get currentStudyHours {
    return todayStudySeconds.value / 3600.0;
  }

  Future<void> _checkDateChange() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final prefs = await SharedPreferences.getInstance();

    // 最後に確かめた日（同じスマホを、ほかの人も使うことがあるので、人ごとに覚える）
    final key = 'lastStudyDate_$uid';

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final savedDate = DateTime.tryParse(prefs.getString(key) ?? '');

    // はじめて・スマホを変えたとき：30日前から、記録のある日だけ確かめる
    final lastDate =
        savedDate ?? DateTime(today.year, today.month, today.day - 30);

    // 日付が変わっていない
    if (!today.isAfter(lastDate)) return;

    try {
      // 前回確認した日から昨日までを確定
      for (
        var date = lastDate;
        date.isBefore(today);
        date = DateTime(date.year, date.month, date.day + 1)
      ) {
        await _saveDailyAchievement(date, onlyStudied: savedDate == null);
      }

      // 目標達成の数を、ほかの人にも見えるように保存しなおす（achievement_counter.dart）
      await AchievementCounter.sync();

      // 最後に確認した日を今日に更新
      await prefs.setString(key, _dateId(today));
    } catch (e) {
      // 圏外など。次に開いたときに、同じ日からやりなおす
      debugPrint('達成した日を確かめられませんでした: $e');
    }
  }

  // onlyStudied: 記録のない日は、何も書かない
  Future<void> _saveDailyAchievement(
    DateTime date, {
    required bool onlyStudied,
  }) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) return;

    final dateId = _dateId(date);

    final studyRef = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('studyRecords')
        .doc(dateId);

    final studyDoc = await studyRef.get();

    if (onlyStudied && !studyDoc.exists) return;

    int studySeconds = 0;

    if (studyDoc.exists) {
      final data = studyDoc.data();

      studySeconds = (data?['studyTime'] as num?)?.toInt() ?? 0;

      // すでに確定済みなら何もしない
      if (data?['goalAchieved'] != null) {
        return;
      }
    }

    // ----------------------------------------------------------
    // その日の目標
    // ----------------------------------------------------------

    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();

    final userData = userDoc.data();

    if (userData == null) return;

    final goaltime = userData['goaltime'] as Map<String, dynamic>?;

    if (goaltime == null) return;

    const weekdayKeys = [
      'monday',
      'tuesday',
      'wednesday',
      'thursday',
      'friday',
      'saturday',
      'sunday',
    ];

    final goalMinutes =
        (goaltime[weekdayKeys[date.weekday - 1]] as num?)?.toInt() ?? 0;

    final goalSeconds = goalMinutes * 60;

    final goalAchieved = goalMinutes > 0 && studySeconds >= goalSeconds;

    // ----------------------------------------------------------
    // その日の状態を確定保存
    // ----------------------------------------------------------

    await saveOrQueue(
      studyRef.set({
        'goalMinutes': goalMinutes,
        'goalAchieved': goalAchieved,
        'goalFinalized': true,
      }, SetOptions(merge: true)),
    );
  }

  // 表示している期間の合計
  // （今日の分は、保存ずみの値ではなく、タイマーで増えていく今の値を使う）
  int get _periodSeconds {
    final now = DateTime.now();
    final todayKey = "${now.year}/${now.month}/${now.day}";

    var total = _includesToday ? todayStudySeconds.value : 0;

    studyRecords.forEach((key, seconds) {
      if (key != todayKey) total += seconds;
    });

    return total;
  }

  // 表示している期間に、今日がふくまれるか
  bool get _includesToday {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final (start, end) = _periodRange;

    return !today.isBefore(start) && !today.isAfter(end);
  }

  // 目標を達成した日数（今日も、達成したらすぐに数える）
  int get _achievedDays {
    final goalSeconds = (dailyTargetHours.value * 3600).round();
    final today =
        _includesToday &&
        goalSeconds > 0 &&
        todayStudySeconds.value >= goalSeconds;

    return achievedDays + (today ? 1 : 0);
  }

  // 1日の平均（期間のうち、今日までの日数で割る）
  int get _averageSeconds {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final (start, end) = _periodRange;

    if (today.isBefore(start)) return 0;

    final last = today.isBefore(end) ? today : end;
    final days = last.difference(start).inDays + 1;

    return _periodSeconds ~/ days;
  }

  // 表示している期間の、学習時間と目標を達成した日数を読みこむ
  Future<void> loadPeriodStudyTime() async {
    final load = ++_loadCount;
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      if (!mounted) return;

      setState(() {
        studyRecords.clear();
        achievedDays = 0;
        isLoadingPeriod = false;
      });
      return;
    }

    final (startDate, endDate) = _periodRange;

    // 記録のない、明日よりあとは読まない
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final dates = <DateTime>[];

    for (
      DateTime date = startDate;
      !date.isAfter(endDate) && !date.isAfter(today);
      date = DateTime(date.year, date.month, date.day + 1)
    ) {
      dates.add(date);
    }

    final docs = await Future.wait(
      dates.map(
        (date) => FirebaseFirestore.instance
            .collection("users")
            .doc(user.uid)
            .collection("studyRecords")
            .doc(_dateId(date))
            .get(),
      ),
    );

    // 読んでいる間に別の期間へ切りかえられていたら、この結果は使わない
    if (!mounted || load != _loadCount) return;

    setState(() {
      studyRecords.clear();
      achievedDays = 0;

      for (var i = 0; i < dates.length; i++) {
        final date = dates[i];
        final data = docs[i].data();

        studyRecords["${date.year}/${date.month}/${date.day}"] =
            (data?["studyTime"] as num?)?.toInt() ?? 0;

        // 保存ずみの達成結果だけを数える
        // （今日の分は、今の学習時間からその場で数える。_achievedDays）
        if (date != today && data?["goalAchieved"] == true) achievedDays++;
      }

      isLoadingPeriod = false;
    });
  }

  // 週・月・年を切りかえる
  void _changePeriod(int period) {
    if (period == selectedPeriod) return;

    setState(() {
      selectedPeriod = period;
      isLoadingPeriod = true;
    });

    loadPeriodStudyTime();
  }

  // 前（-1）か次（1）の週・月・年へ移る
  void _movePeriod(int step) {
    setState(() {
      if (selectedPeriod == 0) {
        final w = selectedWeekStart;
        selectedWeekStart = DateTime(w.year, w.month, w.day + 7 * step);
      } else if (selectedPeriod == 1) {
        selectedMonth = DateTime(
          selectedMonth.year,
          selectedMonth.month + step,
          1,
        );
      } else {
        selectedYear += step;
      }
      isLoadingPeriod = true;
    });

    loadPeriodStudyTime();
  }

  // ==============================================================
  // 日付
  // ==============================================================

  String formatDate(DateTime date) {
    return "${date.month}/${date.day}";
  }

  // ==============================================================
  // Build
  // ==============================================================

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final backgroundColor = context.pal.card;

    final cardColor = context.pal.card;

    final textColor = isDark ? Colors.white : Colors.black87;

    final secondaryColor = isDark ? Colors.white70 : Colors.black54;

    return ValueListenableBuilder<int>(
      valueListenable: todayStudySeconds,
      builder: (context, seconds, child) {
        return Container(
          color: backgroundColor,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(17, 4, 17, 24),
            child: Column(
              children: [
                _buildSummaryCard(),

                const SizedBox(height: 8),

                StudyTimeChartSection(
                  cardColor: cardColor,
                  textColor: textColor,
                  secondaryColor: secondaryColor,
                  selectedPeriod: selectedPeriod,
                  selectedWeekStart: selectedWeekStart,
                  selectedMonth: selectedMonth,
                  selectedYear: selectedYear,
                  studyRecords: studyRecords,
                  currentStudyHours: currentStudyHours,
                  userId: widget.userId,
                  belowChart: SubjectTimeSection(
                    userId: widget.userId,
                    startId: _dateId(_periodRange.$1),
                    endId: _dateId(_periodRange.$2),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ==============================================================
  // 学習時間のサマリー
  // ==============================================================
  // サマリーの「週・月・年」の切りかえ
  // （青いカードの上にのせるので、えらんでいるものを白にする）
  Widget _buildSummaryPeriodSelector() {
    Widget button(String title, int index) {
      final selected = selectedPeriod == index;

      return Expanded(
        child: GestureDetector(
          onTap: () => _changePeriod(index),
          child: Container(
            margin: const EdgeInsets.all(2),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? Colors.white : Colors.transparent,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text(
              title,
              style: TextStyle(
                color: selected ? AppColors.primaryStrongDeep : Colors.white,
                fontWeight: selected ? FontWeight.bold : FontWeight.w600,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      height: 33,
      decoration: BoxDecoration(
        color: AppColors.primaryStrongDeep,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(children: [button("週", 0), button("月", 1), button("年", 2)]),
    );
  }

  String get _periodDate {
    if (selectedPeriod == 1) {
      return "${selectedMonth.year}年${selectedMonth.month}月";
    }
    if (selectedPeriod == 2) return "$selectedYear年";

    final (start, end) = _periodRange;

    return "${formatDate(start)} - ${formatDate(end)}";
  }

  // 前後の期間へ移る矢印
  Widget _moveButton(IconData icon, String tooltip, int step) {
    return IconButton(
      tooltip: tooltip,
      icon: AppIcon(icon),
      color: Colors.white,
      disabledColor: Colors.white.withValues(alpha: 0.35),
      // 記録のない、先の週・月・年へは進めない
      onPressed: step > 0 && _includesToday ? null : () => _movePeriod(step),
    );
  }

  Widget _buildSummaryCard() {
    final unit = ["週", "月", "年"][selectedPeriod];
    final periodTitle = "${_includesToday ? "今" : "この"}$unitの学習時間";

    const labelStyle = TextStyle(
      color: Colors.white,
      fontSize: 13,
      fontWeight: FontWeight.w600,
    );

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        // 白い小さな文字が読みやすいよう、メインの色より少し濃い面にする
        color: AppColors.primaryStrong,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        child: ValueListenableBuilder<bool>(
          valueListenable: todayStudyLoaded,
          builder: (context, todayLoaded, child) {
            final loaded = todayLoaded && !isLoadingPeriod;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSummaryPeriodSelector(),
                const SizedBox(height: 4),
                Row(
                  children: [
                    _moveButton(AppIcons.caretLeft, "前の$unit", -1),
                    Expanded(
                      child: Text(
                        _periodDate,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    _moveButton(AppIcons.caretRight, "次の$unit", 1),
                  ],
                ),
                const SizedBox(height: 2),
                Text(periodTitle, style: labelStyle),
                // 読みこみが終わるまでは、数字の代わりに「--」を出す
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text.rich(
                    TextSpan(
                      children: _buildTimeSpans(
                        loaded ? formatPeriodStudyTime(_periodSeconds) : "--",
                        numberSize: 50,
                        unitSize: 18,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _summaryItem(
                        "今日",
                        todayLoaded
                            ? formatStudyTime(todayStudySeconds.value)
                            : "--",
                        labelStyle,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _summaryItem(
                        "1日の平均",
                        loaded ? formatPeriodStudyTime(_averageSeconds) : "--",
                        labelStyle,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _summaryItem(
                        "目標達成",
                        isLoadingPeriod ? "--" : "$_achievedDays日",
                        labelStyle,
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _summaryItem(String title, String value, TextStyle labelStyle) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: labelStyle),
          Text.rich(
            TextSpan(
              children: _buildTimeSpans(value, numberSize: 22, unitSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  // ==============================================================
  // 数字は大きく（Outfit）、単位は小さく。色は青いカードの上なので白
  // ==============================================================

  List<TextSpan> _buildTimeSpans(
    String value, {
    required double numberSize,
    required double unitSize,
  }) {
    TextSpan number(String text) => TextSpan(
      text: text,
      style: GoogleFonts.outfit(
        color: Colors.white,
        fontSize: numberSize,
        fontWeight: FontWeight.w600,
      ),
    );

    final matches = RegExp(r'(\d+(?:\.\d+)?)(時間|分|秒|日)').allMatches(value);

    // 読みこみ中の「--」
    if (matches.isEmpty) return [number(value)];

    return [
      for (final match in matches) ...[
        number(match.group(1)!),
        TextSpan(
          text: match.group(2),
          style: TextStyle(
            color: Colors.white,
            fontSize: unitSize,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    ];
  }
}
