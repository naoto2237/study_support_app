// ======================================================================
// 【タブ】学習記録の「他の人と比較」タブ
//
// 主なクラス: ComparisonScreen
// ・比較する相手（全体のユーザー／特定のユーザー）を切りかえボタンで選ぶ
// ・特定のユーザーは「相手を選ぶ」で、友達かユーザーIDから選ぶ（compare_user_picker.dart）
// ・その下に比較結果（comparison_chart_section.dart）を表示
// ======================================================================

import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/screens/record/comparison/comparison_chart_section.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/data/profile_options.dart';
import 'package:study_support_app/theme/filter_button.dart';
import 'package:study_support_app/screens/record/comparison/compare_user_picker.dart';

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

  String comparisonTarget = "全体のユーザー";

  // 特定のユーザーで比べる相手（まだ選んでいないときは null）
  ComparePartner? partner;

  // ユーザー数
  int userCount = 0;
  bool isUserCountLoading = true;

  String selectedPeriod = "週";
  String selectedDate = "";
  bool isCompared = false;

  // 「比較する」を押したときの相手（下の結果とグラフはこちらを使う）
  // 上の条件で相手を選びなおしても、もう一度「比較する」を押すまで結果は変えない
  String comparedTarget = "全体のユーザー";
  ComparePartner? comparedPartner;

  // 全体のユーザーの絞り込み（学年・職種／学習目標。指定しないときは null）
  // 上でえらんでいるものと、「比較する」を押したときのもの
  String? _grade;
  String? _goal;
  String? _comparedGrade;
  String? _comparedGoal;

  @override
  void initState() {
    super.initState();

    _loadUserCount();
  }

  // 全体のユーザー数（絞り込んでいるときは、合う人の数）
  // 学習記録を公開している人と自分だけを数える（平均に入れる人と同じ）
  Future<void> _loadUserCount() async {
    try {
      Query<Map<String, dynamic>> query = FirebaseFirestore.instance.collection(
        "users",
      );
      if (_grade != null) query = query.where("grade", isEqualTo: _grade);
      if (_goal != null) query = query.where("goal", isEqualTo: _goal);

      // 学習記録を非公開にしている人（自分はのぞく）は、記録が読めないので平均に入れない
      // → ここでも同じように数える（グラフの「全体平均（○人）」と同じ人数になる）
      final snapshot = await query.get();
      final myUid = FirebaseAuth.instance.currentUser?.uid;
      final count = snapshot.docs
          .where((doc) => doc.id == myUid || doc.data()["isPublic"] != false)
          .length;

      if (!mounted) return;

      setState(() {
        userCount = count;
        isUserCountLoading = false;
      });
    } catch (e) {
      debugPrint("ユーザー数の取得に失敗しました: $e");

      if (!mounted) return;

      setState(() {
        isUserCountLoading = false;
      });
    }
  }

  // 相手を選ぶ画面を開く（選ぶだけで、比較はしない）
  Future<void> _pickPartner() async {
    final picked = await showCompareUserPicker(context);

    if (picked == null || !mounted) return;

    setState(() {
      partner = picked;
    });
  }

  @override
  Widget build(BuildContext context) {
    // 画面を残すために必要（AutomaticKeepAliveClientMixin）
    super.build(context);

    final backgroundColor = context.pal.card;

    return Container(
      color: backgroundColor,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(17, 4, 17, 24),
        child: Column(
          children: [
            _buildConditionCard(),

            const SizedBox(height: 14),

            ComparisonChartSection(
              totalSeconds: widget.totalSeconds,
              comparisonTarget: comparedTarget,
              partner: comparedPartner,
              isCompared: isCompared,
              grade: comparedTarget == "全体のユーザー" ? _comparedGrade : null,
              goal: comparedTarget == "全体のユーザー" ? _comparedGoal : null,
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // 比較条件カード
  // ============================================================

  // 青いカード（「自分の記録」のいちばん上と同じ、少し濃い色）。文字は白
  Widget _buildConditionCard() {
    const textColor = Colors.white;
    const secondaryColor = Colors.white;

    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "だれと比べる？",
            style: TextStyle(
              color: textColor,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 14),

          // 相手の切りかえ（青いカードの上なので、えらんでいるものを白にする）
          _segmented(
            options: const ["みんなの平均", "1人を選ぶ"],
            selected: comparisonTarget == "全体のユーザー" ? 0 : 1,
            onSelected: (index) {
              setState(() {
                comparisonTarget = index == 0 ? "全体のユーザー" : "特定のユーザー";
              });
            },
          ),

          // 全体のユーザーを、学年・目標で絞り込む（例：高校2年の人だけの平均）
          if (comparisonTarget == "全体のユーザー") ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilterButton(
                  onBlue: true,
                  title: "学年・職種",
                  options: ProfileOptions.grades,
                  value: _grade,
                  onChanged: (v) {
                    setState(() {
                      _grade = v;
                      isUserCountLoading = true;
                    });
                    _loadUserCount();
                  },
                ),
                FilterButton(
                  onBlue: true,
                  title: "学習目標",
                  options: ProfileOptions.goals,
                  value: _goal,
                  onChanged: (v) {
                    setState(() {
                      _goal = v;
                      isUserCountLoading = true;
                    });
                    _loadUserCount();
                  },
                ),
              ],
            ),
          ],

          const SizedBox(height: 14),

          if (comparisonTarget == "全体のユーザー")
            Text(
              // 読み込み中は「--人」（数が出たときと同じ形にして、ずれないように）
              "${(_grade == null && _goal == null) ? "全体" : [?_grade, ?_goal].join("・")}"
              "の${isUserCountLoading ? "--" : userCount}人と比べます。\n"
              "勉強しなかった人も、0時間として平均に入れます",
              style: const TextStyle(
                color: secondaryColor,
                fontSize: 13,
                height: 1.5,
                fontWeight: FontWeight.w600,
              ),
            )
          else
            // 相手（濃い青の面。押すと選べる）
            Material(
              color: AppColors.primaryStrongDeep,
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: _pickPartner,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      if (partner != null)
                        PartnerAvatar(
                          icon: partner!.icon,
                          radius: 21,
                          backgroundColor: Colors.white,
                        )
                      else
                        CircleAvatar(
                          radius: 21,
                          backgroundColor: Colors.white,
                          child: AppIcon(
                            AppIcons.userFocus,
                            color: AppColors.primary,
                            size: 24,
                          ),
                        ),
                      const SizedBox(width: 12),
                      Expanded(child: _buildPartnerInfo()),
                    ],
                  ),
                ),
              ),
            ),

          const SizedBox(height: 16),

          // 比較するボタン
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: () {
                // 特定のユーザーで、まだ相手を選んでいないときは、選ぶ画面を開くだけ
                // （選んだあと、もう一度「比較する」を押すと比べる）
                if (comparisonTarget == "特定のユーザー" && partner == null) {
                  _pickPartner();
                  return;
                }

                setState(() {
                  comparedTarget = comparisonTarget;
                  comparedPartner = comparisonTarget == "特定のユーザー"
                      ? partner
                      : null;
                  _comparedGrade = _grade;
                  _comparedGoal = _goal;
                  isCompared = true;
                });
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.primaryStrongDeep,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(26),
                ),
              ),
              child: const Text(
                "比較する",
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // 特定のユーザー：選んだ相手（または「相手を選ぶ」）
  // ============================================================

  Widget _buildPartnerInfo() {
    final selected = partner;

    const small = TextStyle(
      color: Colors.white,
      fontSize: 12.5,
      fontWeight: FontWeight.w600,
    );

    return Row(
      children: [
        Expanded(
          child: selected == null
              ? const Text("友達かユーザーIDから選べます", style: small)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      selected.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (selected.userId.isNotEmpty)
                      Text(
                        selected.userId,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: small,
                      ),
                  ],
                ),
        ),
        const SizedBox(width: 8),
        Text(
          selected == null ? "相手を選ぶ" : "変える",
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
        const AppIcon(AppIcons.caretRight, color: Colors.white, size: 20),
      ],
    );
  }

  // ============================================================
  // 切りかえボタン（青いカードの上なので、えらんでいるものを白にする）
  // ============================================================

  Widget _segmented({
    required List<String> options,
    required int selected,
    required ValueChanged<int> onSelected,
  }) {
    return Container(
      height: 36,
      decoration: BoxDecoration(
        color: AppColors.primaryStrongDeep,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: List.generate(options.length, (index) {
          final isSelected = index == selected;

          return Expanded(
            child: GestureDetector(
              onTap: () => onSelected(index),
              child: Container(
                margin: const EdgeInsets.all(2),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  options[index],
                  style: TextStyle(
                    color: isSelected
                        ? AppColors.primaryStrongDeep
                        : Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  // ============================================================
  // カード
  // ============================================================

  Widget _card(Widget child) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.primaryStrong,
        borderRadius: BorderRadius.circular(24),
      ),
      child: child,
    );
  }
}
