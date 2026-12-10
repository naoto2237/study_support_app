// ======================================================================
// 【部品】「自分の記録」タブの学習時間グラフ
//
// 主なクラス: StudyTimeChartSection
// ・棒グラフ（週・月・年の切りかえと合計は、上の青いカード＝my_record_screen.dart）
// ・その下に最近の記録（recent_records_section.dart）を表示
// ・旧ファイル名: record_myrecord_screen2.dart
// ======================================================================

import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:study_support_app/screens/record/my_record/recent_records_section.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/screens/record/chart_tooltip_layout.dart';

class StudyTimeChartSection extends StatefulWidget {
  final Color cardColor;
  final Color textColor;
  final Color secondaryColor;
  final int selectedPeriod;
  final DateTime selectedWeekStart;
  final DateTime selectedMonth;
  final int selectedYear;
  final Map<String, int> studyRecords;
  final double currentStudyHours;
  final String userId;

  // グラフと「最近の学習記録」の間に出すもの
  final Widget? belowChart;

  const StudyTimeChartSection({
    super.key,
    required this.cardColor,
    required this.textColor,
    required this.secondaryColor,
    required this.selectedPeriod,
    required this.selectedWeekStart,
    required this.selectedMonth,
    required this.selectedYear,
    required this.studyRecords,
    required this.currentStudyHours,
    required this.userId,
    this.belowChart,
  });

  @override
  State<StudyTimeChartSection> createState() => _StudyTimeChartSectionState();
}

class _StudyTimeChartSectionState extends State<StudyTimeChartSection> {
  // 表示する期間（上の青いカードでえらぶ）
  int get selectedPeriod => widget.selectedPeriod;
  DateTime get selectedWeekStart => widget.selectedWeekStart;
  DateTime get selectedMonth => widget.selectedMonth;
  int get selectedYear => widget.selectedYear;

  // タップしている棒の番号（タップしていないときは -1）
  int _touchedIndex = -1;

  // 押している位置（グラフの中の座標）。指を離すと null
  Offset? _touchPosition;

  // 左の目盛り（数字と単位）の幅
  // グラフの部品が教えてくる「押した位置」は、この幅を除いた場所から数えた値なので、
  // 吹き出しを置くときはこの幅を足す
  static const double _leftAxisWidth = 36;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _buildChartCard(
          widget.cardColor,
          widget.textColor,
          widget.secondaryColor,
        ),

        const SizedBox(height: 14),

        ?widget.belowChart,

        RecentRecordsSection(
          userId: widget.userId,
          cardColor: widget.cardColor,
          textColor: widget.textColor,
          secondaryColor: widget.secondaryColor,
          flat: true,
        ),
      ],
    );
  }

  Widget _buildChartCard(
    Color cardColor,
    Color textColor,
    Color secondaryColor,
  ) {
    return _card(
      cardColor,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "学習記録の推移",
            style: TextStyle(
              color: textColor,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 240,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                BarChart(_createChart()),

                // 押している間だけ、押した位置の少し上に吹き出しを出す
                if (_touchedIndex >= 0 && _touchPosition != null)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomSingleChildLayout(
                        delegate: ChartTooltipLayoutDelegate(
                          _touchPosition! + const Offset(_leftAxisWidth, 0),
                        ),
                        child: _buildTouchTooltip(_touchedIndex),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // 吹き出し（押している棒の日付・時間・期間の何%か）
  // 見た目は chart_tooltip_layout.dart の ChartTooltip
  // ==========================================================
  Widget _buildTouchTooltip(int groupIndex) {
    final hourValues = _chartValues();
    final labels = _chartLabels();

    if (groupIndex < 0 ||
        groupIndex >= labels.length ||
        groupIndex >= hourValues.length) {
      return const SizedBox.shrink();
    }

    final label = labels[groupIndex];

    // 期間の合計（「合計の何%か」を出すため）
    final totalSecondsInPeriod = hourValues.fold<double>(
      0,
      (total, v) => total + v * 3600,
    );

    String title;

    if (selectedPeriod == 0) {
      // 週
      final date = selectedWeekStart.add(Duration(days: groupIndex));

      const weekdays = ["月", "火", "水", "木", "金", "土", "日"];

      final now = DateTime.now();
      final isToday =
          date.year == now.year &&
          date.month == now.month &&
          date.day == now.day;

      title =
          "${date.month}/${date.day}（${weekdays[date.weekday - 1]}）"
          "${isToday ? "・今日" : ""}";
    } else if (selectedPeriod == 1) {
      // 月
      final targetMonth = selectedMonth;

      final firstDay = DateTime(targetMonth.year, targetMonth.month, 1);
      final lastDay = DateTime(targetMonth.year, targetMonth.month + 1, 0);

      // タップしたバーの週まで進める
      final weekStart = firstDay
          .subtract(Duration(days: firstDay.weekday - 1))
          .add(Duration(days: groupIndex * 7));
      final weekEnd = weekStart.add(const Duration(days: 6));

      // 月の範囲内だけ表示
      final displayStart = weekStart.isBefore(firstDay) ? firstDay : weekStart;
      final displayEnd = weekEnd.isAfter(lastDay) ? lastDay : weekEnd;

      title =
          "${groupIndex + 1}週目（"
          "${displayStart.month}/${displayStart.day}"
          "～"
          "${displayEnd.month}/${displayEnd.day}）";
    } else {
      // 年
      title = "$selectedYear年$label";
    }

    final seconds = (hourValues[groupIndex] * 3600).round();

    // 期間の合計のうち、この棒が何%か
    final percent = totalSecondsInPeriod > 0
        ? (seconds / totalSecondsInPeriod * 100).round()
        : 0;

    final periodName = selectedPeriod == 0
        ? "週"
        : selectedPeriod == 1
        ? "月"
        : "年";

    return ChartTooltip(
      title: title,
      children: [
        ChartTooltip.time(_formatTooltipTime(seconds)),
        if (seconds > 0) ChartTooltip.badge("この$periodNameの $percent%"),
      ],
    );
  }

  BarChartData _createChart() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final hourValues = _chartValues();

    final maxHours = hourValues.isEmpty
        ? 0.0
        : hourValues.reduce((a, b) => a > b ? a : b);

    // ----------------------------------------------------------
    // 目盛りの単位
    // いちばん長い棒が1時間未満なら「分」、それ以外は「時間」。
    // （短い時間でも棒が点にならないようにする）
    // ----------------------------------------------------------
    final useMinutes = maxHours < 1;

    final values = useMinutes
        ? hourValues.map((v) => v * 60).toList()
        : hourValues;

    final maxValue = useMinutes ? maxHours * 60 : maxHours;

    // きりのいい上限を選ぶ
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

    final currentIndex = _currentIndex();

    final gridColor = isDark ? Colors.white12 : AppColors.divider;

    return BarChartData(
      barTouchData: BarTouchData(
        enabled: true,

        // 押している棒と、押している位置を覚える
        // （その棒だけ色を濃くし、押した位置の少し上に吹き出しを出す。指を離すと消える）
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
      maxY: maxY,
      minY: 0,

      gridData: FlGridData(
        // 棒のうしろの土台で高さがわかるので、横線は出さない
        show: false,
        drawVerticalLine: false,
        horizontalInterval: interval,
        getDrawingHorizontalLine: (value) =>
            FlLine(color: gridColor, strokeWidth: 1),
      ),

      borderData: FlBorderData(show: false),

      titlesData: FlTitlesData(
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: _leftAxisWidth,
            interval: interval,
            getTitlesWidget: (value, meta) {
              // いちばん上の目盛りには単位（分・時間）を出す
              final number = value == value.roundToDouble()
                  ? value.toInt().toString()
                  : value.toStringAsFixed(1);

              final text = value == meta.max ? unitLabel : number;

              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(
                  text,
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 11, color: widget.secondaryColor),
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
              final labels = _chartLabels();

              if (index < 0 || index >= labels.length) {
                return const SizedBox();
              }

              // 週のグラフだけ、土曜は青・日曜は赤にする（月曜はじまり）
              Color labelColor = widget.secondaryColor;
              if (selectedPeriod == 0 && index == 5) {
                labelColor = AppColors.primary;
              } else if (selectedPeriod == 0 && index == 6) {
                labelColor = AppColors.red;
              }

              return Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  labels[index],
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

      barGroups: List.generate(values.length, (index) {
        // 今の日・週・月の棒だけ濃い青、ほかはうすい青
        // （棒を押している間は、押している棒だけを濃くする）
        final isCurrent = _touchedIndex < 0 && index == currentIndex;

        // タップしている棒も濃くする
        final isTouched = index == _touchedIndex;

        return BarChartGroupData(
          x: index,
          barRods: [
            BarChartRodData(
              toY: values[index],
              width: selectedPeriod == 2 ? 14 : 24,
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: (isCurrent || isTouched)
                    ? [AppColors.primaryDeep, AppColors.primaryLight]
                    : [
                        AppColors.primary.withValues(alpha: 0.45),
                        AppColors.primaryLight.withValues(alpha: 0.45),
                      ],
              ),
              // 上も下も丸い棒
              borderRadius: BorderRadius.circular(12),
              // 棒のうしろに、上限までのうすい土台を出す
              backDrawRodData: BackgroundBarChartRodData(
                show: true,
                toY: maxY,
                color: isDark
                    ? Colors.white.withValues(alpha: 0.06)
                    : AppColors.primarySoft,
              ),
            ),
          ],
        );
      }),
    );
  }

  List<double> _chartValues() {
    // ==========================================================
    // 週：7日分の日別学習時間
    // ==========================================================
    if (selectedPeriod == 0) {
      final values = List<double>.filled(7, 0);
      final now = DateTime.now();

      for (int i = 0; i < 7; i++) {
        final date = selectedWeekStart.add(Duration(days: i));

        final key = "${date.year}/${date.month}/${date.day}";

        values[i] = (widget.studyRecords[key] ?? 0) / 3600.0;

        if (date.year == now.year &&
            date.month == now.month &&
            date.day == now.day) {
          values[i] = widget.currentStudyHours;
        }
      }

      return values;
    }

    // ==========================================================
    // 月：カレンダーの週ごとに集計
    // 月曜日～日曜日
    // ==========================================================
    if (selectedPeriod == 1) {
      final targetMonth = selectedMonth;
      final now = DateTime.now();

      final firstDay = DateTime(targetMonth.year, targetMonth.month, 1);

      final lastDay = DateTime(targetMonth.year, targetMonth.month + 1, 0);

      // 月の1日が何曜日か
      // DateTime.weekday:
      // 月=1、火=2、...、土=6、日=7
      // カレンダーの第1週の月曜日
      final firstDayOffset = firstDay.weekday - 1;

      DateTime weekStart = firstDay.subtract(Duration(days: firstDayOffset));

      final values = <double>[];

      while (!weekStart.isAfter(lastDay)) {
        double totalHours = 0;

        // 月曜日～日曜日
        for (int i = 0; i < 7; i++) {
          final date = weekStart.add(Duration(days: i));

          // 対象月以外の日は除外
          if (date.month != targetMonth.month ||
              date.year != targetMonth.year) {
            continue;
          }

          final key = "${date.year}/${date.month}/${date.day}";
          if (date.year == now.year &&
              date.month == now.month &&
              date.day == now.day) {
            totalHours += widget.currentStudyHours;
          } else {
            totalHours += (widget.studyRecords[key] ?? 0) / 3600.0;
          }
        }

        values.add(totalHours);

        // 次の週へ
        weekStart = weekStart.add(const Duration(days: 7));
      }

      return values;
    }

    // ==========================================================
    // 年：1月～12月の月別学習時間
    // ==========================================================
    final targetYear = selectedYear;
    final now = DateTime.now();

    final values = List<double>.filled(12, 0);

    for (int month = 1; month <= 12; month++) {
      final daysInMonth = DateTime(targetYear, month + 1, 0).day;

      double totalHours = 0;

      for (int day = 1; day <= daysInMonth; day++) {
        final key = "$targetYear/$month/$day";

        if (targetYear == now.year && month == now.month && day == now.day) {
          // 今日だけリアルタイムの値を使用
          totalHours += widget.currentStudyHours;
        } else {
          totalHours += (widget.studyRecords[key] ?? 0) / 3600.0;
        }
      }

      values[month - 1] = totalHours;
    }

    return values;
  }

  List<String> _chartLabels() {
    // ==========================================================
    // 週
    // ==========================================================
    if (selectedPeriod == 0) {
      const week = ["月", "火", "水", "木", "金", "土", "日"];

      return List.generate(7, (index) {
        final date = selectedWeekStart.add(Duration(days: index));

        return "${week[date.weekday - 1]}\n"
            "${date.month}/${date.day}";
      });
    }

    // ==========================================================
    // 月
    // カレンダーの週に合わせる
    // ==========================================================
    if (selectedPeriod == 1) {
      final targetMonth = selectedMonth;

      final firstDay = DateTime(targetMonth.year, targetMonth.month, 1);

      final lastDay = DateTime(targetMonth.year, targetMonth.month + 1, 0);

      final firstDayOffset = firstDay.weekday - 1;

      DateTime weekStart = firstDay.subtract(Duration(days: firstDayOffset));

      final labels = <String>[];

      int weekNumber = 1;

      while (!weekStart.isAfter(lastDay)) {
        labels.add("$weekNumber週目");

        weekNumber++;

        weekStart = weekStart.add(const Duration(days: 7));
      }

      return labels;
    }

    // ==========================================================
    // 年
    // ==========================================================
    return List.generate(12, (index) => "${index + 1}月");
  }

  // 表示している期間の、最初の日と最後の日
  (DateTime, DateTime) _periodRange() {
    if (selectedPeriod == 0) {
      final start = DateTime(
        selectedWeekStart.year,
        selectedWeekStart.month,
        selectedWeekStart.day,
      );
      return (start, start.add(const Duration(days: 6)));
    }

    if (selectedPeriod == 1) {
      return (
        DateTime(selectedMonth.year, selectedMonth.month, 1),
        DateTime(selectedMonth.year, selectedMonth.month + 1, 0),
      );
    }

    return (DateTime(selectedYear, 1, 1), DateTime(selectedYear, 12, 31));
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

  // 今の日・週・月にあたる棒の番号（表示している期間に今日がなければ -1）
  int _currentIndex() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final (start, end) = _periodRange();

    if (today.isBefore(start) || today.isAfter(end)) return -1;

    if (selectedPeriod == 0) {
      return today.difference(start).inDays;
    }

    if (selectedPeriod == 1) {
      // カレンダーの第1週の月曜日から数える
      final firstMonday = start.subtract(Duration(days: start.weekday - 1));
      return today.difference(firstMonday).inDays ~/ 7;
    }

    return today.month - 1;
  }

  // 枠のあるカードにせず、白い面に直接のせる
  Widget _card(Color color, Widget child) {
    return Container(
      width: double.infinity,
      color: color,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 2),
      child: child,
    );
  }
}
