// ======================================================================
// 【部品】学習時間の比較（週／月／年。合計の横の棒・差と、棒グラフ）
//
// 主なクラス: ComparisonChartSection
// ・「あなた」と「全体平均」の学習時間を、棒を2本ならべて比べる
// ・週：月曜～日曜の日ごと／月：カレンダーの週ごと／年：月ごと
// ・「<」「>」で前・次の週（月・年）へ動かせる（学習記録の推移と同じ。_offset）
// ・全体平均 ＝ その日（週・月）の全員の学習時間の合計 ÷ 全体のユーザー数
//   （勉強しなかった人も0時間として平均に入れる）
// ・特定のユーザーでは、全体平均の代わりに選んだ相手（partner）の棒を出す
//   （相手の今日の分は、相手のアプリが保存した値）
// ・あなたの今日の分は、タイマーの今の値（todayStudySeconds）を使う
// ・記録は「比較する」を押したときに読む
// ・見た目は「自分の記録」のグラフ（study_time_chart_section.dart）とそろえる
// ・使うデータ: users, users/{uid}/studyRecords
// ・旧ファイル名: comparison_screen3.dart
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:study_support_app/main.dart' show todayStudySeconds;
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/empty_message.dart';
import 'package:study_support_app/screens/record/chart_tooltip_layout.dart';
import 'package:study_support_app/screens/record/comparison/compare_user_picker.dart';

class ComparisonChartSection extends StatefulWidget {
  final int totalSeconds;
  final String comparisonTarget;

  // 特定のユーザーで比べる相手（まだ選んでいないときは null）
  final ComparePartner? partner;

  // 「比較する」を押したか（押すまでは、グラフの代わりに案内を出す）
  final bool isCompared;

  // 全体のユーザーの絞り込み（学年・職種／学習目標。指定しないときは null）
  final String? grade;
  final String? goal;

  const ComparisonChartSection({
    super.key,
    required this.totalSeconds,
    required this.comparisonTarget,
    required this.isCompared,
    this.partner,
    this.grade,
    this.goal,
  });

  @override
  State<ComparisonChartSection> createState() => _ComparisonChartSectionState();
}

// グラフの棒1本ぶん（1日・1週・1か月）
class _Bucket {
  final String label;
  final List<DateTime> days;

  const _Bucket(this.label, this.days);
}

class _ComparisonChartSectionState extends State<ComparisonChartSection> {
  // 0:週、1:月、2:年
  int selectedPeriod = 0;

  // タップしている棒の組の番号（タップしていないときは -1）
  int _touchedIndex = -1;

  // 押している位置（グラフの中の座標）。指を離すと null
  Offset? _touchPosition;

  // 左の目盛り（数字と単位）の幅
  // グラフの部品が教えてくる「押した位置」は、この幅を除いた場所から数えた値なので、
  // 吹き出しを置くときはこの幅を足す
  static const double _leftAxisWidth = 36;

  bool isLoading = false;
  bool hasError = false;

  // 自分の記録（"2026-11-12" → 秒）
  final Map<String, int> myRecords = {};

  // 全員の記録の合計（"2026-11-12" → 全員ぶんの秒の合計）
  final Map<String, int> allUsersTotals = {};

  // ユーザーごとの記録（uid → "2026-11-12" → 秒）。選んだ相手の棒に使う
  final Map<String, Map<String, int>> recordsByUser = {};

  // 学習記録を非公開にしている人（自分はのぞく）
  final Set<String> _privateUids = {};

  // 何回目の読みこみか（続けて押したとき、古い結果を捨てるため）
  int _loadCount = 0;

  // 全体のユーザー数（平均の割る数）
  int userCount = 0;

  static const _weekdays = ["月", "火", "水", "木", "金", "土", "日"];

  // 全体平均の棒の色（明るい画面では、白の上でも見える濃さの灰色）
  static Color get _averageColor =>
      AppColors.isDark ? const Color(0xFFBDBDBD) : const Color(0xFF8E959C);

  bool get _showAverage => widget.comparisonTarget == "全体のユーザー";

  // あなたの横に並べる相手（全体平均か、選んだ相手）がいるか
  bool get _showOther => _showAverage || widget.partner != null;

  // 相手の呼び名（凡例・吹き出しに出す）
  String get _otherLabel {
    if (!_showAverage) return widget.partner!.name;
    // 絞り込んでいるときは「高校2年・大学受験の平均」
    final filters = [?widget.grade, ?widget.goal];
    return filters.isEmpty ? "全体平均" : "${filters.join("・")}の平均";
  }

  @override
  void initState() {
    super.initState();
    if (widget.isCompared) _loadRecords();
  }

  @override
  void didUpdateWidget(covariant ComparisonChartSection oldWidget) {
    super.didUpdateWidget(oldWidget);

    // はじめて「比較する」を押したときと、相手や絞り込みを変えて押したときに読む
    if (widget.isCompared &&
        (!oldWidget.isCompared ||
            oldWidget.comparisonTarget != widget.comparisonTarget ||
            oldWidget.partner?.uid != widget.partner?.uid ||
            oldWidget.grade != widget.grade ||
            oldWidget.goal != widget.goal)) {
      _loadRecords();
    }
  }

  // ==============================================================
  // 記録の読み込み（全員ぶん。グラフの期間を変えても読み直さない）
  // ==============================================================

  Future<void> _loadRecords() async {
    final load = ++_loadCount;
    setState(() => isLoading = true);

    try {
      final myUid = FirebaseAuth.instance.currentUser?.uid;

      final usersSnapshot = await FirebaseFirestore.instance
          .collection("users")
          .get();

      // 学習記録を非公開にしている人（自分はのぞく）の記録は、ルールで読めないので読まない
      // （1人分の棒にも、全体平均にも入れない）
      final readableUsers = usersSnapshot.docs
          .where(
            (userDoc) =>
                userDoc.id == myUid || userDoc.data()["isPublic"] != false,
          )
          .toList();

      // ユーザーごとの記録を、まとめて読み込む
      final recordSnapshots = await Future.wait(
        readableUsers.map((userDoc) {
          return FirebaseFirestore.instance
              .collection("users")
              .doc(userDoc.id)
              .collection("studyRecords")
              .get();
        }),
      );

      // 読んでいる間に、条件を変えて押しなおされたら、この結果は使わない
      if (!mounted || load != _loadCount) return;

      _privateUids
        ..clear()
        ..addAll(
          usersSnapshot.docs
              .where((d) => d.id != myUid && d.data()["isPublic"] == false)
              .map((d) => d.id),
        );

      myRecords.clear();
      allUsersTotals.clear();
      recordsByUser.clear();

      // 学年・目標で絞り込んでいるときは、合う人だけを全体平均に入れる
      bool matches(Map<String, dynamic> data) {
        if (widget.grade != null && data["grade"] != widget.grade) return false;
        if (widget.goal != null && data["goal"] != widget.goal) return false;
        return true;
      }

      int averageCount = 0;

      for (int i = 0; i < readableUsers.length; i++) {
        final uid = readableUsers[i].id;
        final inAverage = matches(readableUsers[i].data());
        if (inAverage) averageCount++;

        for (final recordDoc in recordSnapshots[i].docs) {
          final seconds = (recordDoc.data()["studyTime"] as num?)?.toInt() ?? 0;

          if (inAverage) {
            allUsersTotals[recordDoc.id] =
                (allUsersTotals[recordDoc.id] ?? 0) + seconds;
          }

          recordsByUser.putIfAbsent(uid, () => {})[recordDoc.id] = seconds;

          if (uid == myUid) {
            myRecords[recordDoc.id] = seconds;
          }
        }
      }

      if (!mounted) return;

      setState(() {
        // 平均に入れた人数（非公開の人と、絞り込みに合わない人はのぞく）
        userCount = averageCount;
        isLoading = false;
        hasError = false;
      });
    } catch (e) {
      debugPrint("比較グラフの記録の取得に失敗しました: $e");

      if (!mounted || load != _loadCount) return;

      setState(() {
        isLoading = false;
        hasError = true;
      });
    }
  }

  // ==============================================================
  // 期間と棒の分け方
  // ==============================================================

  // 矢印で動かした数（0：今の期間、-1：1つ前、1：1つ後）
  int _offset = 0;

  // 表示している期間の基準の日（週は今日から _offset 週ずらした日、月・年はその月・年の1日）
  DateTime get _anchor {
    final today = _today;

    if (selectedPeriod == 0) {
      return DateTime(today.year, today.month, today.day + 7 * _offset);
    }

    if (selectedPeriod == 1) {
      return DateTime(today.year, today.month + _offset, 1);
    }

    return DateTime(today.year + _offset, 1, 1);
  }

  DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  String _dateId(DateTime date) {
    return "${date.year.toString().padLeft(4, '0')}-"
        "${date.month.toString().padLeft(2, '0')}-"
        "${date.day.toString().padLeft(2, '0')}";
  }

  List<DateTime> _daysBetween(DateTime start, DateTime end) {
    final days = <DateTime>[];

    for (
      DateTime d = start;
      !d.isAfter(end);
      d = DateTime(d.year, d.month, d.day + 1)
    ) {
      days.add(d);
    }

    return days;
  }

  List<_Bucket> _buckets() {
    // 表示している期間の基準の日（矢印で前後に動かす。今の期間は今日）
    final today = _anchor;

    // 週：今週の月曜～日曜を1日ずつ
    if (selectedPeriod == 0) {
      final monday = today.subtract(Duration(days: today.weekday - 1));

      return List.generate(7, (i) {
        final date = DateTime(monday.year, monday.month, monday.day + i);

        return _Bucket(
          "${_weekdays[date.weekday - 1]}\n${date.month}/${date.day}",
          [date],
        );
      });
    }

    // 月：今月をカレンダーの週（月曜はじまり）ごと
    if (selectedPeriod == 1) {
      final firstDay = DateTime(today.year, today.month, 1);
      final lastDay = DateTime(today.year, today.month + 1, 0);

      DateTime weekStart = firstDay.subtract(
        Duration(days: firstDay.weekday - 1),
      );

      final buckets = <_Bucket>[];
      int weekNumber = 1;

      while (!weekStart.isAfter(lastDay)) {
        final weekEnd = DateTime(
          weekStart.year,
          weekStart.month,
          weekStart.day + 6,
        );

        // 今月の日だけ
        final days = _daysBetween(
          weekStart.isBefore(firstDay) ? firstDay : weekStart,
          weekEnd.isAfter(lastDay) ? lastDay : weekEnd,
        );

        buckets.add(_Bucket("$weekNumber週目", days));

        weekNumber++;
        weekStart = DateTime(
          weekStart.year,
          weekStart.month,
          weekStart.day + 7,
        );
      }

      return buckets;
    }

    // 年：今年を月ごと
    return List.generate(12, (i) {
      final month = i + 1;

      return _Bucket(
        "$month月",
        _daysBetween(
          DateTime(today.year, month, 1),
          DateTime(today.year, month + 1, 0),
        ),
      );
    });
  }

  // 今日をふくむ棒の番号
  int _currentIndex(List<_Bucket> buckets) {
    final today = _today;

    for (int i = 0; i < buckets.length; i++) {
      if (buckets[i].days.any((d) => d == today)) return i;
    }

    return -1;
  }

  String _periodDateText() {
    final today = _anchor;

    if (selectedPeriod == 0) {
      final monday = today.subtract(Duration(days: today.weekday - 1));
      final sunday = monday.add(const Duration(days: 6));

      return "${monday.month}/${monday.day} - ${sunday.month}/${sunday.day}";
    }

    if (selectedPeriod == 1) {
      return "${today.year}年${today.month}月";
    }

    return "${today.year}年";
  }

  // ==============================================================
  // 秒の集計
  // ==============================================================

  // あなたの秒（今日の分は、タイマーの今の値）
  int _mySeconds(List<DateTime> days, int todaySeconds) {
    final today = _today;
    int total = 0;

    for (final day in days) {
      total += day == today ? todaySeconds : (myRecords[_dateId(day)] ?? 0);
    }

    return total;
  }

  // 全体平均の秒
  int _averageSeconds(List<DateTime> days) {
    if (userCount == 0) return 0;

    int total = 0;

    for (final day in days) {
      total += allUsersTotals[_dateId(day)] ?? 0;
    }

    return total ~/ userCount;
  }

  // 相手の秒（全体平均か、選んだ相手の保存ずみの記録）
  int _otherSeconds(List<DateTime> days) {
    if (_showAverage) return _averageSeconds(days);

    final records = recordsByUser[widget.partner?.uid] ?? const {};
    int total = 0;

    for (final day in days) {
      total += records[_dateId(day)] ?? 0;
    }

    return total;
  }

  // 吹き出し用：1時間未満は秒まで（「15分27秒」）、1時間以上は分まで（「1時間5分」）
  String _formatTooltipTime(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final remainingSeconds = seconds % 60;

    if (hours > 0) {
      return minutes > 0 ? "$hours時間$minutes分" : "$hours時間";
    }

    if (minutes > 0) {
      return "$minutes分$remainingSeconds秒";
    }

    return "$remainingSeconds秒";
  }

  // 吹き出し用：相手との差（「平均より 10分12秒 多い」「相手より 5分 少ない」など）
  String _differenceText(int mine, int average) {
    final diff = mine - average;
    final who = _showAverage ? "平均" : "相手";

    if (diff == 0) return "$whoと同じ";

    final text = _formatTooltipTime(diff.abs());

    return diff > 0 ? "$whoより $text 多い" : "$whoより $text 少ない";
  }

  // 期間の合計：上の「学習時間の比較」や学習記録のサマリーと同じ書き方
  // 1時間未満は秒まで（「9分35秒」）、100時間未満は「3時間12分」、100時間以上は「120.5時間」
  String _formatSeconds(int seconds) {
    if (seconds >= 100 * 3600) {
      final tenthsOfHour = (seconds * 10) ~/ 3600;
      return "${tenthsOfHour ~/ 10}.${tenthsOfHour % 10}時間";
    }

    if (seconds < 3600) {
      return "${seconds ~/ 60}分${seconds % 60}秒";
    }

    return "${seconds ~/ 3600}時間${(seconds % 3600) ~/ 60}分";
  }

  // ==============================================================
  // build
  // ==============================================================

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final cardColor = context.pal.card;

    final textColor = isDark ? Colors.white : Colors.black87;

    final secondaryColor = isDark ? Colors.white70 : Colors.black54;

    // 「比較する」を押すまでは、案内だけを出す
    if (!widget.isCompared) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 36),
        child: EmptyMessage(
          icon: AppIcons.chartBar,
          text: "「比較する」を押すと、ここに結果が出ます",
        ),
      );
    }

    final partner = widget.partner;
    if (!isLoading &&
        !hasError &&
        !_showAverage &&
        _privateUids.contains(partner?.uid)) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 36),
        child: EmptyMessage(
          icon: AppIcons.lock,
          text: "${partner!.name}さんは、学習記録を非公開にしています",
        ),
      );
    }

    return Column(
      children: [
        _card(
          cardColor,
          isDark,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "学習時間の比較",
                style: TextStyle(
                  color: textColor,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 14),

              _buildPeriodSelector(textColor, isDark),

              const SizedBox(height: 4),

              // ------------------------------------------------------
              // 前・次の期間へ（「学習記録の推移」と同じ形）
              // ------------------------------------------------------
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    onPressed: () => setState(() {
                      _offset--;
                      _touchedIndex = -1;
                    }),
                    icon: AppIcon(AppIcons.caretLeft, color: textColor),
                  ),
                  Text(
                    _periodDateText(),
                    style: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  IconButton(
                    // 記録のない、先の期間へは進めない
                    onPressed: _offset >= 0
                        ? null
                        : () => setState(() {
                            _offset++;
                            _touchedIndex = -1;
                          }),
                    color: textColor,
                    disabledColor: textColor.withValues(alpha: 0.35),
                    icon: const AppIcon(AppIcons.caretRight),
                  ),
                ],
              ),

              const SizedBox(height: 8),

              if (isLoading)
                const SizedBox(
                  height: 300,
                  child: Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else if (hasError)
                SizedBox(
                  height: 300,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const EmptyMessage(
                        icon: AppIcons.cloudSlash,
                        text: "記録を読み込めませんでした",
                        subText: "通信の状態を確かめてください",
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _loadRecords,
                        child: const Text("もう一度読み込む"),
                      ),
                    ],
                  ),
                )
              else
                // 今日の学習時間が変わるたびに描き直す
                ValueListenableBuilder<int>(
                  valueListenable: todayStudySeconds,
                  builder: (context, todaySeconds, child) {
                    return _buildChartArea(
                      todaySeconds,
                      textColor,
                      secondaryColor,
                      isDark,
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildChartArea(
    int todaySeconds,
    Color textColor,
    Color secondaryColor,
    bool isDark,
  ) {
    final buckets = _buckets();

    final mySeconds = buckets
        .map((b) => _mySeconds(b.days, todaySeconds))
        .toList();

    final averageSeconds = buckets.map((b) => _otherSeconds(b.days)).toList();

    // 期間の合計（平均は、日ごとではなく合計から出す。切り捨てのずれをなくすため）
    final days = [for (final b in buckets) ...b.days];
    final myTotal = _mySeconds(days, todaySeconds);
    final otherTotal = _otherSeconds(days);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildVersus(myTotal, otherTotal, textColor, secondaryColor, isDark),

        const SizedBox(height: 24),

        // ------------------------------------------------------
        // 凡例
        // ------------------------------------------------------
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            _legend(AppColors.primary, "あなた", secondaryColor),
            if (_showOther) ...[
              const SizedBox(width: 14),
              Flexible(
                child: _legend(
                  isDark ? Colors.white38 : _averageColor,
                  _otherLabel,
                  secondaryColor,
                ),
              ),
            ],
          ],
        ),

        const SizedBox(height: 10),

        SizedBox(
          height: 240,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              BarChart(
                _createChart(buckets, mySeconds, averageSeconds, isDark),
              ),

              // 押している間だけ、押した位置の少し上に吹き出しを出す
              if (_touchedIndex >= 0 &&
                  _touchedIndex < buckets.length &&
                  _touchPosition != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomSingleChildLayout(
                      delegate: ChartTooltipLayoutDelegate(
                        _touchPosition! + const Offset(_leftAxisWidth, 0),
                      ),
                      child: _buildTouchTooltip(
                        _touchedIndex,
                        buckets,
                        mySeconds,
                        averageSeconds,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),

        if (!_showOther) ...[
          const SizedBox(height: 10),
          Text(
            "上の「相手を選ぶ」から相手を選ぶと、その人の棒も並びます",
            style: TextStyle(color: secondaryColor, fontSize: 11.5),
          ),
        ],
      ],
    );
  }

  // ==============================================================
  // 週 / 月 / 年
  // ==============================================================

  Widget _buildPeriodSelector(Color textColor, bool isDark) {
    return Container(
      height: 36,
      decoration: BoxDecoration(
        color: context.pal.primarySoft,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          _periodButton("週", 0, textColor),
          _periodButton("月", 1, textColor),
          _periodButton("年", 2, textColor),
        ],
      ),
    );
  }

  Widget _periodButton(String title, int index, Color textColor) {
    final selected = selectedPeriod == index;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            selectedPeriod = index;
            // 週・月・年を切りかえたら、今の期間にもどす
            _offset = 0;
          });
        },
        child: Container(
          margin: const EdgeInsets.all(2),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Text(
            title,
            style: TextStyle(
              color: selected ? Colors.white : context.pal.primaryText,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  // ==============================================================
  // 吹き出し（押している組の期間・あなた・全体平均・平均との差）
  // 見た目は chart_tooltip_layout.dart の ChartTooltip
  // ==============================================================
  Widget _buildTouchTooltip(
    int groupIndex,
    List<_Bucket> buckets,
    List<int> mySeconds,
    List<int> averageSeconds,
  ) {
    final label = buckets[groupIndex].label.replaceAll("\n", " ");

    final mine = mySeconds[groupIndex];
    final average = averageSeconds[groupIndex];

    // 1人分（名前と時間）。長い名前は「…」で切る
    Widget line(String name, int seconds) {
      return Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Flexible(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ChartTooltip.label,
              ),
            ),
            const SizedBox(width: 10),
            ChartTooltip.time(_formatTooltipTime(seconds), size: 20),
          ],
        ),
      );
    }

    return ChartTooltip(
      title: label,
      children: [
        line("あなた", mine),
        if (_showOther) ...[
          line(_otherLabel, average),
          ChartTooltip.badge(_differenceText(mine, average)),
        ],
      ],
    );
  }

  // ==============================================================
  // グラフ
  // ==============================================================

  BarChartData _createChart(
    List<_Bucket> buckets,
    List<int> mySeconds,
    List<int> averageSeconds,
    bool isDark,
  ) {
    final allSeconds = [...mySeconds, if (_showOther) ...averageSeconds];

    final maxSeconds = allSeconds.isEmpty
        ? 0
        : allSeconds.reduce((a, b) => a > b ? a : b);

    // いちばん長い棒が1時間未満なら「分」、それ以外は「時間」の目盛り
    final useMinutes = maxSeconds < 3600;
    final secondsPerUnit = useMinutes ? 60 : 3600;
    final maxValue = maxSeconds / secondsPerUnit;

    double maxY;

    if (useMinutes) {
      maxY = [
        5.0,
        10.0,
        15.0,
        30.0,
        60.0,
      ].firstWhere((candidate) => maxValue <= candidate, orElse: () => 60.0);
    } else {
      maxY = maxValue <= 5
          ? maxValue.ceilToDouble().clamp(3.0, 5.0)
          : (maxValue / 5).ceil() * 5.0;
    }

    // 5時間までは1時間ごと、それ以外は5等分
    final interval = !useMinutes && maxY <= 5 ? 1.0 : maxY / 5;
    final unitLabel = useMinutes ? "分" : "時間";

    final currentIndex = _currentIndex(buckets);

    final gridColor = isDark ? Colors.white12 : AppColors.divider;
    final secondaryColor = isDark ? Colors.white70 : Colors.black54;

    // 年は棒が12組あるので細くする
    final rodWidth = selectedPeriod == 2 ? 7.0 : (_showOther ? 14.0 : 24.0);

    return BarChartData(
      maxY: maxY,
      minY: 0,

      barTouchData: BarTouchData(
        enabled: true,

        // 押している組と位置を覚える
        // （その組の「あなた」の棒を濃くし、押した位置の少し上に吹き出しを出す。指を離すと消える）
        touchCallback: (event, response) {
          final index = event.isInterestedForInteractions
              ? (response?.spot?.touchedBarGroupIndex ?? -1)
              : -1;

          final position = index >= 0 ? event.localPosition : null;

          if (index != _touchedIndex || position != _touchPosition) {
            setState(() {
              _touchedIndex = index;
              _touchPosition = position;
            });
          }
        },

        // 吹き出しは、グラフの部品のものではなく、押した位置の少し上に自分で出す
        // （_buildTouchTooltip。グラフの部品の吹き出しは棒のてっぺんにしか出せないため）
        touchTooltipData: BarTouchTooltipData(
          getTooltipItem: (group, groupIndex, rod, rodIndex) => null,
        ),
      ),

      gridData: FlGridData(
        show: true,
        drawVerticalLine: false,
        horizontalInterval: interval,
        getDrawingHorizontalLine: (value) =>
            FlLine(color: gridColor, strokeWidth: 1),
      ),

      // いちばん下（0）の線
      borderData: FlBorderData(
        show: true,
        border: Border(bottom: BorderSide(color: gridColor)),
      ),

      titlesData: FlTitlesData(
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: _leftAxisWidth,
            interval: interval,
            getTitlesWidget: (value, meta) {
              final number = value == value.roundToDouble()
                  ? value.toInt().toString()
                  : value.toStringAsFixed(1);

              // いちばん上の目盛りには単位（分・時間）を出す
              final text = value == meta.max ? unitLabel : number;

              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(
                  text,
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 11, color: secondaryColor),
                ),
              );
            },
          ),
        ),

        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 42,
            getTitlesWidget: (value, meta) {
              final index = value.toInt();

              if (index < 0 || index >= buckets.length) {
                return const SizedBox();
              }

              // 週のグラフだけ、土曜は青・日曜は赤にする（月曜はじまり）
              Color labelColor = secondaryColor;
              if (selectedPeriod == 0 && index == 5) {
                labelColor = AppColors.primary;
              } else if (selectedPeriod == 0 && index == 6) {
                labelColor = AppColors.red;
              }

              return Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  buckets[index].label,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: labelColor),
                ),
              );
            },
          ),
        ),

        rightTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),

        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      ),

      barGroups: List.generate(buckets.length, (index) {
        // 今の日・週・月の「あなた」の棒だけ濃い青
        // （押している間は、押している組だけを濃くする）
        final isCurrent =
            index == (_touchedIndex >= 0 ? _touchedIndex : currentIndex);

        return BarChartGroupData(
          x: index,
          barsSpace: 3,
          barRods: [
            BarChartRodData(
              toY: mySeconds[index] / secondsPerUnit,
              width: rodWidth,
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: isCurrent
                    ? [AppColors.primaryDeep, AppColors.primaryLight]
                    : [AppColors.primary, AppColors.primaryLight],
              ),
              // 上も下も丸い棒
              borderRadius: BorderRadius.circular(7),
            ),
            if (_showOther)
              BarChartRodData(
                toY: averageSeconds[index] / secondsPerUnit,
                width: rodWidth,
                color: isDark ? Colors.white38 : _averageColor,
                borderRadius: BorderRadius.circular(7),
              ),
          ],
        );
      }),
    );
  }

  // ==============================================================
  // 共通
  // ==============================================================

  // あなたと相手（全体平均・選んだ人）の横の棒と、その差
  Widget _buildVersus(
    int mine,
    int other,
    Color textColor,
    Color secondaryColor,
    bool isDark,
  ) {
    final max = mine > other ? mine : other;
    final diff = mine - other;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _barRow(
          "あなた",
          mine,
          max,
          AppColors.primary,
          context.pal.primaryText,
          secondaryColor,
        ),
        if (_showOther) ...[
          const SizedBox(height: 12),
          _barRow(
            _showAverage ? "$_otherLabel（$userCount人）" : _otherLabel,
            other,
            max,
            isDark ? Colors.white38 : _averageColor,
            textColor,
            secondaryColor,
          ),
          const SizedBox(height: 16),
          // 差（「平均より ○分 多い／少ない」）。数字は、多いときは緑、少ないときは赤
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: context.pal.field,
              borderRadius: BorderRadius.circular(18),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                children: [
                  AppIcon(
                    diff > 0
                        ? AppIcons.trendUp
                        : diff < 0
                        ? AppIcons.trendDown
                        : AppIcons.arrowRight,
                    color: diff < 0 ? AppColors.red : AppColors.green,
                    size: 24,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    diff == 0
                        ? (_showAverage ? "平均と同じです" : "相手と同じです")
                        : (_showAverage ? "平均より" : "相手より"),
                    style: TextStyle(color: textColor, fontSize: 14),
                  ),
                  if (diff != 0) ...[
                    const SizedBox(width: 8),
                    _timeText(
                      _formatSeconds(diff.abs()),
                      diff > 0 ? AppColors.green : AppColors.red,
                      24,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      diff > 0 ? "多い" : "少ない",
                      style: TextStyle(
                        color: textColor,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  // 横の棒1本（左に名前、右に時間、下に長さの棒）
  Widget _barRow(
    String title,
    int seconds,
    int max,
    Color barColor,
    Color valueColor,
    Color secondaryColor,
  ) {
    // 少しでも勉強していれば、短くても見えるようにする
    final ratio = max <= 0 || seconds <= 0
        ? 0.0
        : (seconds / max).clamp(0.03, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: secondaryColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            _timeText(_formatSeconds(seconds), valueColor, 28),
          ],
        ),
        const SizedBox(height: 4),
        Container(
          height: 16,
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: context.pal.primarySoft,
            borderRadius: BorderRadius.circular(8),
          ),
          child: FractionallySizedBox(
            widthFactor: ratio,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: barColor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ],
    );
  }

  // 「23分」「1時間5分」を、数字は Outfit で大きく、単位は小さく出す
  Widget _timeText(String value, Color color, double numberSize) {
    // 「120.5時間」のような小数も、ひとかたまりの数字として出す
    final spans = RegExp(r'(\d+(?:\.\d+)?)(時間|分|秒)').allMatches(value).expand((
      m,
    ) {
      return [
        TextSpan(
          text: m.group(1),
          style: GoogleFonts.outfit(
            color: color,
            fontSize: numberSize,
            fontWeight: FontWeight.w600,
          ),
        ),
        TextSpan(
          text: m.group(2),
          style: TextStyle(
            color: color,
            fontSize: numberSize * 0.56,
            fontWeight: FontWeight.bold,
          ),
        ),
      ];
    }).toList();

    return Text.rich(TextSpan(children: spans));
  }

  Widget _card(Color color, bool isDark, Widget child) {
    return Container(
      width: double.infinity,
      // 枠のあるカードにせず、白い面に直接のせる
      color: color,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 2),
      child: child,
    );
  }

  Widget _legend(Color color, String text, Color textColor) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: textColor),
          ),
        ),
      ],
    );
  }
}
