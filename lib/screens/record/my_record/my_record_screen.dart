// ======================================================================
// 【タブ】学習記録の「自分の記録」タブ
//
// 主なクラス: MyRecordScreen
// ・案1「教科で積む」（2026-12-11 に決定。前の青いカードの形は、コミット ccaf160 にある）
// ・上：週・月・年の切りかえ、前後の期間への移動、合計、前の期間との差
// ・その下にグラフ（study_time_chart_section.dart。棒は1色。押すと、教科ごとの時間も出す）と、教科の一覧
// ・使うデータ: users, studyRecords
// ・旧ファイル名: record_myrecord_screen.dart
// ======================================================================

import 'dart:async';

import 'package:study_support_app/screens/record/my_record/study_time_chart_section.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/time_spans.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/main.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:study_support_app/services/save_or_queue.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/services/achievement_counter.dart';
import 'package:study_support_app/screens/record/my_record/subject_time_section.dart';
import 'package:study_support_app/screens/record/my_record/subject_shades.dart';
import 'package:study_support_app/screens/record/my_record/study_record_row.dart';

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
    _watchToday();
    // 目標を読んでから、期間の記録を読む（グラフに、日ごとの目標を出すため）
    _loadWeekdayGoals().whenComplete(loadPeriodStudyTime);

    // 日付が変わったら（ホーム画面が知らせる）、集計を読み直す
    currentDay.addListener(_onDayChanged);
  }

  @override
  void dispose() {
    currentDay.removeListener(_onDayChanged);
    _todaySub?.cancel();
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

    _watchToday();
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

  // 上のまとめとグラフで、同じ期間を見せる（0: 週／1: 月／2: 年）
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

  // 表示している期間の、日ごとの教科の時間（秒。保存ずみの分。「指定なし」はふくまない）
  final Map<String, Map<String, int>> studySubjects = {};

  // 表示している期間の、日ごとの目標（秒。その日に保存された目標。なければ今の曜日の目標）
  final Map<String, int> dayGoals = {};

  // 今日の教科の時間（タイマーを止めて保存されたら、すぐ変わる）
  Map<String, int> _todaySubjects = {};
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _todaySub;

  // 曜日ごとの目標（分。月〜日）
  List<int> _weekdayGoals = List.filled(7, 0);

  // 1つ前の期間の、同じところまでの合計（「先週より」に使う。読めないときは null）
  int? previousSeconds;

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
      studySubjects.clear();
      dayGoals.clear();
      achievedDays = 0;

      for (var i = 0; i < dates.length; i++) {
        final date = dates[i];
        final data = docs[i].data();

        final key = "${date.year}/${date.month}/${date.day}";
        studyRecords[key] = (data?["studyTime"] as num?)?.toInt() ?? 0;

        final subjects = StudyRecordRow.subjectsOf(data)
          ..remove(SubjectShades.unassigned);
        if (subjects.isNotEmpty) studySubjects[key] = subjects;

        final savedGoal = (data?["goalMinutes"] as num?)?.toInt();
        dayGoals[key] = (savedGoal ?? _weekdayGoals[date.weekday - 1]) * 60;

        // 保存ずみの達成結果だけを数える
        // （今日の分は、今の学習時間からその場で数える。_achievedDays）
        if (date != today && data?["goalAchieved"] == true) achievedDays++;
      }

      isLoadingPeriod = false;
    });

    _loadPrevious(load);
  }

  // 1つ前の期間の合計を読む（今日をふくむ期間なら、前の期間の「同じ日まで」）
  Future<void> _loadPrevious(int load) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final (start, end) = _previousRange;

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection("users")
          .doc(uid)
          .collection("studyRecords")
          .where(FieldPath.documentId, isGreaterThanOrEqualTo: _dateId(start))
          .where(FieldPath.documentId, isLessThanOrEqualTo: _dateId(end))
          .get();

      var total = 0;
      for (final doc in snapshot.docs) {
        total += (doc.data()["studyTime"] as num?)?.toInt() ?? 0;
      }

      if (!mounted || load != _loadCount) return;
      setState(() => previousSeconds = total);
    } catch (e) {
      // 読めないときは、差を出さないだけ
      debugPrint('前の期間の学習時間を読めませんでした: $e');
    }
  }

  // 1つ前の期間（今日をふくむ期間なら、前の期間の、今日にあたる日まで）
  (DateTime, DateTime) get _previousRange {
    final (start, _) = _periodRange;

    final DateTime prevStart;
    if (selectedPeriod == 0) {
      prevStart = DateTime(start.year, start.month, start.day - 7);
    } else if (selectedPeriod == 1) {
      prevStart = DateTime(start.year, start.month - 1, 1);
    } else {
      prevStart = DateTime(start.year - 1, 1, 1);
    }

    if (!_includesToday) {
      return (prevStart, DateTime(start.year, start.month, start.day - 1));
    }

    final now = DateTime.now();
    if (selectedPeriod == 0) {
      return (prevStart, DateTime(now.year, now.month, now.day - 7));
    }
    if (selectedPeriod == 1) {
      // 前の月に同じ日がないとき（3月31日 → 2月）は、前の月の最後の日
      final last = DateTime(now.year, now.month, 0).day;
      return (
        prevStart,
        DateTime(now.year, now.month - 1, now.day > last ? last : now.day),
      );
    }
    return (prevStart, DateTime(now.year - 1, now.month, now.day));
  }

  // 曜日ごとの目標（分）を読む
  Future<void> _loadWeekdayGoals() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get();
      final goaltime = doc.data()?['goaltime'];
      if (goaltime is! Map) return;

      const keys = [
        'monday',
        'tuesday',
        'wednesday',
        'thursday',
        'friday',
        'saturday',
        'sunday',
      ];
      _weekdayGoals = [
        for (final k in keys) (goaltime[k] as num?)?.toInt() ?? 0,
      ];
    } catch (e) {
      debugPrint('目標を読めませんでした: $e');
    }
  }

  // 今日の記録を見ておく（タイマーを止めて教科の時間が保存されたら、すぐ出す）
  void _watchToday() {
    _todaySub?.cancel();
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    _todaySub = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('studyRecords')
        .doc(_dateId(DateTime.now()))
        .snapshots()
        .listen((doc) {
          if (!mounted) return;
          setState(() {
            _todaySubjects = StudyRecordRow.subjectsOf(doc.data())
              ..remove(SubjectShades.unassigned);
          });
        }, onError: (Object e) => debugPrint('今日の記録を読めませんでした: $e'));
  }

  // 日ごとの教科の時間（秒）。「指定なし」もふくめ、合計とそろえる
  // ・今日は、タイマーの今の値を使う（まだ保存されていない分は「指定なし」）
  // ・教科をえらばずに計った日は、ぜんぶ「指定なし」
  Map<String, Map<String, int>> get _dayParts {
    final now = DateTime.now();
    final todayKey = "${now.year}/${now.month}/${now.day}";

    final result = <String, Map<String, int>>{};
    final keys = {...studyRecords.keys, if (_includesToday) todayKey};

    for (final key in keys) {
      final isToday = key == todayKey;
      final total = isToday
          ? todayStudySeconds.value
          : (studyRecords[key] ?? 0);
      if (total <= 0) continue;

      final parts = Map<String, int>.of(
        isToday ? _todaySubjects : (studySubjects[key] ?? const {}),
      );
      final assigned = parts.values.fold<int>(0, (a, b) => a + b);
      if (total > assigned) parts[SubjectShades.unassigned] = total - assigned;
      result[key] = parts;
    }
    return result;
  }

  // 期間の、教科ごとの合計（秒）
  Map<String, int> _subjectTotals(Map<String, Map<String, int>> parts) {
    final totals = <String, int>{};
    for (final day in parts.values) {
      day.forEach((name, s) => totals[name] = (totals[name] ?? 0) + s);
    }
    return totals;
  }

  // 週・月・年を切りかえる
  void _changePeriod(int period) {
    if (period == selectedPeriod) return;

    setState(() {
      selectedPeriod = period;
      isLoadingPeriod = true;
      previousSeconds = null;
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
      previousSeconds = null;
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
    // 地はホームと同じ（DESIGN.md）
    final backgroundColor = HomeTone.bg(context);

    final cardColor = backgroundColor;

    final textColor = context.pal.text;

    final secondaryColor = context.pal.secondary;

    return ValueListenableBuilder<int>(
      valueListenable: todayStudySeconds,
      builder: (context, seconds, child) {
        final parts = _dayParts;
        final totals = _subjectTotals(parts);

        return Container(
          color: backgroundColor,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(17, 4, 17, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSummary(),

                // まとまりの間は、細い線で分ける（ホームと同じ）
                const SizedBox(height: 16),
                const HairDivider(),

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
                  dayParts: parts,
                  dayGoals: _goalsWithToday,
                  // 教科の記録がない期間は、一覧も区切り線も出さない
                  belowChart: totals.isEmpty
                      ? null
                      : SubjectTimeList(
                          totals: totals,
                          periodSeconds: _periodSeconds,
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // 日ごとの目標（秒）。今日は、ホームで決まっている今の目標
  Map<String, int> get _goalsWithToday {
    final now = DateTime.now();
    return {
      ...dayGoals,
      if (_includesToday)
        "${now.year}/${now.month}/${now.day}": (dailyTargetHours.value * 3600)
            .round(),
    };
  }

  // ==============================================================
  // いちばん上：期間の切りかえ、合計（教科の色の帯は、なくした。2026-12-11）
  // （案1「教科で積む」。2026-12-11 に決定）
  // ==============================================================
  Widget _buildSummary() {
    final p = context.pal;
    final unit = ["週", "月", "年"][selectedPeriod];

    return ValueListenableBuilder<bool>(
      valueListenable: todayStudyLoaded,
      builder: (context, todayLoaded, child) {
        final loaded = todayLoaded && !isLoadingPeriod;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [_periodTabs(), const Spacer(), _mover()]),
            const SizedBox(height: 10),
            Text(
              "${_includesToday ? "今" : "この"}$unitの合計",
              style: TextStyle(
                color: p.secondary,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 2),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: 10,
              children: [
                // 読みこみが終わるまでは、数字の代わりに「--」を出す
                Text.rich(
                  TextSpan(
                    // 数字は Roboto（みんなで使う部品）。読みこみ中の「--」も同じ大きさ
                    children: timeSpans(
                      loaded ? formatPeriodStudyTime(_periodSeconds) : "--",
                      numberSize: 46,
                      unitSize: 17,
                      color: p.text,
                      emptyColor: p.muted,
                      emptySize: 46,
                    ),
                  ),
                ),
                if (loaded && previousSeconds != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: _difference(),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }

  // 週・月・年（えらんでいるものに、ホームのタブと同じ濃い細い下線）
  Widget _periodTabs() {
    final p = context.pal;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, title) in ["週", "月", "年"].indexed)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _changePeriod(i),
            child: Padding(
              padding: EdgeInsets.fromLTRB(i == 0 ? 0 : 11, 10, 11, 6),
              child: Column(
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: selectedPeriod == i ? p.text : p.muted,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: 16,
                    height: 1.5,
                    color: selectedPeriod == i ? p.text : Colors.transparent,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  // 前・次の期間へ（まん中に、表示している期間）
  Widget _mover() {
    final unit = ["週", "月", "年"][selectedPeriod];

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _moveButton(AppIcons.caretLeft, "前の$unit", -1),
        Text(
          _periodDate,
          style: TextStyle(
            color: context.pal.text,
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
        _moveButton(AppIcons.caretRight, "次の$unit", 1),
      ],
    );
  }

  String get _periodDate {
    if (selectedPeriod == 1) {
      return "${selectedMonth.year}年${selectedMonth.month}月";
    }
    if (selectedPeriod == 2) return "$selectedYear年";

    final (start, end) = _periodRange;

    return "${formatDate(start)} 〜 ${formatDate(end)}";
  }

  // 前後の期間へ移る矢印
  Widget _moveButton(IconData icon, String tooltip, int step) {
    return IconButton(
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      icon: AppIcon(icon, size: 18),
      color: context.pal.secondary,
      disabledColor: context.pal.muted.withValues(alpha: 0.5),
      // 記録のない、先の週・月・年へは進めない
      onPressed: step > 0 && _includesToday ? null : () => _movePeriod(step),
    );
  }

  // 前の期間とくらべた差（今の期間なら、前の期間の同じ日までとくらべる）
  Widget _difference() {
    final p = context.pal;
    final name = ["先週", "先月", "去年"][selectedPeriod];
    final label = _includesToday ? "$nameの今ごろより" : "$nameより";
    final diff = _periodSeconds - previousSeconds!;

    final (IconData? icon, String text, Color color) = diff >= 60
        ? (AppIcons.trendUp, "$label ${_shortTime(diff)}多い", AppColors.green)
        : diff <= -60
        ? (AppIcons.trendDown, "$label ${_shortTime(-diff)}少ない", p.secondary)
        : (null, "$nameと同じくらい", p.secondary);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          AppIcon(icon, size: 16, color: color),
          const SizedBox(width: 3),
        ],
        Text(
          text,
          style: TextStyle(
            color: color,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  // 「1時間30分」「45分」（秒は出さない）
  String _shortTime(int seconds) {
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    if (h == 0) return "$m分";
    return m == 0 ? "$h時間" : "$h時間$m分";
  }
}
