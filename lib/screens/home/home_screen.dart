// ======================================================================
// 【画面】ホーム（下のタブ「ホーム」）
//
// 主なクラス: HomeScreen
// 開き方: main.dart の MainNavigationScreen
// ・見た目は Instagram・Threads に寄せる（白い地・黒い字・細い線のアイコン・細い区切り線）
// ・上部：日付と、壁紙・チャット・通知（未読の赤い点）のアイコン（壁紙は、景色を押しても変えられる）
// ・景色（街の灯り・写真）は横いっぱい・横長 1.91:1。上には字もアイコンも重ねない
// ・ホームだけの色は home_tone.dart（区切り線・灰色のボタンを少し濃く）
// ・景色の下に、教科の丸と学習タイマー（stopwatch_widget.dart）
// ・今日の目標：今日の学習・目標・達成率の3つの数字と、目標まで残り
// ・曜日ごとの目標（weekday_goal_button.dart）
// ・使うデータ: users, studyRecords, friend_requests, notifications
// ======================================================================

import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/time_spans.dart';
import 'package:study_support_app/services/study_timer_remote.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'dart:async';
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
import 'package:study_support_app/theme/home_tone.dart';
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // 地の色（Instagram と同じく、暗い画面ではほぼ黒）
    final bgColor = HomeTone.bg(context);

    final textColor = context.pal.text;

    final subTextColor = context.pal.secondary;

    final accentColor = AppColors.primary;

    final p = context.pal;

    // Instagram・Threads に寄せた形（2026-12-11 のお試し。前の形は ccaf160）
    // ・上の帯は白、黒い字。右に細い線のアイコンを、丸の背景なしで並べる
    // ・景色（街の灯り・写真）は、投稿の写真のように横いっぱいに出す
    // ・数字はプロフィールの「投稿・フォロワー」のように、太い数字と小さな名前
    // ・区切りは、箱ではなく細い線
    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        title: Text(
          getToday().split('年').last,
          // 文字を大きくする設定でも、右のアイコンにぶつからないよう 1.3倍まで
          textScaler: MediaQuery.textScalerOf(
            context,
          ).clamp(maxScaleFactor: 1.3),
          style: TextStyle(
            color: p.text,
            fontSize: 21,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          // 壁紙（景色を押しても変えられる）
          IconButton(
            tooltip: '壁紙',
            onPressed: () => showWallpaperSheet(context),
            icon: AppIcon(AppIcons.image, size: 25, color: p.text),
          ),
          ChatButton(color: p.text, badgeBorderColor: bgColor),
          NotificationBellButton(color: p.text, badgeBorderColor: bgColor),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ====================================================
            // 景色（投稿の写真のように、横いっぱい）
            // ・景色の上には、字もアイコンも重ねない（2026-12-11）
            // ・景色のしくみ（勉強した分だけ、灯りがともる・写真が見える）はそのまま
            // ・高さは、Instagram の横長の写真と同じ比率（1.91:1）で、機種で変えない
            // ・押すと、壁紙をえらぶ画面が出る
            // ====================================================
            Semantics(
              button: true,
              label: '壁紙を変える',
              child: GestureDetector(
                onTap: () => showWallpaperSheet(context),
                child: AspectRatio(
                  // 背の低いスマホ（高さ700未満）では、景色を少し低くして、
                  // 今日の数字まで最初の画面に入るようにする
                  aspectRatio: MediaQuery.sizeOf(context).height < 700
                      ? 2.3
                      : 1.91,
                  child: LayoutBuilder(
                    builder: (context, box) => HomeBackdrop(
                      // 街の高さは、景色の高さの6割くらい
                      cityHeight: (box.maxHeight * 0.62).clamp(
                        HomeCitySky.minCityHeight,
                        HomeCitySky.maxCityHeight,
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // ====================================================
            // 教科とタイマー（景色の下の、白い地の上）
            // ====================================================
            const Padding(
              padding: EdgeInsets.fromLTRB(17, 4, 17, 0),
              child: SubjectStoryHeader(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(17, 8, 17, 16),
              child: StopwatchWidget(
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
            ),

            Divider(height: 1, thickness: 0.5, color: HomeTone.line(context)),

            // ====================================================
            // 今日の目標（プロフィールの数字のような形）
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
                  minutes: ((targetHoursValue - targetHoursValue.floor()) * 60)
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
                      textColor: textColor,
                      subTextColor: subTextColor,
                      accentColor: accentColor,
                    );
                  },
                );
              },
            ),

            // 区切りは細い線（箱は使わない）
            Divider(height: 1, thickness: 0.5, color: HomeTone.line(context)),

            const Padding(
              padding: EdgeInsets.fromLTRB(17, 4, 17, 18),
              child: WeekdayGoalButton(),
            ),
          ],
        ),
      ),
    );
  }

  // ==============================================================
  // 今日の目標
  // ・上：3つの数字（今日・目標・達成）。太い数字の下に、小さな名前
  // ・下：ひとこと（太字は、残り時間や「達成」など大事なところだけ）
  // ==============================================================
  Widget _buildGoalCard({
    required Duration goalTime,
    required Duration studyTime,
    required double progress,
    required bool hasGoal,
    required Duration remainingTime,
    required bool isDark,
    required Color textColor,
    required Color subTextColor,
    required Color accentColor,
  }) {
    final achieved = hasGoal && remainingTime <= Duration.zero;
    final goalText = goalTime.inHours == 0
        ? "${goalTime.inMinutes}分"
        : _hoursMinutes(goalTime.inHours, goalTime.inMinutes % 60);

    // 1時間未満は秒まで（「30分45秒」）、1時間以上は秒を出さない（「2時間30分」）
    final studyText = formatStudyTime(studyTime.inSeconds);

    final hasPhoto = HomeWallpaper.path.value != null;

    // 下のひとこと（太字は、大事なところだけ）
    // ・目標がない日／まだ勉強していない日：ふつうの字だけ
    // ・勉強中：「目標まで あと **3分43秒**」
    // ・達成：「**今日の目標を達成**　街の灯りが全部つきました」
    final (String lead, String bold, String tail) caption = !hasGoal
        ? (
            hasPhoto
                ? "目標がない日は、2時間勉強すると、写真に全部色がつきます"
                : "目標がない日は、2時間勉強すると、街の灯りが全部つきます",
            "",
            "",
          )
        : achieved
        ? ("", "今日の目標を達成", hasPhoto ? "　写真に全部色がつきました" : "　街の灯りが全部つきました")
        : studyTime.inSeconds == 0
        ? (hasPhoto ? "勉強した分だけ、写真に色がついていきます" : "勉強した分だけ、街に灯りがともります", "", "")
        : ("目標まで あと ", formatRemainingTime(remainingTime.inSeconds), "");

    // 数字1つ分（太い数字と、下の小さな名前）
    Widget stat(String value, String label) {
      return Expanded(
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text.rich(
                TextSpan(
                  children: timeSpans(
                    value,
                    color: textColor,
                    numberSize: 20,
                    unitSize: 13,
                    // 「未設定」「–」は、数字より目立たない灰色
                    emptyColor: subTextColor,
                  ),
                ),
                maxLines: 1,
              ),
            ),
            const SizedBox(height: 1),
            Text(label, style: TextStyle(fontSize: 13, color: subTextColor)),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(17, 16, 17, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            // 下の名前の高さをそろえる（「未設定」は数字より小さいため）
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              stat(studyText, "今日の学習"),
              stat(hasGoal ? goalText : "未設定", "今日の目標"),
              // 切り捨てる（四捨五入だと、達成していないのに 100% になる）
              stat(hasGoal ? "${(progress * 100).floor()}%" : "–", "達成"),
            ],
          ),
          // 進み具合の線はやめた（景色・%・下のひとことで、もう伝わるため。2026-12-11）
          const SizedBox(height: 10),
          // 達成の前と後で高さを変えない（変わると、下の曜日の行が動くため）
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            // 上の3つの数字に合わせて、まん中にそろえる
            child: Align(
              alignment: Alignment.center,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (achieved) ...[
                    AppIcon(
                      AppIcons.checkCircle,
                      color: AppColors.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text.rich(
                      textAlign: TextAlign.center,
                      TextSpan(
                        children: [
                          TextSpan(text: caption.$1),
                          // 時間（「7分14秒」）は、上の数字と同じ Roboto。
                          // 「今日の目標を達成」のような文は、ふつうの太字
                          caption.$2.contains(RegExp(r'[0-9]'))
                              ? TextSpan(
                                  children: timeSpans(
                                    caption.$2,
                                    color: textColor,
                                    numberSize: 15,
                                    unitSize: 14,
                                  ),
                                )
                              : TextSpan(
                                  text: caption.$2,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                          TextSpan(text: caption.$3),
                        ],
                      ),
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.45,
                        color: textColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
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

      return _minutesSeconds(minutes, seconds);
    }

    // 1時間以上100時間未満 → 「2時間30分」（ちょうどなら「2時間」）
    final wholeHours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;

    return _hoursMinutes(wholeHours, minutes);
  }

  // 「2時間30分」。分が0なら「2時間」だけ（「2時間0分」とは書かない）
  String _hoursMinutes(int hours, int minutes) =>
      minutes == 0 ? "$hours時間" : "$hours時間$minutes分";

  // 「5分30秒」。1分未満なら「30秒」だけ（「0分30秒」とは書かない）
  String _minutesSeconds(int minutes, int seconds) =>
      minutes == 0 ? "$seconds秒" : "$minutes分$seconds秒";

  String formatRemainingTime(int remainingSeconds) {
    final hours = remainingSeconds ~/ 3600;
    final minutes = (remainingSeconds % 3600) ~/ 60;
    final seconds = remainingSeconds % 60;

    // 10分未満になったら秒まで表示
    if (remainingSeconds < 600) {
      return _minutesSeconds(minutes, seconds);
    }

    // 10分以上
    if (hours > 0) {
      return _hoursMinutes(hours, minutes);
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
