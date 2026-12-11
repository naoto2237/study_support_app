// ======================================================================
// 【部品】学習時間の比較（週／月／年。あなた VS 相手のカードと、棒グラフ）
//
// ・案1「向かい合う2人」（2026-12-11）：上のカードに、左右に2人のアイコン・名前・合計、
//   2人の合計を1本の帯で、その下に差。その下に「相手を変える」、週・月・年、2本ずつの棒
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
// ・週・月・年の切りかえと前後の矢印は「自分の記録」（my_record_screen.dart）とそろえる
// ・使うデータ: users, users/{uid}/studyRecords
// ・旧ファイル名: comparison_screen3.dart
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/time_spans.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/theme/app_palette.dart';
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

  // 上のカードの「比較する」／「相手を変える」を押したとき
  final VoidCallback onCompare;
  final VoidCallback onChangePartner;

  const ComparisonChartSection({
    super.key,
    required this.totalSeconds,
    required this.comparisonTarget,
    required this.isCompared,
    this.partner,
    this.grade,
    this.goal,
    required this.onCompare,
    required this.onChangePartner,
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

  // 相手（全体平均・選んだ人）の棒と帯の色（うすいオレンジ。平均のしるしと同じ色の仲間）
  static Color get _otherColor => AppColors.isDark
      ? AppColors.orange.withValues(alpha: 0.75)
      : const Color(0xFFF5B48C);

  // 自分のアイコン（上のカードに出す。自分のプロフィールだけを1回読む）
  late final Future<DocumentSnapshot<Map<String, dynamic>>>? _myProfile =
      FirebaseAuth.instance.currentUser == null
      ? null
      : FirebaseFirestore.instance
            .collection("users")
            .doc(FirebaseAuth.instance.currentUser!.uid)
            .get();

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
    // 今日の学習時間が変わるたびに描き直す
    return ValueListenableBuilder<int>(
      valueListenable: todayStudySeconds,
      builder: (context, todaySeconds, child) => _buildBody(todaySeconds),
    );
  }

  // 選んだ相手が、学習記録を非公開にしているか
  bool get _partnerIsPrivate =>
      !_showAverage && _privateUids.contains(widget.partner?.uid);

  Widget _buildBody(int todaySeconds) {
    final p = context.pal;
    final ready =
        widget.isCompared && !isLoading && !hasError && !_partnerIsPrivate;

    final buckets = _buckets();
    final days = [for (final b in buckets) ...b.days];

    // 期間の合計（平均は、日ごとではなく合計から出す。切り捨てのずれをなくすため）
    final myTotal = ready ? _mySeconds(days, todaySeconds) : null;
    final otherTotal = ready && _showOther ? _otherSeconds(days) : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildVersusCard(myTotal, otherTotal),

        const SizedBox(height: 10),

        _buildConditionRow(),

        if (widget.isCompared) ...[
          const SizedBox(height: 12),
          // まとまりの間は、箱でなく細い線で分ける（ホームと同じ）
          const HairDivider(),
          const SizedBox(height: 4),

          // 週・月・年と、前・次の期間（「自分の記録」と同じ形）
          Row(children: [_periodTabs(), const Spacer(), _mover()]),

          const SizedBox(height: 8),

          if (isLoading)
            const SizedBox(
              height: 280,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (hasError)
            SizedBox(
              height: 280,
              child: EmptyMessage(
                text: "記録を読み込めませんでした",
                subText: "通信の状態を確かめてください",
                actionLabel: "もう一度読み込む",
                onAction: _loadRecords,
              ),
            )
          else if (_partnerIsPrivate)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 36),
              child: EmptyMessage(
                text: "${widget.partner!.name}さんは、学習記録を非公開にしています",
              ),
            )
          else
            _buildChartArea(
              buckets,
              todaySeconds,
              p.text,
              p.secondary,
              p.isDark,
            ),
        ],
      ],
    );
  }

  // ==============================================================
  // あなた VS 相手（いちばん上。箱で囲まず、白い地にそのまま並べる）
  // ・左右に2人のアイコン・名前・合計。下に2人の合計を1本の帯で、その下に差
  // ・「比較する」を押す前は、合計の代わりに「--」と「比較する」のボタン
  // ==============================================================

  Widget _buildVersusCard(int? mine, int? other) {
    final p = context.pal;
    final periodName = _offset == 0
        ? ["今週", "今月", "今年"][selectedPeriod]
        : _periodDateText();

    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 6, 0, 4),
      child: Column(
        children: [
          Text(
            widget.isCompared ? "$periodNameの合計" : "くらべてみよう",
            style: TextStyle(
              color: p.secondary,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _person(
                  avatar: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                    future: _myProfile,
                    builder: (context, snapshot) => PartnerAvatar(
                      icon: (snapshot.data?.data()?["icon"] ?? "").toString(),
                      radius: 26,
                    ),
                  ),
                  name: "あなた",
                  seconds: mine,
                  color: AppColors.primaryInk,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 18),
                child: Text(
                  "VS",
                  style: TextStyle(
                    fontFamily: 'Roboto',
                    color: p.muted,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Expanded(
                child: _person(
                  avatar: _showAverage
                      ? _averageMark(26)
                      : widget.partner != null
                      ? PartnerAvatar(icon: widget.partner!.icon, radius: 26)
                      : _averageMark(26),
                  name: _otherLabel,
                  seconds: other,
                  color: p.text,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (!widget.isCompared)
            // 押すまでは記録を読まない
            SizedBox(
              width: double.infinity,
              // ホームの青いボタンと同じ形（高さ44・角丸10）
              height: 44,
              child: ElevatedButton(
                onPressed: widget.onCompare,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text(
                  "比較する",
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
            )
          else ...[
            _splitBar(mine, other),
            const SizedBox(height: 12),
            _differenceLine(mine, other),
          ],
        ],
      ),
    );
  }

  // 1人分（アイコン・名前・合計）
  Widget _person({
    required Widget avatar,
    required String name,
    required int? seconds,
    required Color color,
  }) {
    final p = context.pal;

    return Column(
      children: [
        avatar,
        const SizedBox(height: 6),
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: p.text,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 32,
          child: seconds == null
              ? Text(
                  "--",
                  style: TextStyle(
                    fontFamily: 'Roboto',
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: p.muted,
                    fontSize: 24,
                    fontWeight: FontWeight.w500,
                  ),
                )
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: _timeText(_formatSeconds(seconds), color, 20),
                ),
        ),
      ],
    );
  }

  // みんなの平均のしるし（灰色の丸に、オレンジの3人のアイコン。相手のアイコンと同じ灰色）
  Widget _averageMark(double radius) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: HomeTone.fill(context),
      child: AppIcon(
        AppIcons.usersThree,
        size: radius * 1.05,
        color: AppColors.orange,
      ),
    );
  }

  // 2人の合計を1本の帯で（左があなた、右が相手）
  Widget _splitBar(int? mine, int? other) {
    final a = mine ?? 0;
    final b = other ?? 0;

    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: 10,
        child: a + b == 0
            ? ColoredBox(color: HomeTone.fill(context))
            : Row(
                children: [
                  if (a > 0)
                    Expanded(
                      flex: a,
                      child: ColoredBox(color: AppColors.primary),
                    ),
                  if (a > 0 && b > 0) const SizedBox(width: 3),
                  if (b > 0)
                    Expanded(
                      flex: b,
                      child: ColoredBox(color: _otherColor),
                    ),
                ],
              ),
      ),
    );
  }

  // 差（「平均より ○分 多い／少ない」）。多いときは緑、少ないときは赤
  Widget _differenceLine(int? mine, int? other) {
    final p = context.pal;

    if (mine == null || other == null) {
      return SizedBox(
        height: 24,
        child: isLoading
            ? const Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            : null,
      );
    }

    final diff = mine - other;
    final who = _showAverage ? "平均" : "相手";
    final color = diff < 0 ? AppColors.red : AppColors.green;

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(
            diff > 0
                ? AppIcons.trendUp
                : diff < 0
                ? AppIcons.trendDown
                : AppIcons.arrowRight,
            color: diff == 0 ? p.secondary : color,
            size: 18,
          ),
          const SizedBox(width: 6),
          Text(
            diff == 0
                ? "$whoと同じです"
                : "$whoより ${_formatSeconds(diff.abs())} ${diff > 0 ? "多い" : "少ない"}",
            style: TextStyle(
              color: diff == 0 ? p.secondary : color,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // だれとくらべているか ＋「相手を変える」
  Widget _buildConditionRow() {
    final p = context.pal;
    final partner = widget.partner;

    final String text;
    if (!_showAverage) {
      text = partner == null
          ? "相手を選んでください"
          : partner.userId.isEmpty
          ? "${partner.name}さん"
          : "${partner.name}さん（${partner.userId}）";
    } else {
      final filters = [?widget.grade, ?widget.goal];
      final who = filters.isEmpty ? "全体" : filters.join("・");
      text = widget.isCompared && !isLoading && !hasError
          ? "$who・$userCount人の平均"
          : "$whoの平均";
    }

    return Row(
      children: [
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: p.secondary,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        // 灰色のボタン（マイページの「プロフィールを編集」と同じ。高さ36・角丸8）
        Material(
          color: HomeTone.fill(context),
          borderRadius: BorderRadius.circular(8),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onChangePartner,
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppIcon(AppIcons.arrowClockwise, size: 15, color: p.text),
                  const SizedBox(width: 5),
                  Text(
                    "相手を変える",
                    style: TextStyle(
                      color: p.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildChartArea(
    List<_Bucket> buckets,
    int todaySeconds,
    Color textColor,
    Color secondaryColor,
    bool isDark,
  ) {
    final mySeconds = buckets
        .map((b) => _mySeconds(b.days, todaySeconds))
        .toList();

    final averageSeconds = buckets.map((b) => _otherSeconds(b.days)).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ------------------------------------------------------
        // 凡例
        // ------------------------------------------------------
        Row(
          children: [
            _legend(AppColors.primary, "あなた", secondaryColor),
            if (_showOther) ...[
              const SizedBox(width: 14),
              Flexible(
                child: _legend(_otherColor, _otherLabel, secondaryColor),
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
            "「相手を変える」から相手を選ぶと、その人の棒も並びます",
            style: TextStyle(color: secondaryColor, fontSize: 12),
          ),
        ],
      ],
    );
  }

  // ==============================================================
  // 週 / 月 / 年（えらんでいるものに、下線。「自分の記録」と同じ形）
  // ==============================================================

  Widget _periodTabs() {
    final p = context.pal;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, title) in ["週", "月", "年"].indexed)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() {
              selectedPeriod = i;
              // 週・月・年を切りかえたら、今の期間にもどす
              _offset = 0;
              _touchedIndex = -1;
            }),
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
                  // ホームのタブと同じ、濃い細い下線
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
    final p = context.pal;
    final unit = ["週", "月", "年"][selectedPeriod];

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: "前の$unit",
          visualDensity: VisualDensity.compact,
          icon: const AppIcon(AppIcons.caretLeft, size: 18),
          color: p.secondary,
          onPressed: () => setState(() {
            _offset--;
            _touchedIndex = -1;
          }),
        ),
        Text(
          _periodDateText(),
          style: TextStyle(
            color: p.text,
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
        IconButton(
          tooltip: "次の$unit",
          visualDensity: VisualDensity.compact,
          icon: const AppIcon(AppIcons.caretRight, size: 18),
          color: p.secondary,
          disabledColor: p.muted.withValues(alpha: 0.5),
          // 記録のない、先の期間へは進めない
          onPressed: _offset >= 0
              ? null
              : () => setState(() {
                  _offset++;
                  _touchedIndex = -1;
                }),
        ),
      ],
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

    // 線と字の色は、ホームと同じ（DESIGN.md）
    final gridColor = HomeTone.line(context);
    final secondaryColor = context.pal.secondary;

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
                  style: TextStyle(fontSize: 12, color: secondaryColor),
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
                  style: TextStyle(fontSize: 12, color: labelColor),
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
              // 平らな青（グラデーションはやめた。今の棒だけ少し濃く）
              color: isCurrent ? AppColors.primaryDeep : AppColors.primary,
              // 上も下も丸い棒
              borderRadius: BorderRadius.circular(7),
            ),
            if (_showOther)
              BarChartRodData(
                toY: averageSeconds[index] / secondsPerUnit,
                width: rodWidth,
                color: _otherColor,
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

  // 「23分」「1時間5分」を、ホームと同じ形（timeSpans）で出す。数字は統計の20
  Widget _timeText(String value, Color color, double numberSize) {
    return Text.rich(
      TextSpan(
        children: timeSpans(
          value,
          color: color,
          numberSize: numberSize,
          unitSize: numberSize * 0.6,
        ),
      ),
    );
  }

  Widget _legend(Color color, String text, Color textColor) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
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
