// ======================================================================
// 【タブ】学習記録の「他の人と比較」タブ
//
// 主なクラス: ComparisonScreen
// ・案1「向かい合う2人」（2026-12-11 に決定。前の青いカードの形はコミット ccaf160 にある）
// ・上の「あなた VS 相手」のカードと、その下のグラフは comparison_chart_section.dart
// ・相手（みんなの平均／1人を選ぶ）は「相手を変える」で、下から出る画面で選ぶ（_ConditionSheet）
//   ・みんなの平均は、学年・職種／学習目標で絞り込める
//   ・1人を選ぶは、友達かユーザーIDから選ぶ（compare_user_picker.dart）
// ・記録は「比較する」（下から出る画面では「この相手でくらべる」）を押したときに読む
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/data/profile_options.dart';
import 'package:study_support_app/screens/record/comparison/compare_user_picker.dart';
import 'package:study_support_app/screens/record/comparison/comparison_chart_section.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/filter_button.dart';

// くらべる相手の条件
class CompareCondition {
  // "全体のユーザー" か "特定のユーザー"
  final String target;
  final ComparePartner? partner;
  final String? grade;
  final String? goal;

  const CompareCondition({
    this.target = "全体のユーザー",
    this.partner,
    this.grade,
    this.goal,
  });

  bool get isAverage => target == "全体のユーザー";
}

class ComparisonScreen extends StatefulWidget {
  final int totalSeconds;

  const ComparisonScreen({super.key, required this.totalSeconds});

  @override
  State<ComparisonScreen> createState() => _ComparisonScreenState();
}

// AutomaticKeepAliveClientMixin：「自分の記録」のタブに切りかえても、この画面を捨てずに残す
// （残さないと、比較した結果やグラフの期間が、戻ったときに最初の状態にもどってしまう）
class _ComparisonScreenState extends State<ComparisonScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  // くらべる相手（「比較する」を押すまでは、みんなの平均）
  CompareCondition _condition = const CompareCondition();
  bool _isCompared = false;

  // 相手を変える（下から出る画面。「この相手でくらべる」を押したら、すぐ比べる）
  Future<void> _changeCondition() async {
    final picked = await showModalBottomSheet<CompareCondition>(
      context: context,
      isScrollControlled: true,
      backgroundColor: HomeTone.bg(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _ConditionSheet(initial: _condition),
    );

    if (picked == null || !mounted) return;

    setState(() {
      _condition = picked;
      _isCompared = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    // 画面を残すために必要（AutomaticKeepAliveClientMixin）
    super.build(context);

    // 地はホームと同じ（DESIGN.md）
    return Container(
      color: HomeTone.bg(context),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(17, 8, 17, 24),
        child: ComparisonChartSection(
          totalSeconds: widget.totalSeconds,
          comparisonTarget: _condition.target,
          partner: _condition.isAverage ? null : _condition.partner,
          isCompared: _isCompared,
          grade: _condition.isAverage ? _condition.grade : null,
          goal: _condition.isAverage ? _condition.goal : null,
          onCompare: () => setState(() => _isCompared = true),
          onChangePartner: _changeCondition,
        ),
      ),
    );
  }
}

// ======================================================================
// 相手を変える（下から出る画面）
// ・みんなの平均（学年・目標で絞り込み、何人と比べるかを出す）／1人を選ぶ
// ・「この相手でくらべる」で、えらんだ条件を返す
// ======================================================================

class _ConditionSheet extends StatefulWidget {
  final CompareCondition initial;

  const _ConditionSheet({required this.initial});

  @override
  State<_ConditionSheet> createState() => _ConditionSheetState();
}

class _ConditionSheetState extends State<_ConditionSheet> {
  late bool _isAverage = widget.initial.isAverage;
  late ComparePartner? _partner = widget.initial.partner;
  late String? _grade = widget.initial.grade;
  late String? _goal = widget.initial.goal;

  // 平均に入れる人数（読みこみ中は null）
  int? _userCount;
  int _countLoad = 0;

  @override
  void initState() {
    super.initState();
    _loadUserCount();
  }

  // 全体のユーザー数（絞り込んでいるときは、合う人の数）
  // 学習記録を公開している人と自分だけを数える（平均に入れる人と同じ）
  Future<void> _loadUserCount() async {
    final load = ++_countLoad;
    setState(() => _userCount = null);

    try {
      Query<Map<String, dynamic>> query = FirebaseFirestore.instance.collection(
        "users",
      );
      if (_grade != null) query = query.where("grade", isEqualTo: _grade);
      if (_goal != null) query = query.where("goal", isEqualTo: _goal);

      final snapshot = await query.get();
      final myUid = FirebaseAuth.instance.currentUser?.uid;
      final count = snapshot.docs
          .where((doc) => doc.id == myUid || doc.data()["isPublic"] != false)
          .length;

      if (!mounted || load != _countLoad) return;
      setState(() => _userCount = count);
    } catch (e) {
      debugPrint("ユーザー数の取得に失敗しました: $e");
      if (!mounted || load != _countLoad) return;
      setState(() => _userCount = -1);
    }
  }

  Future<void> _pickPartner() async {
    final picked = await showCompareUserPicker(context);
    if (picked == null || !mounted) return;
    setState(() => _partner = picked);
  }

  bool get _canCompare => _isAverage || _partner != null;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final count = _userCount;
    final who = (_grade == null && _goal == null)
        ? "全体"
        : [?_grade, ?_goal].join("・");

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(17, 12, 17, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: HomeTone.ringOff(context),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              "だれとくらべる？",
              style: TextStyle(
                color: p.text,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 14),

            // みんなの平均／1人を選ぶ
            Row(
              children: [
                Expanded(
                  child: _choice(
                    icon: AppIcons.usersThree,
                    color: AppColors.orange,
                    title: "みんなの平均",
                    selected: _isAverage,
                    onTap: () => setState(() => _isAverage = true),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _choice(
                    icon: AppIcons.user,
                    color: AppColors.primary,
                    title: "1人を選ぶ",
                    selected: !_isAverage,
                    onTap: () {
                      setState(() => _isAverage = false);
                      if (_partner == null) _pickPartner();
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            if (_isAverage) ...[
              // 学年・目標で絞り込む（例：高校2年の人だけの平均）
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilterButton(
                    title: "学年・職種",
                    options: ProfileOptions.grades,
                    value: _grade,
                    onChanged: (v) {
                      setState(() => _grade = v);
                      _loadUserCount();
                    },
                  ),
                  FilterButton(
                    title: "学習目標",
                    options: ProfileOptions.goals,
                    value: _goal,
                    onChanged: (v) {
                      setState(() => _goal = v);
                      _loadUserCount();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                // 読み込み中は「--人」（数が出たときと同じ形にして、ずれないように）
                "$whoの${count == null || count < 0 ? "--" : count}人の平均と"
                "くらべます。\n勉強しなかった人も、0時間として平均に入れます",
                style: TextStyle(color: p.secondary, fontSize: 13, height: 1.5),
              ),
            ] else
              // 選んだ相手（押すと選びなおせる）。箱にせず、上下の細い線で区切る行
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _pickPartner,
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.symmetric(
                        horizontal: BorderSide(
                          color: HomeTone.line(context),
                          width: 0.5,
                        ),
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: [
                        if (_partner != null)
                          PartnerAvatar(icon: _partner!.icon, radius: 24)
                        else
                          // まだ選んでいないときは、線のアイコンだけ（うしろに丸はつけない）
                          SizedBox(
                            width: 48,
                            height: 48,
                            child: Center(
                              child: AppIcon(
                                AppIcons.userFocus,
                                color: AppColors.primary,
                                size: 28,
                              ),
                            ),
                          ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _partner?.name ?? "相手を選ぶ",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: p.text,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                _partner == null
                                    ? "友達かユーザーIDから選べます"
                                    : _partner!.userId,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: p.secondary,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          _partner == null ? "" : "変える",
                          style: TextStyle(
                            color: AppColors.primaryInk,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        AppIcon(AppIcons.caretRight, color: p.muted, size: 20),
                      ],
                    ),
                  ),
                ),
              ),

            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              // ホームの青いボタンと同じ形（高さ44・角丸10）
              height: 44,
              child: ElevatedButton(
                onPressed: _canCompare
                    ? () => Navigator.pop(
                        context,
                        CompareCondition(
                          target: _isAverage ? "全体のユーザー" : "特定のユーザー",
                          partner: _partner,
                          grade: _grade,
                          goal: _goal,
                        ),
                      )
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: HomeTone.fill(context),
                  disabledForegroundColor: p.muted,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text(
                  "この相手でくらべる",
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // みんなの平均／1人を選ぶ の切りかえ
  // （絞り込みのボタンと同じ：ふだんは灰色の面、えらんでいるものは青い面に白い字）
  Widget _choice({
    required IconData icon,
    required Color color,
    required String title,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final p = context.pal;

    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? AppColors.primary : HomeTone.fill(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AppIcon(icon, size: 20, color: selected ? Colors.white : color),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected ? Colors.white : p.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
