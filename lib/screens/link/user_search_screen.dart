// ======================================================================
// 【画面】ユーザー検索
//
// 主なクラス: UserSearchScreen / UserList
// 開き方: Link 画面の「ユーザー検索」
// ・名前かユーザーIDの最初の文字でユーザーを検索し、タップで相手のプロフィール（user_profile_screen.dart）へ
//   （「@」だけでは全員が出ないように、IDでは探さない）
// ・検索する前は、自分と同じ学習目標の人を5人まで出す
// ・自分は結果に出さない
// ・学年・職種と学習目標で絞り込める（文字を入れずに、絞り込みだけでも探せる）
// ======================================================================

import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:study_support_app/screens/link/user_profile_screen.dart';
import 'dart:async';
import 'package:study_support_app/screens/notification/notification_bell.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/empty_message.dart';
import 'package:study_support_app/data/profile_options.dart';
import 'package:study_support_app/theme/filter_button.dart';
import 'package:study_support_app/services/block_list.dart';

class UserSearchScreen extends StatefulWidget {
  // 開いたらすぐ、検索欄に字を打てるようにするか（Link の上の検索欄から開いたとき）
  final bool autofocus;

  const UserSearchScreen({super.key, this.autofocus = false});

  @override
  State<UserSearchScreen> createState() => _UserSearchScreenState();
}

class _UserSearchScreenState extends State<UserSearchScreen> {
  final TextEditingController searchController = TextEditingController();

  String searchText = "";

  // 絞り込み（指定しないときは null）
  String? _grade;
  String? _goal;

  Timer? _searchTimer;

  @override
  void dispose() {
    searchController.dispose();
    _searchTimer?.cancel();
    super.dispose();
  }

  void searchUsers() {
    setState(() {
      searchText = searchController.text.trim();
    });
  }

  // リアルタイム検索
  void onSearchChanged(String value) {
    _searchTimer?.cancel();

    _searchTimer = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;

      setState(() {
        searchText = value.trim();
      });
    });
  }

  // 入力欄の×で、文字と検索結果を消す
  void _clearSearch() {
    _searchTimer?.cancel();
    searchController.clear();
    setState(() {
      searchText = "";
    });
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = HomeTone.bg(context);
    final cardColor = HomeTone.bg(context);
    final textColor = context.pal.text;
    final fieldColor = HomeTone.fill(context);
    final hintColor = context.pal.muted;

    // 丸い入力欄の枠（ふだんは薄い線、入力中は青い線）
    OutlineInputBorder pill(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(30),
      borderSide: width == 0
          ? BorderSide.none
          : BorderSide(color: color, width: width),
    );

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        titleSpacing: 0,
        backgroundColor: cardColor,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: textColor),
        title: Text(
          "ユーザー検索",
          // 字を大きくする設定でも、右のアイコンにぶつからないよう 1.3倍まで
          textScaler: MediaQuery.textScalerOf(
            context,
          ).clamp(maxScaleFactor: 1.3),
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.bold,
            fontSize: 21,
          ),
        ),
        actions: [
          NotificationBellButton(
            color: textColor,
            badgeBorderColor: HomeTone.bg(context),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(17, 4, 17, 0),
        child: Column(
          children: [
            // ==========================================
            // 検索欄（丸い形。文字があるときは右に×）
            // ==========================================
            TextField(
              controller: searchController,
              autofocus: widget.autofocus,
              style: TextStyle(color: textColor, fontSize: 15),
              cursorColor: AppColors.primary,
              textInputAction: TextInputAction.search,

              decoration: InputDecoration(
                hintText: "ユーザー名 または ユーザーID",
                hintStyle: TextStyle(color: hintColor, fontSize: 15),
                filled: true,
                fillColor: fieldColor,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 11,
                ),
                prefixIcon: Padding(
                  padding: const EdgeInsets.only(left: 16, right: 6),
                  child: AppIcon(AppIcons.magnifyingGlass, color: textColor),
                ),
                prefixIconConstraints: const BoxConstraints(minWidth: 50),
                suffixIcon: searchController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: "消す",
                        onPressed: _clearSearch,
                        icon: AppIcon(
                          AppIcons.xCircleFill,
                          size: 20,
                          color: hintColor,
                        ),
                      ),
                // 枠線なし（Instagram の検索欄と同じ）
                border: pill(Colors.transparent, 0),
                enabledBorder: pill(Colors.transparent, 0),
                focusedBorder: pill(Colors.transparent, 0),
              ),

              // 入力と同時に検索（×を出し入れするため、入力のたびに画面も更新）
              onChanged: (value) {
                setState(() {});
                onSearchChanged(value);
              },
            ),

            const SizedBox(height: 10),

            // ==========================================
            // 絞り込み（学年・職種／学習目標）
            // ==========================================
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilterButton(
                    title: "学年・職種",
                    options: ProfileOptions.grades,
                    value: _grade,
                    onChanged: (v) => setState(() => _grade = v),
                  ),
                  FilterButton(
                    title: "学習目標",
                    options: ProfileOptions.goals,
                    value: _goal,
                    onChanged: (v) => setState(() => _goal = v),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // ==========================================
            // 検索結果
            // ==========================================
            Expanded(
              child: UserList(
                searchText: searchText,
                grade: _grade,
                goal: _goal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class UserList extends StatefulWidget {
  final String searchText;

  // 絞り込み（指定しないときは null）
  final String? grade;
  final String? goal;

  const UserList({super.key, required this.searchText, this.grade, this.goal});

  @override
  State<UserList> createState() => _UserListState();
}

class _UserListState extends State<UserList> {
  String get searchText => widget.searchText;
  String? get grade => widget.grade;
  String? get goal => widget.goal;

  // まだ何も検索していないか（同じ目標の人を出す）
  bool get _isIdle => searchText.isEmpty && !_hasFilter;

  // 検索の結果（条件が変わったときだけ読み直す）
  late Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> _result =
      _load();

  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> _load() =>
      _isIdle ? _suggestUsers() : searchUsers();

  @override
  void didUpdateWidget(covariant UserList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.searchText != searchText ||
        oldWidget.grade != grade ||
        oldWidget.goal != goal) {
      _result = _load();
    }
  }

  // 検索する前に出す、自分と同じ学習目標の人（5人まで）
  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>>
  _suggestUsers() async {
    final myUid = FirebaseAuth.instance.currentUser?.uid;
    if (myUid == null) return [];

    try {
      final users = FirebaseFirestore.instance.collection("users");
      final myGoal = (await users.doc(myUid).get()).data()?["goal"];
      if (!ProfileOptions.isGoal(myGoal)) return [];

      final snapshot = await users
          .where("goal", isEqualTo: myGoal)
          .limit(10)
          .get();
      return snapshot.docs
          .where((doc) => doc.id != myUid && !BlockList.isBlocked(doc.id))
          .take(5)
          .toList();
    } catch (e) {
      // 読めなくても検索はできるので、ふつうの案内を出す
      debugPrint("同じ目標の人を読み込めませんでした: $e");
      return [];
    }
  }

  bool get _hasFilter => grade != null || goal != null;

  // 絞り込みに合う人か
  bool _matches(Map<String, dynamic> data) {
    if (grade != null && data["grade"] != grade) return false;
    if (goal != null && data["goal"] != goal) return false;
    return true;
  }

  // ==========================================
  // ユーザー検索
  // ==========================================
  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>>
  searchUsers() async {
    final users = FirebaseFirestore.instance.collection("users");
    final myUid = FirebaseAuth.instance.currentUser?.uid;

    // 文字を入れずに、絞り込みだけのとき：学年・目標が同じ人を出す
    if (searchText.isEmpty) {
      Query<Map<String, dynamic>> query = users;
      if (grade != null) query = query.where("grade", isEqualTo: grade);
      if (goal != null) query = query.where("goal", isEqualTo: goal);

      final snapshot = await query.limit(50).get();
      return snapshot.docs
          .where((doc) => doc.id != myUid && !BlockList.isBlocked(doc.id))
          .toList();
    }

    // 名前・ユーザーIDが、入れた文字で始まる人
    Future<QuerySnapshot<Map<String, dynamic>>> startsWith(
      String field,
      String value,
    ) {
      return users
          .where(field, isGreaterThanOrEqualTo: value)
          .where(field, isLessThan: "$value\uf8ff")
          .limit(20)
          .get();
    }

    // ユーザーIDは「@」つきで保存されている人と、つかずに保存されている人がいるので両方で探す
    // 「@」だけのときは、IDでは探さない（「@」で始まる全員が出てしまうため）
    final withoutAt = searchText.startsWith("@")
        ? searchText.substring(1)
        : searchText;

    final snapshots = await Future.wait([
      startsWith("name", searchText),
      if (withoutAt.isNotEmpty) startsWith("userId", "@$withoutAt"),
      if (withoutAt.isNotEmpty) startsWith("userId", withoutAt),
    ]);

    // ------------------------------------------
    // 検索結果を結合（同じ人は1回だけ）
    // ------------------------------------------
    final Map<String, QueryDocumentSnapshot<Map<String, dynamic>>> resultMap =
        {};

    // 自分は結果に出さない。絞り込みに合わない人も出さない
    for (final snapshot in snapshots) {
      for (final doc in snapshot.docs) {
        if (doc.id == myUid) continue;
        // ブロックした人は出さない
        if (BlockList.isBlocked(doc.id)) continue;
        if (!_matches(doc.data())) continue;
        resultMap[doc.id] = doc;
      }
    }

    return resultMap.values.toList();
  }

  // 結果がないときなどの案内（上のほうに出す）
  Widget _buildMessage({
    required IconData icon,
    required String text,
    required bool isDark,
  }) {
    // アプリ全体で共通の「何もないときの案内」を使う
    return EmptyMessage(icon: icon, text: text);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final textColor = context.pal.text;

    final subtitleColor = context.pal.secondary;

    // ==========================================
    // 検索実行
    // ==========================================
    return FutureBuilder<List<QueryDocumentSnapshot<Map<String, dynamic>>>>(
      future: _result,
      builder: (context, snapshot) {
        // ------------------------------------------
        // エラー
        // ------------------------------------------
        if (snapshot.hasError) {
          return const EmptyMessage(
            icon: AppIcons.cloudSlash,
            text: "ユーザーを読み込めませんでした",
            subText: "通信の状態を確かめて、もう一度お試しください",
          );
        }

        // ------------------------------------------
        // 読み込み中
        // ------------------------------------------
        // （検索しなおしている間は、前の結果を出しておく）
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        // ------------------------------------------
        // 検索結果
        // ------------------------------------------
        final users = snapshot.data ?? [];

        // ------------------------------------------
        // ユーザーが見つからない
        // ------------------------------------------
        if (users.isEmpty && _isIdle) {
          return _buildMessage(
            icon: AppIcons.userFocus,
            // 1行が長いと変なところで折り返すので、短く区切る
            text: "名前・ユーザーIDを入れるか\n学年や目標で絞り込んで\n学習仲間を探しましょう",
            isDark: isDark,
          );
        }

        if (users.isEmpty) {
          return _buildMessage(
            icon: AppIcons.magnifyingGlassMinus,
            text: searchText.isEmpty
                ? "絞り込みに合うユーザーは\n見つかりませんでした"
                : "「$searchText」に一致するユーザーは\n見つかりませんでした",
            isDark: isDark,
          );
        }

        // ==========================================
        // ユーザー一覧（枠や線は使わず、白い面に直接並べる）
        // ==========================================
        return ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _isIdle ? "同じ目標の人" : "${users.length}件",
                style: _isIdle
                    ? TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      )
                    : TextStyle(fontSize: 12, color: subtitleColor),
              ),
            ),

            Material(
              color: Colors.transparent,
              child: Column(
                children: [
                  for (var index = 0; index < users.length; index++) ...[
                    _buildUserRow(
                      context: context,
                      doc: users[index],
                      isDark: isDark,
                      textColor: textColor,
                      subtitleColor: subtitleColor,
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  // ==========================================
  // ユーザー1人分の行（アイコン・名前・ID・矢印。行全体を押せる）
  // ==========================================
  Widget _buildUserRow({
    required BuildContext context,
    required QueryDocumentSnapshot<Map<String, dynamic>> doc,
    required bool isDark,
    required Color textColor,
    required Color subtitleColor,
  }) {
    final data = doc.data();

    final String name = data["name"] ?? "名前なし";
    final String userId = data["userId"] ?? "";
    final String icon = data["icon"] ?? "";

    // 学年・目標（一覧からえらんだものだけ出す）
    final tags = [
      if (ProfileOptions.isGrade(data["grade"])) data["grade"] as String,
      if (ProfileOptions.isGoal(data["goal"])) data["goal"] as String,
    ].join("・");

    return Material(
      color: Colors.transparent,
      child: InkWell(
        // ==========================================
        // プロフィール画面へ
        // ==========================================
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => UserProfileScreen(userId: doc.id),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 11, 2, 11),
          child: Row(
            children: [
              // ==========================================
              // アイコン
              // ==========================================
              icon.isNotEmpty
                  ? CircleAvatar(
                      radius: 28,
                      backgroundImage: NetworkImage(icon),
                    )
                  : CircleAvatar(
                      radius: 28,
                      // ダークモードでも同じうすい青（ユーザーアイコンの色は変えない）
                      backgroundColor: HomeTone.fill(context),
                      child: NoPhotoMark(diameter: 56),
                    ),

              const SizedBox(width: 12),

              // ==========================================
              // 名前・ユーザーID・学年と目標
              // ==========================================
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: textColor,
                      ),
                    ),
                    if (userId.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        // IDの頭に「@」が付いていないときだけ付ける
                        userId.startsWith("@") ? userId : "@$userId",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 14, color: subtitleColor),
                      ),
                    ],
                    if (tags.isNotEmpty)
                      Text(
                        tags,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.primaryInk,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),

              // ==========================================
              // 矢印
              // ==========================================
              AppIcon(AppIcons.caretRight, size: 22, color: context.pal.muted),
            ],
          ),
        ),
      ),
    );
  }
}
