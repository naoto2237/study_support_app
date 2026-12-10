// ======================================================================
// 【画面】ホーム（下のタブ「ホーム」）
//
// 主なクラス: HomeScreen
// 開き方: main.dart の MainNavigationScreen
// ・上部：チャット・通知（未読の赤い点）のアイコン
// ・日付、学習タイマー（stopwatch_widget.dart）
// ・今日の目標：目標時間・達成率・今日の学習時間・目標まで残り
// ・曜日ごとの目標ボタン（weekday_goal_button.dart）
// ・使うデータ: users, studyRecords, friend_requests, notifications
// ======================================================================

import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:study_support_app/services/study_timer_remote.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'dart:async';
import 'package:google_fonts/google_fonts.dart';
import 'package:study_support_app/main.dart' as app; // ← 'app' という名前のあだ名を付ける
import 'package:study_support_app/screens/chat/chat_button.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:study_support_app/screens/home/weekday_goal_button.dart';
import 'package:study_support_app/screens/notification/notification_bell.dart';
import 'package:study_support_app/screens/home/home_backdrop.dart';
import 'package:study_support_app/screens/home/home_city_sky.dart';
import 'package:study_support_app/screens/home/stopwatch_widget.dart';
import 'package:study_support_app/screens/home/wallpaper_sheet.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/screens/home/subject_picker.dart';
import 'package:study_support_app/services/current_subject.dart';
import 'package:study_support_app/services/home_wallpaper.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  // 停止済みの学習時間（_day の日の分）
  Duration todayTotal = Duration.zero;

  // todayTotal が何日の分か（時刻は 0:00）
  DateTime _day = _dayOf(DateTime.now());

  // 次の 0:00 に日付の変わり目を確かめるためのタイマー
  Timer? _midnightTimer;

  static DateTime _dayOf(DateTime time) {
    return DateTime(time.year, time.month, time.day);
  }

  static String _dateIdOf(DateTime date) {
    return "${date.year.toString().padLeft(4, '0')}-"
        "${date.month.toString().padLeft(2, '0')}-"
        "${date.day.toString().padLeft(2, '0')}";
  }

  String getToday() {
    final now = DateTime.now();
    const weeks = ["月", "火", "水", "木", "金", "土", "日"];

    return "${now.year}年${now.month}月${now.day}日(${weeks[now.weekday - 1]})";
  }

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _loadTodayStudyTime();
    _loadTodayGoal();
    _scheduleMidnightCheck();

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) HomeWallpaper.load(uid);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _midnightTimer?.cancel();
    super.dispose();
  }

  // アプリに戻ってきたときも、日付が変わっていないか確かめる
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkDayChange();
    }
  }

  // 次の 0:00（少しあと）に、日付の変わり目を確かめる
  void _scheduleMidnightCheck() {
    _midnightTimer?.cancel();

    final now = DateTime.now();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1);

    _midnightTimer = Timer(
      nextMidnight.difference(now) + const Duration(seconds: 1),
      () {
        _checkDayChange();
        _scheduleMidnightCheck();
      },
    );
  }

  // ==============================================================
  // 日付が変わったら、今日の学習時間を 0 に戻す
  // ==============================================================
  void _checkDayChange() {
    final today = _dayOf(DateTime.now());

    if (today == _day) return;

    _day = today;

    if (mounted) {
      setState(() {
        // 新しい日の分は、まだ保存されていないので 0 から
        todayTotal = Duration.zero;
      });
    }

    app.todayStudySeconds.value = 0;

    // 学習記録の画面などに、日付が変わったことを知らせる
    app.currentDay.value = today;

    // 新しい日の記録（別の端末で保存した分など）と、その曜日の目標を読み直す
    _loadTodayStudyTime();
    _loadTodayGoal();
  }

  // 今回の計測（sessionTime）のうち、今日（0:00 より後）にあたる時間
  Duration _todayPartOf(Duration sessionTime) {
    final now = DateTime.now();
    final sinceMidnight = now.difference(_dayOf(now));

    return sessionTime < sinceMidnight ? sessionTime : sinceMidnight;
  }

  Future<void> _loadTodayGoal() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) return;

    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();

    final data = doc.data();

    final goaltime = data?['goaltime'] as Map<String, dynamic>?;

    // 目標を決めていない人（前の人の目標を残さない）
    if (goaltime == null) {
      app.dailyTargetHours.value = 0;
      return;
    }

    const weekdayKeys = [
      'monday',
      'tuesday',
      'wednesday',
      'thursday',
      'friday',
      'saturday',
      'sunday',
    ];

    final todayKey = weekdayKeys[DateTime.now().weekday - 1];

    final minutes = (goaltime[todayKey] as num?)?.toInt() ?? 0;

    app.dailyTargetHours.value = minutes / 60.0;
  }

  Future<void> _loadTodayStudyTime() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      app.todayStudyLoaded.value = true;
      return;
    }

    // 読み込みを始めたときの日付
    final day = _day;
    final dateId = _dateIdOf(day);

    final DocumentSnapshot<Map<String, dynamic>> doc;

    try {
      doc = await FirebaseFirestore.instance
          .collection("users")
          .doc(user.uid)
          .collection("studyRecords")
          .doc(dateId)
          .get();
    } catch (e) {
      debugPrint("今日の学習時間の読み込みに失敗しました: $e");
      // 読めなくても、いつまでも「-」のままにはしない
      app.todayStudyLoaded.value = true;
      return;
    }

    if (!mounted) return;

    // 読み込んでいるあいだに日付が変わっていたら、古い日の値は使わない
    if (day != _day) return;

    if (doc.exists) {
      final data = doc.data();

      final savedSeconds = (data?["studyTime"] as num?)?.toInt() ?? 0;

      setState(() {
        todayTotal = Duration(seconds: savedSeconds);
      });

      app.todayStudySeconds.value = savedSeconds;
    } else if (!StudyTimerRemote.isRunning.value) {
      // 今日の記録がない人（前の人の時間を残さない）
      app.todayStudySeconds.value = 0;
    }

    // 学習記録の画面に、今日の時間が正しい値になったことを知らせる
    app.todayStudyLoaded.value = true;
  }

  // ==============================================================
  // 画面に収まらないときは、その分だけ街の景色を低くする
  // （それでも収まらない小さい画面では、スクロールする）
  // ==============================================================
  double _cityHeight = HomeCitySky.maxCityHeight;

  // 画面の大きさと文字の大きさ（変わったら、街の高さを決めなおす）
  Size? _screenSize;
  double? _textScale;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final size = MediaQuery.sizeOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(10);
    if (size == _screenSize && textScale == _textScale) return;

    _screenSize = size;
    _textScale = textScale;
    _cityHeight = HomeCitySky.maxCityHeight;
  }

  bool _fitCity(ScrollMetricsNotification notification) {
    final over = notification.metrics.maxScrollExtent;

    // 中のタイマー（横にめくる）は数えない
    if (notification.depth != 0 || over <= 0) return false;

    // ほかのタブでキーボードが出て、画面が縮んでいるだけのとき
    if (View.of(context).viewInsets.bottom > 0) return false;

    final height = (_cityHeight - over).clamp(
      HomeCitySky.minCityHeight,
      HomeCitySky.maxCityHeight,
    );
    if (height != _cityHeight) {
      setState(() => _cityHeight = height);
    }

    return false;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bgColor = context.pal.card;

    final cardColor = context.pal.card;

    final textColor = isDark ? Colors.white : Colors.black87;

    final divColor2 = isDark ? Colors.grey.shade800 : AppColors.border;

    final subTextColor = isDark ? Colors.white60 : Colors.black54;

    final borderColor = divColor2;

    final accentColor = AppColors.primary;

    return Scaffold(
      backgroundColor: bgColor,

      // 上の帯（AppBar）は置かず、青い背景を画面のいちばん上まで広げる
      // （時計などの文字は白）
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
        ),
        child: NotificationListener<ScrollMetricsNotification>(
          onNotification: _fitCity,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ====================================================
                // 青い背景：日付・教科・タイマー
                // ====================================================
                HomeBackdrop(
                  cityHeight: _cityHeight,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      17,
                      // アイコンの高さを、ほかの画面の上の帯とそろえる
                      MediaQuery.paddingOf(context).top + 4,
                      17,
                      14,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 右はしから7の位置（ほかの画面のアイコンと同じ）
                        Transform.translate(
                          offset: const Offset(10, 0),
                          child: Row(
                            children: [
                              Expanded(
                                child: Transform.translate(
                                  offset: const Offset(-10, 0),
                                  child: Text(
                                    getToday().split('年').last,
                                    style: const TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: '壁紙',
                                onPressed: () => showWallpaperSheet(context),
                                icon: const AppIcon(
                                  AppIcons.image,
                                  size: 25,
                                  color: Colors.white,
                                ),
                              ),
                              ChatButton(badgeBorderColor: AppColors.primary),
                              NotificationBellButton(
                                badgeBorderColor: AppColors.primary,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        // 今から勉強する教科（タイマーの時間を、この教科の時間としても記録する）
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: SubjectPicker(onSky: true),
                        ),
                        const SizedBox(height: 10),
                        StopwatchWidget(
                          onSaveStudyTime: saveStudyTime,

                          // タイマー動作中の画面表示だけ更新
                          // （0時をまたいだときは、0時より後の分だけを今日に数える）
                          onTick: (sessionTime) {
                            _checkDayChange();

                            app.todayStudySeconds.value =
                                todayTotal.inSeconds +
                                _todayPartOf(sessionTime).inSeconds;
                          },

                          // 停止・リセットして保存したあと
                          // （今日の分は saveStudyTime で todayTotal に足してある）
                          onStop: (sessionTime) {
                            setState(() {});

                            app.todayStudySeconds.value = todayTotal.inSeconds;
                          },
                        ),
                      ],
                    ),
                  ),
                ),

                // 今日の学習時間と目標
                Padding(
                  padding: const EdgeInsets.fromLTRB(17, 20, 17, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // ====================================================
                      // 今日の目標
                      // ====================================================
                      ListenableBuilder(
                        listenable: Listenable.merge([
                          app.dailyTargetHours,
                          HomeWallpaper.path,
                        ]),

                        builder: (context, child) {
                          final targetHoursValue = app.dailyTargetHours.value;
                          final goalTime = Duration(
                            hours: targetHoursValue.floor(),
                            minutes:
                                ((targetHoursValue - targetHoursValue.floor()) *
                                        60)
                                    .round(),
                          );

                          // ------------------------------------------------
                          // 今日の学習時間をリアルタイム監視
                          // ------------------------------------------------
                          return ValueListenableBuilder<int>(
                            valueListenable: app.todayStudySeconds,

                            builder: (context, studySeconds, child) {
                              final studyTime = Duration(seconds: studySeconds);

                              // 達成率
                              final progress = goalTime.inSeconds > 0
                                  ? studySeconds / goalTime.inSeconds
                                  : 0.0;

                              // 残り時間
                              final hasGoal = goalTime.inSeconds > 0;

                              final remainingTime = goalTime - studyTime;

                              return _buildGoalCard(
                                goalTime: goalTime,
                                studyTime: studyTime,
                                progress: progress,
                                hasGoal: hasGoal,
                                remainingTime: remainingTime,
                                isDark: isDark,
                                cardColor: cardColor,
                                textColor: textColor,
                                subTextColor: subTextColor,
                                borderColor: borderColor,
                                accentColor: accentColor,
                              );
                            },
                          );
                        },
                      ),
                      const SizedBox(height: 20),

                      const WeekdayGoalButton(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==============================================================
  // 今日の目標カード（左：達成率の円、右：目標時間、下：2つのタイル）
  // ==============================================================
  Widget _buildGoalCard({
    required Duration goalTime,
    required Duration studyTime,
    required double progress,
    required bool hasGoal,
    required Duration remainingTime,
    required bool isDark,
    required Color cardColor,
    required Color textColor,
    required Color subTextColor,
    required Color borderColor,
    required Color accentColor,
  }) {
    final achieved = hasGoal && remainingTime <= Duration.zero;
    final goalText = goalTime.inHours == 0
        ? "${goalTime.inMinutes}分"
        : "${goalTime.inHours}時間${goalTime.inMinutes % 60}分";

    // 1時間未満は秒まで（「30分45秒」）、1時間以上は秒を出さない（「2時間30分」）
    final studyText = formatStudyTime(studyTime.inSeconds);

    final hasPhoto = HomeWallpaper.path.value != null;

    final status = !hasGoal
        ? (hasPhoto ? "目標を決めると、写真で進み具合がわかります" : "目標を決めると、街の灯りで進み具合がわかります")
        : achieved
        ? (hasPhoto ? "写真が完成しました" : "街の灯りが全部つきました")
        : studyTime.inSeconds == 0
        ? (hasPhoto ? "勉強した分だけ、写真が見えてきます" : "勉強した分だけ、街に灯りがともります")
        : "目標まで残り ${formatRemainingTime(remainingTime.inSeconds)}";

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            // 今日の学習時間（いちばん大きく）
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "今日の学習時間",
                    style: TextStyle(fontSize: 13, color: subTextColor),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text.rich(
                      TextSpan(
                        children: _buildTimeSpans(
                          studyText,
                          textColor,
                          numberSize: 38,
                          unitSize: 15,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            // 今日の目標
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  "今日の目標",
                  style: TextStyle(fontSize: 13, color: subTextColor),
                ),
                const SizedBox(height: 4),
                hasGoal
                    ? Text.rich(
                        TextSpan(
                          children: _buildTimeSpans(goalText, textColor),
                        ),
                      )
                    : Text(
                        "未設定",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                const SizedBox(height: 8),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        // 達成率の線
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: progress.clamp(0.0, 1.0),
            minHeight: 8,
            color: accentColor,
            backgroundColor: isDark
                ? Colors.grey.shade800
                : AppColors.primaryTrack,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            if (achieved) ...[
              AppIcon(
                AppIcons.checkCircleFill,
                color: AppColors.primary,
                size: 24,
              ),
              const SizedBox(width: 8),
            ],
            // 達成の前と後で高さを変えない（変わると、上の景色や写真が動くため）
            Expanded(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 46),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: achieved
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "今日の目標を達成",
                              style: TextStyle(
                                fontSize: 18,
                                color: context.pal.primaryText,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              status,
                              style: TextStyle(
                                fontSize: 13,
                                color: subTextColor,
                              ),
                            ),
                          ],
                        )
                      : Text(
                          status,
                          style: TextStyle(fontSize: 13, color: subTextColor),
                        ),
                ),
              ),
            ),
            if (hasGoal)
              Text(
                // 切り捨てる（四捨五入だと、達成していないのに 100% になる）
                "${(progress * 100).floor()}%",
                style: GoogleFonts.outfit(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: textColor,
                ),
              ),
          ],
        ),
      ],
    );
  }

  List<TextSpan> _buildTimeSpans(
    String value,
    Color color, {
    double numberSize = 20,
    double unitSize = 12,
  }) {
    final spans = <TextSpan>[];
    final regex = RegExp(r'(\d+(?:\.\d+)?)(時間|分|秒)');
    final matches = regex.allMatches(value);

    if (matches.isNotEmpty) {
      for (final match in matches) {
        final number = match.group(1)!;
        final unit = match.group(2)!;

        // 数字 → Roboto・25px
        spans.add(
          TextSpan(
            text: number,
            style: GoogleFonts.outfit(
              color: color,
              fontSize: numberSize,
              fontWeight: FontWeight.w600,
            ),
          ),
        );

        // 単位 → 14px
        spans.add(
          TextSpan(
            text: unit,
            style: TextStyle(
              color: color,
              fontSize: unitSize,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
      }

      return spans;
    }

    return [
      TextSpan(
        text: value,
        style: GoogleFonts.outfit(
          color: color,
          fontSize: numberSize,
          fontWeight: FontWeight.w600,
        ),
      ),
    ];
  }

  String formatStudyTime(int totalSeconds) {
    // 100時間以上 → 「123.8時間」
    if (totalSeconds >= 100 * 3600) {
      final tenthsOfHour = (totalSeconds * 10) ~/ 3600;

      final wholeHours = tenthsOfHour ~/ 10;
      final decimal = tenthsOfHour % 10;

      return "$wholeHours.$decimal時間";
    }

    // 1時間未満 → 「30分45秒」
    if (totalSeconds < 3600) {
      final minutes = totalSeconds ~/ 60;
      final seconds = totalSeconds % 60;

      return "$minutes分$seconds秒";
    }

    // 1時間以上100時間未満 → 「2時間30分」
    final wholeHours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;

    return "$wholeHours時間$minutes分";
  }

  String formatRemainingTime(int remainingSeconds) {
    final hours = remainingSeconds ~/ 3600;
    final minutes = (remainingSeconds % 3600) ~/ 60;
    final seconds = remainingSeconds % 60;

    // 10分未満になったら秒まで表示
    if (remainingSeconds < 600) {
      return "$minutes分$seconds秒";
    }

    // 10分以上
    if (hours > 0) {
      return "$hours時間$minutes分";
    }

    return "$minutes分";
  }

  // ==============================================================
  // 学習時間の保存
  //
  // start: 今回の計測を始めた時刻、seconds: 今回の計測の秒
  // 0時をまたいだときは、0時で区切って、それぞれの日の記録に分けて足す
  // （例：23:00～1:00 の2時間 → 前の日に1時間、次の日に1時間）
  // ==============================================================
  Future<void> saveStudyTime(DateTime start, int seconds) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null || seconds <= 0) return;

    // ------------------------------------------------------------
    // 日ごとの秒に分ける
    // ------------------------------------------------------------
    final parts = <String, int>{};

    DateTime cursor = start;
    int remaining = seconds;

    while (remaining > 0) {
      final nextMidnight = DateTime(cursor.year, cursor.month, cursor.day + 1);

      // この日のうちに入る秒
      final available = nextMidnight.difference(cursor).inSeconds;
      final take = remaining < available ? remaining : available;

      if (take > 0) {
        final dateId = _dateIdOf(cursor);
        parts[dateId] = (parts[dateId] ?? 0) + take;
        remaining -= take;
      }

      cursor = nextMidnight;
    }

    // ------------------------------------------------------------
    // その日の学習時間に足す（まとめて1回で書き込む）
    // ------------------------------------------------------------
    final records = FirebaseFirestore.instance
        .collection("users")
        .doc(user.uid)
        .collection("studyRecords");

    final batch = FirebaseFirestore.instance.batch();

    // えらんでいる教科（タイマーの上でえらぶ。えらんでいなければ、合計だけ足す）
    final subject = CurrentSubject.value.value;

    parts.forEach((dateId, partSeconds) {
      batch.set(records.doc(dateId), {
        "studyTime": FieldValue.increment(partSeconds),
        "date": dateId,
        "updatedAt": FieldValue.serverTimestamp(),
        // 教科ごとの時間（例：subjects.数学 に足す）
        if (subject != null)
          "subjects": {subject: FieldValue.increment(partSeconds)},
      }, SetOptions(merge: true));
    });

    // 終わるのを待たない。通信がないときは、つながるまで待ち続けてしまい、
    // タイマーの「計測中」の印が消えずに、同じ時間を二重に数えるため。
    // （書き込みはスマホの中に残り、つながったときに自動で送られる）
    unawaited(
      batch.commit().catchError((Object e) {
        debugPrint('学習時間の保存に失敗しました: $e');
      }),
    );

    // ------------------------------------------------------------
    // 今日の分だけ、停止済みの学習時間に足す
    // ------------------------------------------------------------
    _checkDayChange();

    final todaySeconds = parts[_dateIdOf(_day)] ?? 0;

    if (mounted) {
      setState(() {
        todayTotal += Duration(seconds: todaySeconds);
      });
    } else {
      todayTotal += Duration(seconds: todaySeconds);
    }
  }
}
