// ======================================================================
// 【部品】マイページの下半分（ボタン・統計・プロフィール項目）
//
// 主なクラス: MypageProfileSection/ ProfileStatsSection
// ・自分のページ：プロフィール分析（profile_analysis_screen.dart）、プロフィール編集
// ・他人のページ：友達申請（友達・申請中・承認するに切りかわる）、
//   メッセージ（友達か、相手が友達以外からも受け取る設定ならチャットへ）、応援
// ・統計（友達・応援・目標達成）。「友達」から友達一覧へ
// ・学年・学習目標・自由項目
// ・最近の学習記録（recent_records_section.dart）
// ・見た目は学習記録とそろえて、枠のあるカードを使わず、白い面に直接のせる
// ・旧ファイル名: mypage_screen2.dart
// ======================================================================

import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/screens/mypage/profile_edit_screen.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:study_support_app/screens/record/my_record/recent_records_section.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:study_support_app/screens/mypage/friend_request_dialog.dart';
import 'package:study_support_app/screens/mypage/all_friends_screen.dart';
import 'package:study_support_app/screens/mypage/profile_activity.dart';
import 'package:study_support_app/screens/mypage/profile_analysis_screen.dart';
import 'package:study_support_app/screens/chat/chat_permission.dart';
import 'package:study_support_app/screens/chat/chat_room_screen.dart';
import 'package:study_support_app/screens/notification/friend_request_notification.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/screens/mypage/custom_profile_fields.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/empty_message.dart';

// マイページで使う色（明るい画面・暗い画面）
class _MypageColors {
  final Color card;
  final Color text;
  final Color secondary;
  final Color muted;

  const _MypageColors({
    required this.card,
    required this.text,
    required this.secondary,
    required this.muted,
  });

  factory _MypageColors.of(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return isDark
        ? const _MypageColors(
            card: Color(0xFF1E1E1E),
            text: Colors.white,
            secondary: Colors.white70,
            muted: Colors.white60,
          )
        : const _MypageColors(
            card: Colors.white,
            text: Colors.black87,
            secondary: Colors.black54,
            muted: Colors.black54,
          );
  }
}

class MypageProfileSection extends StatelessWidget {
  final Map<String, dynamic> data;
  final bool isMyPage;
  final String userId;
  final bool isPublic; // 公開・非公開の状態

  const MypageProfileSection({
    super.key,
    required this.data,
    required this.isMyPage,
    required this.userId,
    required this.isPublic,
  });

  static Color get primaryBlue => AppColors.primary;

  void _openEditScreen(BuildContext context) {
    if (!isMyPage) return;

    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => ProfileEditScreen(data: data)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = _MypageColors.of(context);

    final String grade = data["grade"] ?? "未設定";
    final String goal = data["goal"] ?? "未設定";
    // 自由項目（見出しと中身。プロフィール編集で書く）
    final customFields = CustomProfileField.read(data["customFields"]);

    // 他人のページかつ非公開の場合かどうか
    final bool isPrivateOther = !isMyPage && !isPublic;

    // 自分のページだけ、項目を押すと編集画面へ
    final VoidCallback? onEdit = isMyPage
        ? () => _openEditScreen(context)
        : null;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ------------------------------------------
          // プロフィールアクション（うすい青の丸いボタン）
          // ------------------------------------------
          Row(
            children: [
              Expanded(
                child: isMyPage
                    ? _ActionButton(
                        icon: AppIcons.chartBar,
                        text: "プロフィール分析",
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  ProfileAnalysisScreen(userId: userId),
                            ),
                          );
                        },
                      )
                    // 他の人のページ：相手との関係で「友達申請・申請中・承認する・友達」
                    : _FriendButton(userId: userId, data: data),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: isMyPage
                    ? _ActionButton(
                        icon: AppIcons.pencilSimple,
                        text: "プロフィール編集",
                        onTap: () => _openEditScreen(context),
                      )
                    // 他の人のページ：送れるならチャットへ。送れなければ、うすく出す
                    : _MessageButton(userId: userId, data: data),
              ),

              // 他の人のページだけ「応援」（1人1日1回まで）
              if (!isMyPage) ...[
                const SizedBox(width: 10),
                Expanded(child: _CheerButton(userId: userId)),
              ],
            ],
          ),

          const SizedBox(height: 26),

          // ------------------------------------------
          // プロフィール項目
          // ------------------------------------------
          _SectionTitle(title: "プロフィール", color: colors.text),

          const SizedBox(height: 8),

          Column(
            children: [
              _ProfileRow(
                icon: AppIcons.graduationCap,
                title: "学年・職種",
                value: grade,
                colors: colors,
                onTap: onEdit,
              ),
              _ProfileRow(
                icon: AppIcons.flag,
                iconColor: AppColors.red,
                title: "学習目標",
                value: goal,
                colors: colors,
                onTap: onEdit,
              ),

              // 自由項目（見出しも中身も、その人が書いたもの）
              for (int i = 0; i < customFields.length; i++)
                _ProfileRow(
                  icon: AppIcons.textAlignLeft,
                  iconColor: AppColors.green,
                  title: customFields[i].label,
                  value: customFields[i].value,
                  colors: colors,
                  onTap: onEdit,
                ),

              // 自分のページでは、自由項目を足す入口を出す
              if (isMyPage && customFields.length < CustomProfileField.maxCount)
                _ProfileRow(
                  icon: AppIcons.plus,
                  iconColor: AppColors.primary,
                  title: "自由項目を足す",
                  value: "",
                  showValue: false,
                  colors: colors,
                  onTap: onEdit,
                ),
            ],
          ),

          const SizedBox(height: 22),

          // ------------------------------------------
          // 学習記録（非公開の場合は、記録の代わりに案内を出す）
          // ------------------------------------------
          if (isPrivateOther)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: SizedBox(
                width: double.infinity,
                child: EmptyMessage(
                  icon: AppIcons.lock,
                  text: "このユーザーは学習記録を非公開にしています",
                ),
              ),
            )
          else
            RecentRecordsSection(
              cardColor: colors.card,
              textColor: colors.text,
              secondaryColor: colors.secondary,
              userId: userId,
              flat: true,
            ),
        ],
      ),
    );
  }
}

// ======================================================
// 見出し
// ======================================================

class _SectionTitle extends StatelessWidget {
  final String title;
  final Color color;

  const _SectionTitle({required this.title, required this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.zero,
      child: Text(
        title,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }
}

// ======================================================
// アクションボタン（うすい青の丸いボタン）
// ======================================================

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback onTap;

  // 青くする（「応援済み」など）
  final bool highlighted;

  // 文字とアイコンをうすくする（今は使えないボタン。押すと理由を出す）
  final bool dimmed;

  // highlighted のとき、青ではなく赤にする（「応援済み」）
  final bool red;

  const _ActionButton({
    required this.icon,
    required this.text,
    required this.onTap,
    this.highlighted = false,
    this.dimmed = false,
    this.red = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final deep = context.pal.primaryText;

    final background = highlighted
        ? (red
              ? AppColors.red.withValues(alpha: isDark ? 0.2 : 0.1)
              : AppColors.primary)
        : context.pal.primarySoft;
    final foreground = highlighted
        ? (red ? AppColors.red : Colors.white)
        : dimmed
        ? context.pal.muted
        : deep;

    return SizedBox(
      height: 46,
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(23),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8),
        ),
        // 入りきらないときだけ縮める
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(icon, size: 18),

              const SizedBox(width: 7),

              Text(
                text,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ======================================================
// 友達ボタン（他の人のページ）
// ・友達になっている       → 「友達」（青。押すと友達をやめられる）
// ・相手から申請が届いている → 「承認する」（押すと確認してから友達になる）
// ・自分が申請を送っている  → 「申請中」（押すと申請を取り消せる）
// ・どれでもない           → 「友達申請」（申請を送る確認を出す）
// ======================================================

class _FriendButton extends StatefulWidget {
  final String userId;
  final Map<String, dynamic> data;

  const _FriendButton({required this.userId, required this.data});

  @override
  State<_FriendButton> createState() => _FriendButtonState();
}

class _FriendButtonState extends State<_FriendButton> {
  final String? _me = FirebaseAuth.instance.currentUser?.uid;

  // Stream は1回だけ作る（親が作りなおされても、読みなおさない）
  late final Stream<bool> _isFriend;
  late final Stream<bool> _sentByMe;
  late final Stream<bool> _receivedFromThem;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) {
    return FirebaseFirestore.instance.collection('users').doc(uid);
  }

  @override
  void initState() {
    super.initState();

    final me = _me;

    if (me == null) {
      _isFriend = Stream.value(false);
      _sentByMe = Stream.value(false);
      _receivedFromThem = Stream.value(false);
      return;
    }

    // 読めないとき（ルールで止められたときなど）は「なし」として扱う
    Stream<bool> exists(DocumentReference<Map<String, dynamic>> doc) {
      return doc.snapshots().map((snap) => snap.exists).handleError((_) {});
    }

    _isFriend = exists(_userDoc(me).collection('friends').doc(widget.userId));
    _sentByMe = exists(
      _userDoc(widget.userId).collection('friend_requests').doc(me),
    );
    _receivedFromThem = exists(
      _userDoc(me).collection('friend_requests').doc(widget.userId),
    );
  }

  String get _name {
    return (widget.data['username'] ?? widget.data['name'] ?? 'このユーザー')
        .toString();
  }

  // 相手からの申請を承認する（できたらボタンが「友達」に変わる）
  Future<void> _accept() {
    return FriendActionDialog.show(
      context,
      data: widget.data,
      title: '友達申請',
      message: '友達申請が届いています。\n承認しますか？',
      okText: '承認する',
      errorText: '承認できませんでした',
      onOk: () => FriendRequestNotification.accept(
        senderId: widget.userId,
        requestId: widget.userId,
        fallbackName: _name,
      ),
    );
  }

  // 友達をやめる（できたらボタンが「友達申請」に戻る）
  // 自分の friends と相手の friends の両方から消す
  Future<void> _unfriend() async {
    final me = _me;

    if (me == null) return;

    await FriendActionDialog.show(
      context,
      data: widget.data,
      title: '友達をやめる',
      message: '友達をやめますか？\nおたがいの友達一覧から消えます',
      okText: 'やめる',
      danger: true,
      errorText: '友達をやめられませんでした',
      onOk: () async {
        final batch = FirebaseFirestore.instance.batch();

        batch.delete(_userDoc(me).collection('friends').doc(widget.userId));
        batch.delete(_userDoc(widget.userId).collection('friends').doc(me));

        await batch.commit();
      },
    );
  }

  // 自分が送った申請を取り消す（できたらボタンが「友達申請」に戻る）
  Future<void> _cancel() async {
    final me = _me;

    if (me == null) return;

    await FriendActionDialog.show(
      context,
      data: widget.data,
      title: '申請の取り消し',
      message: '友達申請を取り消しますか？',
      okText: '取り消す',
      danger: true,
      errorText: '取り消せませんでした',
      onOk: () => _userDoc(
        widget.userId,
      ).collection('friend_requests').doc(me).delete(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<bool>(
      stream: _isFriend,
      builder: (context, friendSnap) {
        return StreamBuilder<bool>(
          stream: _receivedFromThem,
          builder: (context, receivedSnap) {
            return StreamBuilder<bool>(
              stream: _sentByMe,
              builder: (context, sentSnap) {
                final isFriend = friendSnap.data ?? false;
                final received = receivedSnap.data ?? false;
                final sent = sentSnap.data ?? false;

                if (isFriend) {
                  return _ActionButton(
                    icon: AppIcons.users,
                    text: "友達",
                    onTap: _unfriend,
                  );
                }

                if (received) {
                  return _ActionButton(
                    icon: AppIcons.userCheck,
                    text: "承認する",
                    highlighted: true,
                    onTap: _accept,
                  );
                }

                if (sent) {
                  return _ActionButton(
                    icon: AppIcons.clock,
                    text: "申請中",
                    onTap: _cancel,
                  );
                }

                return _ActionButton(
                  icon: AppIcons.userPlus,
                  text: "友達申請",
                  highlighted: true,
                  onTap: () {
                    FriendRequestDialog.show(
                      context,
                      userId: widget.userId,
                      data: widget.data,
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}

// ======================================================
// メッセージボタン（他の人のページ）
// ・送れるとき（友達、または相手が友達以外からも受け取る設定）は、
//   押すと1対1のチャット（chat_room_screen.dart）を開く
// ・送れないときは、文字をうすくして鍵のマークを出す
//   押すと「メッセージはまだ送れません」と理由を出す
// ・送れるかどうかは chat_permission.dart の CanMessageBuilder で調べる
// ======================================================

class _MessageButton extends StatelessWidget {
  final String userId;
  final Map<String, dynamic> data;

  const _MessageButton({required this.userId, required this.data});

  String get _name {
    return (data['name'] ?? data['username'] ?? 'ユーザー').toString();
  }

  void _openChat(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatRoomScreen(userName: _name, userId: userId),
      ),
    );
  }

  // 送れないときの説明
  void _showCannotMessage(BuildContext context) {
    final p = context.pal;

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: p.card,
          surfaceTintColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 40),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.primary, width: 2),
                  ),
                  child: AppIcon(
                    AppIcons.lock,
                    size: 30,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'メッセージはまだ送れません',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: p.text,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '$_nameさんは、友達からのメッセージだけを\n受け取る設定にしています。\n友達になると、メッセージを送れます',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.55,
                    color: p.secondary,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      shape: const StadiumBorder(),
                    ),
                    child: const Text(
                      '閉じる',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return CanMessageBuilder(
      userId: userId,
      builder: (context, canMessage, loading) {
        return _ActionButton(
          icon: canMessage || loading ? AppIcons.chatCircle : AppIcons.lock,
          text: "メッセージ",
          dimmed: !canMessage && !loading,
          onTap: loading
              ? () {}
              : canMessage
              ? () => _openChat(context)
              : () => _showCannotMessage(context),
        );
      },
    );
  }
}

// ======================================================
// 応援ボタン（他の人のページ）
// 今日まだ応援していなければ「応援する」、応援したら「応援済み」（青）
// ======================================================

class _CheerButton extends StatefulWidget {
  final String userId;

  const _CheerButton({required this.userId});

  @override
  State<_CheerButton> createState() => _CheerButtonState();
}

class _CheerButtonState extends State<_CheerButton> {
  // Stream は1回だけ作る（親が作りなおされても、読みなおさない）
  late final Stream<bool> _cheeredToday = ProfileActivity.cheeredTodayStream(
    widget.userId,
  );

  bool _sending = false;

  Future<void> _cheer() async {
    if (_sending) return;

    setState(() => _sending = true);

    try {
      await ProfileActivity.cheer(widget.userId);
    } catch (e) {
      // 失敗したときは「応援する」のまま（もう一度押せる）
      debugPrint('応援できませんでした: $e');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<bool>(
      stream: _cheeredToday,
      builder: (context, snapshot) {
        final cheered = snapshot.data ?? false;

        return _ActionButton(
          icon: cheered ? AppIcons.heartFill : AppIcons.heart,
          text: cheered ? "応援済み" : "応援する",
          highlighted: cheered,
          red: true,
          onTap: cheered ? () {} : _cheer,
        );
      },
    );
  }
}

// ======================================================
// プロフィール統計（友達・応援・目標達成。青いカードの中なので白い文字）
// ======================================================

class ProfileStatsSection extends StatelessWidget {
  final String userId;

  // 目標達成の数を、記録を読まずに出すときの数（非公開のほかの人）。
  // null のときは、記録を読んで数える
  final int? savedAchievedDays;

  const ProfileStatsSection({
    super.key,
    required this.userId,
    this.savedAchievedDays,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('friends')
          .snapshots(),

      builder: (context, friendSnapshot) {
        final friendCount = friendSnapshot.data?.docs.length ?? 0;

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          // 非公開のほかの人の記録は読めないので、読みにいかない
          stream: savedAchievedDays != null
              ? Stream.empty()
              : FirebaseFirestore.instance
                    .collection('users')
                    .doc(userId)
                    .collection('studyRecords')
                    .snapshots(),

          builder: (context, recordSnapshot) {
            int achievementDays = savedAchievedDays ?? 0;

            if (savedAchievedDays == null && recordSnapshot.hasData) {
              achievementDays = recordSnapshot.data!.docs.where((doc) {
                final data = doc.data();

                return data['goalAchieved'] == true;
              }).length;
            }

            return Container(
              padding: EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.primaryDeep,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  // ======================================
                  // 友達
                  // ======================================
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => AllFriendsScreen(userId: userId),
                          ),
                        );
                      },

                      child: _ProfileStatItem(
                        count: friendCount.toString(),
                        label: "友達",
                      ),
                    ),
                  ),

                  // ======================================
                  // 応援
                  // ======================================
                  Expanded(
                    child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: ProfileActivity.cheersOf(userId).snapshots(),
                      builder: (context, cheerSnapshot) {
                        return _ProfileStatItem(
                          count: (cheerSnapshot.data?.docs.length ?? 0)
                              .toString(),
                          label: "応援",
                        );
                      },
                    ),
                  ),

                  // ======================================
                  // 目標達成
                  // ======================================
                  Expanded(
                    child: _ProfileStatItem(
                      count: achievementDays.toString(),
                      label: "目標達成",
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _ProfileStatItem extends StatelessWidget {
  final String count;
  final String label;
  const _ProfileStatItem({required this.count, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          count,
          style: GoogleFonts.outfit(
            fontSize: 26,
            height: 1.2,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),

        SizedBox(height: 1),

        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            color: Colors.white,
            fontWeight: FontWeight.w500,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

// ======================================================
// プロフィール項目（左に丸いアイコン、右に項目名と値を上下に）
// ======================================================
class _ProfileRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final _MypageColors colors;
  final VoidCallback? onTap;

  // 左のアイコンの色（ふだんは青）
  final Color? iconColor;

  // 右の値を出すか（「自由項目を足す」の行では出さない）
  final bool showValue;

  const _ProfileRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.colors,
    this.onTap,
    this.iconColor,
    this.showValue = true,
  });

  @override
  Widget build(BuildContext context) {
    final isUnset = value.trim().isEmpty || value == "未設定";

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            SizedBox(
              width: 28,
              child: AppIcon(
                icon,
                size: 24,
                color: iconColor ?? AppColors.primary,
              ),
            ),

            const SizedBox(width: 14),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: showValue ? 12.5 : 15,
                      color: colors.secondary,
                    ),
                  ),
                  if (showValue)
                    Text(
                      isUnset ? "未設定" : value,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        color: isUnset ? colors.muted : colors.text,
                        fontWeight: isUnset
                            ? FontWeight.normal
                            : FontWeight.bold,
                      ),
                    ),
                ],
              ),
            ),

            // 押して編集できるとき（自分のページ）だけ「>」を出す
            if (onTap != null) ...[
              const SizedBox(width: 4),
              AppIcon(AppIcons.caretRight, color: colors.muted, size: 22),
            ],
          ],
        ),
      ),
    );
  }
}
