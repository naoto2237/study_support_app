// ======================================================================
// 【画面】マイページ（下のタブ「マイページ」）
//
// 主なクラス: MypageScreen / ProfileHeader（アイコン・名前などの青いカード）
// 開き方: main.dart の MainNavigationScreen／相手のプロフィール（user_profile_screen.dart）
// ・targetUserId を渡すと、他の人のページとして表示する
// ・青いカードの下は mypage_profile_section.dart、設定アイコンから設定画面へ
// ======================================================================

import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/empty_message.dart';
import 'package:study_support_app/theme/app_palette.dart';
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

  static Color get primaryBlue => AppColors.primary;

  @override
  State<MypageScreen> createState() => _MypageScreenState();
}

class _MypageScreenState extends State<MypageScreen> {
  // FirebaseのStreamはinitStateで1回だけ作成する。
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
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _userStream,
      builder: (context, snapshot) {
        return Scaffold(
          backgroundColor: context.pal.card,
          appBar: _buildAppBar(snapshot.data?.data()),
          body: SafeArea(
            top: false,
            bottom: !_isMyPage,
            child: _buildBody(snapshot),
          ),
        );
      },
    );
  }

  Widget _buildBody(
    AsyncSnapshot<DocumentSnapshot<Map<String, dynamic>>> snapshot,
  ) {
    if (snapshot.connectionState == ConnectionState.waiting &&
        !snapshot.hasData) {
      return const Center(child: CircularProgressIndicator());
    }

    if (snapshot.hasError) {
      return const EmptyMessage(
        icon: AppIcons.cloudSlash,
        text: "プロフィールを読み込めませんでした",
        subText: "通信の状態を確かめて、もう一度お試しください",
      );
    }

    if (!snapshot.hasData) {
      return const EmptyMessage(icon: AppIcons.userMinus, text: "ログインしてください");
    }

    if (!snapshot.data!.exists) {
      return const EmptyMessage(
        icon: AppIcons.userFocus,
        text: "ユーザー情報が見つかりません",
        subText: "通信の状態を確かめて、もう一度お試しください",
      );
    }

    final data = snapshot.data!.data()!;

    // 学習記録を公開しているか
    final bool isPublic = data["isPublic"] ?? true;

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _refreshProfile,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(17, 4, 17, 32),
        child: Column(
          children: [
            ProfileHeader(
              data: data,
              userId: _targetUserId,
              // 非公開のほかの人は、記録を読めないので、保存された数を出す
              savedAchievedDays: !_isMyPage && !isPublic
                  ? ((data[AchievementCounter.field] as num?)?.toInt() ?? 0)
                  : null,
            ),
            const SizedBox(height: 14),
            MypageProfileSection(
              data: data,
              isMyPage: _isMyPage,
              userId: _targetUserId,
              isPublic: isPublic,
            ),
          ],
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
  // 上の帯（自分：「マイページ」と設定／ほかの人：戻ると報告・ブロック）
  // ======================================================
  PreferredSizeWidget _buildAppBar(Map<String, dynamic>? data) {
    final isTab = widget.targetUserId == null || widget.targetUserId!.isEmpty;

    return AppBar(
      automaticallyImplyLeading: !isTab,
      titleSpacing: isTab ? null : 0,
      centerTitle: false,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      backgroundColor: context.pal.card,
      iconTheme: IconThemeData(color: context.pal.text),
      title: Text(
        isTab ? "マイページ" : "プロフィール",
        style: TextStyle(
          color: context.pal.text,
          fontSize: 19,
          fontWeight: FontWeight.bold,
        ),
      ),
      actions: [
        // 相手のプロフィールでは設定アイコンを表示しない
        if (isTab)
          Padding(
            padding: const EdgeInsets.only(right: 7),
            child: IconButton(
              tooltip: "設定",
              icon: const AppIcon(AppIcons.gearSix, size: 25),
              color: context.pal.text,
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
        if (!_isMyPage && data != null)
          Padding(
            padding: const EdgeInsets.only(right: 7),
            child: IconButton(
              tooltip: "報告・ブロック",
              icon: const AppIcon(AppIcons.dotsThreeVertical),
              color: context.pal.text,
              onPressed: () => showReportBlockMenu(
                context,
                userId: _targetUserId,
                userName: data["name"] ?? "名前未設定",
              ),
            ),
          ),
      ],
    );
  }
}

// ======================================================
// 青いカード（アイコン・名前・一言コメント・友達などの数）
// ======================================================

class ProfileHeader extends StatelessWidget {
  final Map<String, dynamic> data;
  final String userId;

  // 目標達成の数を、記録を読まずに出すときの数（ProfileStatsSection と同じ）
  final int? savedAchievedDays;

  const ProfileHeader({
    super.key,
    required this.data,
    required this.userId,
    this.savedAchievedDays,
  });

  static const double _iconSize = 80;

  @override
  Widget build(BuildContext context) {
    final String name = data["name"] ?? "名前未設定";
    final String icon = data["icon"] ?? "";
    final String id = data["userId"] ?? "";
    final String comment = (data["comment"] ?? "").toString().trim();

    final noIcon = Container(
      // ダークモードでも同じうすい青（ユーザーアイコンの色は変えない）
      color: AppColors.primarySoft,
      // 外の丸の大きさに引っぱられず、指定の大きさで真ん中に描く
      alignment: Alignment.center,
      child: NoPhotoMark(diameter: _iconSize),
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // アイコンのまわりの縁は、明るい画面でも暗い画面でも白
              Container(
                width: _iconSize,
                height: _iconSize,
                padding: const EdgeInsets.all(3),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: ClipOval(
                  child: icon.isEmpty
                      ? noIcon
                      : Image.network(
                          icon,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => noIcon,
                        ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        height: 1.25,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (id.isNotEmpty)
                      Text(
                        id,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),

          if (comment.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              comment,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                height: 1.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],

          const SizedBox(height: 18),

          ProfileStatsSection(
            userId: userId,
            savedAchievedDays: savedAchievedDays,
          ),
        ],
      ),
    );
  }
}
