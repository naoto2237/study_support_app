// ======================================================================
// 【部品】最近の学習記録（新しい順に3件）
//
// 主なクラス: RecentRecordsSection
// 表示される場所: 学習時間グラフの下／マイページ
// ・「すべて見る」で全件の一覧（all_study_records_screen.dart）へ
// ・旧ファイル名: record_myrecord_screen3.dart
// ======================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:study_support_app/main.dart' show todayStudySeconds;
import 'package:study_support_app/screens/record/my_record/all_study_records_screen.dart';
import 'package:study_support_app/screens/record/my_record/study_record_row.dart';
import 'package:study_support_app/theme/see_all_button.dart';

class RecentRecordsSection extends StatefulWidget {
  final Color cardColor;
  final Color textColor;
  final Color secondaryColor;
  final String userId;

  // 枠のあるカードにせず、白い面に直接のせるか（学習記録の画面）

  const RecentRecordsSection({
    super.key,
    required this.cardColor,
    required this.textColor,
    required this.secondaryColor,
    required this.userId,
  });

  @override
  State<RecentRecordsSection> createState() => _RecentRecordsSectionState();
}

class _RecentRecordsSectionState extends State<RecentRecordsSection> {
  // Firestore に保存済みの記録（新しい順）
  List<Map<String, dynamic>> savedRecords = [];

  bool isLoading = true;

  // Firestore の変更を受け取り続けるための購読
  // （タイマーを止めて保存されたら、開きなおさなくても一覧が変わる）
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;

  // 今日の目標（分）。今日の行で「目標達成」を出すために使う（自分のページだけ）
  int _todayGoalMinutes = 0;

  @override
  void initState() {
    super.initState();
    _listenRecentRecords();
    _loadTodayGoal();
  }

  // 今日の目標（曜日ごとの目標）を読む
  Future<void> _loadTodayGoal() async {
    if (!_isMe) return;

    try {
      final doc = await FirebaseFirestore.instance
          .collection("users")
          .doc(widget.userId)
          .get();
      final goaltime = doc.data()?["goaltime"];
      if (goaltime is! Map) return;

      const keys = [
        "monday",
        "tuesday",
        "wednesday",
        "thursday",
        "friday",
        "saturday",
        "sunday",
      ];
      final minutes =
          (goaltime[keys[DateTime.now().weekday - 1]] as num?)?.toInt() ?? 0;

      if (mounted) setState(() => _todayGoalMinutes = minutes);
    } catch (e) {
      debugPrint("今日の目標を読めませんでした: $e");
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  void _listenRecentRecords() {
    if (widget.userId.isEmpty) {
      isLoading = false;
      return;
    }

    // 並べかえはアプリの中で行う。
    // （Firestore に「新しい順」で頼むと、索引（インデックス）が必要になるため）
    _subscription = FirebaseFirestore.instance
        .collection("users")
        .doc(widget.userId)
        .collection("studyRecords")
        .snapshots()
        .listen(
          (snapshot) {
            final records = snapshot.docs.map((doc) {
              final data = doc.data();

              return <String, dynamic>{
                "date": doc.id,
                "studyTime": (data["studyTime"] as num?)?.toInt() ?? 0,
                "subjects": StudyRecordRow.subjectsOf(data),
                "goalAchieved": StudyRecordRow.goalAchievedOf(data),
              };
            }).toList();

            // 文書のIDは "2026-11-12" の形なので、文字の順＝日付の順。
            // 新しい順に並べる
            records.sort(
              (a, b) => (b["date"] as String).compareTo(a["date"] as String),
            );

            if (!mounted) return;

            setState(() {
              savedRecords = records;
              isLoading = false;
            });
          },
          onError: (e) {
            debugPrint("最近の学習記録の取得に失敗しました: $e");

            if (!mounted) return;

            setState(() {
              isLoading = false;
            });
          },
        );
  }

  // 自分の記録を見ているか（ほかの人のページでは false）
  bool get _isMe => widget.userId == FirebaseAuth.instance.currentUser?.uid;

  String _todayId() {
    final now = DateTime.now();

    return "${now.year.toString().padLeft(4, '0')}-"
        "${now.month.toString().padLeft(2, '0')}-"
        "${now.day.toString().padLeft(2, '0')}";
  }

  // 表示する3件
  // ・今日の行は、タイマーの今の値（todayStudySeconds）を使う
  // ・今日の記録がまだ保存されていなくても、勉強中なら先頭に出す
  // ・ほかの人のページでは、タイマーの値（自分の学習時間）は使わず、保存ずみの記録だけを出す
  List<Map<String, dynamic>> _recentRecords(int todaySeconds) {
    if (!_isMe) return savedRecords.take(3).toList();

    final todayId = _todayId();

    // 今日の行は下で入れなおすので、ここでは除く（多くても4件あれば足りる）
    final records = <Map<String, dynamic>>[
      ...savedRecords.where((record) => record["date"] != todayId).take(3),
    ];

    final savedToday = savedRecords.any((record) => record["date"] == todayId);

    if (savedToday || todaySeconds > 0) {
      records.insert(0, <String, dynamic>{
        "date": todayId,
        "studyTime": todaySeconds,
        // 今日の教科ごとの時間は、保存ずみの分（タイマーを止めると増える）
        "subjects": savedRecords.firstWhere(
          (record) => record["date"] == todayId,
          orElse: () => const <String, dynamic>{},
        )["subjects"],
        // 今日は、目標に届いたときだけ「目標達成」を出す（まだ届いていないのは、勉強の途中のため出さない）
        "goalAchieved":
            _todayGoalMinutes > 0 && todaySeconds >= _todayGoalMinutes * 60
            ? true
            : null,
      });
    }

    return records.take(3).toList();
  }

  @override
  Widget build(BuildContext context) {
    // 今日の学習時間が変わるたびに描き直す
    return ValueListenableBuilder<int>(
      valueListenable: todayStudySeconds,
      builder: (context, todaySeconds, child) {
        return _buildRecentRecords(_recentRecords(todaySeconds));
      },
    );
  }

  Widget _buildRecentRecords(List<Map<String, dynamic>> recentRecords) {
    // バーの長さの基準（並んでいる中でいちばん長い日）
    final maxSeconds = recentRecords.fold<int>(0, (max, record) {
      final seconds = (record["studyTime"] as num?)?.toInt() ?? 0;
      return seconds > max ? seconds : max;
    });

    return _card(
      Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "最近の学習記録",
                style: TextStyle(
                  color: widget.textColor,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SeeAllButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => AllStudyRecordsScreen(
                        cardColor: widget.cardColor,
                        textColor: widget.textColor,
                        secondaryColor: widget.secondaryColor,
                        userId: widget.userId,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),

          const SizedBox(height: 4),

          if (isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else if (recentRecords.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                "まだ学習記録がありません",
                style: TextStyle(color: widget.secondaryColor, fontSize: 14),
              ),
            )
          else
            ...recentRecords.asMap().entries.map((entry) {
              final index = entry.key;
              final record = entry.value;
              final studyTime = (record["studyTime"] as num?)?.toInt() ?? 0;

              return StudyRecordRow(
                dateId: record["date"] as String,
                seconds: studyTime,
                maxSeconds: maxSeconds,
                textColor: widget.textColor,
                secondaryColor: widget.secondaryColor,
                showDivider: index != recentRecords.length - 1,
                subjects: (record["subjects"] as Map<String, int>?) ?? const {},
                goalAchieved: record["goalAchieved"] as bool?,
              );
            }),
        ],
      ),
    );
  }

  // 箱で囲まず、白い地にそのまま（ホームと同じ）
  Widget _card(Widget child) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: child,
    );
  }
}
