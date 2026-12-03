// ======================================================================
// 【画面】マイページ（下のタブ「マイページ」）
//
// 主なクラス: MypageScreen / ProfileHeader（アイコン・名前などの上部）
// 開き方: main.dart の MainNavigationScreen／相手のプロフィール（user_profile_screen.dart）
// ・targetUserId を渡すと、他の人のページとして表示する
// ・下半分は mypage_profile_section.dart、設定アイコンから設定画面へ
// ======================================================================

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:study_support_app/screens/settings/settings_screen.dart';
import 'package:study_support_app/screens/mypage/mypage_profile_section.dart';
import 'package:study_support_app/screens/mypage/profile_activity.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/services/achievement_counter.dart';
import 'package:study_support_app/screens/safety/report_block_menu.dart';

class MypageScreen extends StatefulWidget {
  final String? targetUserId; // 他人のプロフィールを表示する場合のUID（省略時は自分）

  const MypageScreen({super.key, this.targetUserId});

  static const Color primaryBlue = AppColors.primary;

  @override
  State<MypageScreen> createState() => _MypageScreenState();
}

class _MypageScreenState extends State<MypageScreen> {
  final ScrollController _scrollController = ScrollController();

  double _scrollOffset = 0;

  // FirebaseのStreamはinitStateで1回だけ作成する。
  // スクロールによるsetStateで再作成されないようにする。
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _userStream;
  bool _isMyPage = true;
  late final String _targetUserId;

  @override
  void initState() {
    super.initState();

    final currentUser = FirebaseAuth.instance.currentUser;
    final currentUid = currentUser?.uid;

    // 表示する対象のUIDを決定
    // targetUserIdがなければ自分のUIDを使用
    _targetUserId =
        (widget.targetUserId != null && widget.targetUserId!.isNotEmpty)
        ? widget.targetUserId!
        : (currentUid ?? '');

    // 現在表示しているプロフィールが
    // ログイン中の自分かどうかを判定
    _isMyPage = currentUid != null && _targetUserId == currentUid;

    // 表示するユーザーのFirestoreデータを取得
    if (_targetUserId.isNotEmpty) {
      _userStream = FirebaseFirestore.instance
          .collection("users")
          .doc(_targetUserId)
          .snapshots();
    } else {
      _userStream = const Stream.empty();
    }

    // 他の人のページを開いたら、「見た人」として記録する
    if (!_isMyPage) {
      ProfileActivity.recordView(_targetUserId);
    } else {
      // 目標達成の数を、ほかの人にも見えるように保存しなおす（achievement_counter.dart）
      AchievementCounter.sync();
    }

    // スクロール位置を取得
    _scrollController.addListener(() {
      if (!mounted) return;

      setState(() {
        _scrollOffset = _scrollController.offset;
      });
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  // ページの色（ほかの画面と同じ、うすい灰色。暗い画面では黒に近い色）
  // その上に白いカードを並べる
  Color _pageColor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF121212)
        : AppColors.background;
  }

  // 上の帯（スクロールしたときに出る）の文字とアイコンの色
  Color _textColor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? Colors.white
        : Colors.black87;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _pageColor(context),
      body: SafeArea(
        top: false,
        bottom: !_isMyPage,
        child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: _userStream,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return const Center(child: Text("ユーザー情報の取得に失敗しました"));
            }

            if (!snapshot.hasData) {
              return const Center(child: Text("ログインしてください"));
            }

            if (!snapshot.data!.exists) {
              return const Center(child: Text("ユーザー情報が見つかりません"));
            }

            final data = snapshot.data!.data()!;

            // isPublicの状態を取得（MypageProfileSectionへ渡す用）
            final bool isPublic = data["isPublic"] ?? true;

            return Stack(
              children: [
                // ======================================================
                // ① 背景画像
                //    ここはスクロールの外に置くので動かない
                // ======================================================
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 335,
                  child: Image.asset(
                    'assets/images/haikei8.png',
                    fit: BoxFit.cover,
                    alignment: Alignment.center,
                  ),
                ),

                // ======================================================
                // ③ 白い部分＋プロフィール内容
                //    ここだけスクロールする
                // ======================================================
                RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: _refreshProfile,

                  child: SingleChildScrollView(
                    controller: _scrollController,

                    physics: const AlwaysScrollableScrollPhysics(),

                    child: Column(
                      children: [
                        // 背景画像を見せるための上部スペース
                        SizedBox(height: _isMyPage ? 236 : 236),

                        // プロフィールエリア（背景画像の上に重ねる、角の丸いシート）
                        Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: _pageColor(context),
                            borderRadius: BorderRadius.only(
                              topLeft: Radius.circular(16),
                              topRight: Radius.circular(16),
                            ),
                          ),

                          child: Column(
                            children: [
                              ProfileHeader(
                                data: data,
                                scrollOffset: _scrollOffset,
                              ),

                              MypageProfileSection(
                                data: data,
                                isMyPage: _isMyPage,
                                userId: _targetUserId,
                                isPublic: isPublic,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // ======================================================
                // ④ スクロール時のAppBar
                //    IgnorePointerでスクロール操作を邪魔しない
                // ======================================================
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: _buildScrollAppBar(data),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _refreshProfile() async {
    // Firestoreの最新データを取得
    await FirebaseFirestore.instance
        .collection('users')
        .doc(_targetUserId)
        .get();

    // くるくるを少し長く表示する
    await Future.delayed(const Duration(milliseconds: 700));
  }

  // ======================================================
  // スクロール時のAppBar
  // ======================================================
  Widget _buildScrollAppBar(Map<String, dynamic> data) {
    final String name = data["name"] ?? "名前未設定";

    final bool showAppBar = _scrollOffset >= 222;

    final double iconProgress = ((_scrollOffset - 150) / 72).clamp(0.0, 1.0);

    return AppBar(
      // 他人のプロフィールを表示しているときは戻るボタン（←）を自動で出す
      automaticallyImplyLeading: !_isMyPage,

      leading: !_isMyPage
          ? IconButton(
              icon: const Icon(Icons.arrow_back),
              color: Color.lerp(
                Colors.white,
                _textColor(context),
                iconProgress,
              ),
              onPressed: () {
                Navigator.pop(context);
              },
            )
          : null,

      centerTitle: true,
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: showAppBar ? _pageColor(context) : Colors.transparent,

      title: showAppBar
          ? Text(
              name,
              style: TextStyle(
                fontSize: 17.5,
                fontWeight: FontWeight.w900,
                color: _textColor(context),
                letterSpacing: -0.5,
              ),
            )
          : null,

      actions: [
        // 相手のプロフィールでは設定アイコンを表示しない
        if (widget.targetUserId == null || widget.targetUserId!.isEmpty)
          Padding(
            padding: const EdgeInsets.only(right: 7),
            child: IconButton(
              icon: const Icon(Icons.settings_outlined),
              color: Color.lerp(
                Colors.white,
                _textColor(context),
                iconProgress,
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const SettingsScreen(),
                  ),
                );
              },
            ),
          ),

        // 相手のプロフィールでは、報告・ブロックのメニュー
        if (!_isMyPage)
          Padding(
            padding: const EdgeInsets.only(right: 7),
            child: IconButton(
              tooltip: "報告・ブロック",
              icon: const Icon(Icons.more_vert),
              color: Color.lerp(
                Colors.white,
                _textColor(context),
                iconProgress,
              ),
              onPressed: () => showReportBlockMenu(
                context,
                userId: _targetUserId,
                userName: name,
              ),
            ),
          ),
      ],
    );
  }
}

// ======================================================
// 上部プロフィールヘッダー
// ======================================================

class ProfileHeader extends StatelessWidget {
  final Map<String, dynamic> data;
  final double scrollOffset;

  const ProfileHeader({
    super.key,
    required this.data,
    required this.scrollOffset,
  });

  @override
  Widget build(BuildContext context) {
    final String name = data["name"] ?? "名前未設定";
    final String icon = data["icon"] ?? "";

    // ------------------------------------------
    // スクロールに合わせてアイコンを小さくする
    // ------------------------------------------
    final double iconProgress = (scrollOffset / 562).clamp(0.0, 1.0);

    final double iconSize = 15.5 + (95 - 15.5) * (1 - iconProgress);

    return SizedBox(
      height: 123.5,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // ------------------------------------------
          // アイコン・名前・ユーザーID
          // ------------------------------------------
          Positioned(
            top: -47.5,
            left: 0,
            right: 0,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // ------------------------------------------
                // プロフィールアイコン
                // ------------------------------------------
                Transform.translate(
                  offset: const Offset(0, 0),
                  child: SizedBox(
                    width: iconSize,
                    height: iconSize,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // ------------------------------------------
                        // アイコン本体
                        // ------------------------------------------
                        Container(
                          width: iconSize,
                          height: iconSize,
                          decoration: BoxDecoration(
                            // アイコンのまわりの縁は、明るい画面でも暗い画面でも白
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: Padding(
                            padding: EdgeInsets.all(iconSize > 20 ? 3 : 0),
                            child: ClipOval(
                              child: icon.isNotEmpty
                                  ? Image.network(
                                      icon,
                                      width: iconSize,
                                      height: iconSize,
                                      fit: BoxFit.cover,
                                    )
                                  : Container(
                                      // ダークモードでも同じうすい青（ユーザーアイコンの色は変えない）
                                      color: AppColors.primarySoft,
                                      child: Icon(
                                        Icons.person,
                                        size: iconSize * 0.65,
                                        color: AppColors.primary,
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          // ------------------------------------------
          // 名前・ユーザーID
          // ------------------------------------------
          Positioned(
            top: 51.5,
            left: 0,
            right: 0,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 17.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    data["userId"] ?? "",
                    style: TextStyle(
                      fontSize: 13,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.white60
                          : Colors.black54,
                      fontWeight: FontWeight.w500,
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
}
