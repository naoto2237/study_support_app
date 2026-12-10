// ======================================================================
// 【画面】ルームの中
//
// 主なクラス: RoomSpaceScreen
// 開き方: 「作成」タブ・「検索」タブ・ルーム作成後
// ・学習タイマー：ホームのタイマーと同じもの（services/study_timer_remote.dart）
//   ルームで始めても止めても、ホームと同じように学習記録に保存される
// ・今日の学習時間と、目標までの残り（ホームと同じ値）
// ・タイマーの下で、今から勉強する教科をえらべる（ホームと同じ subject_picker.dart）
// ・下の帯のチャット・共有ノート・メンバーを押すと、大きな画面で開く（room_feature_screen.dart）
// ・画面の地は、メインの色から作る深い色（夜の机のような、静かな画面）
// ・右上のメニュー：ルームの情報、ルームから退出
// ・左上の矢印（スマホの戻る操作も）を押すと、ルームから退出するか確かめる
// ・旧ファイル名: room_space.dart
// ======================================================================

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:study_support_app/main.dart'
    show dailyTargetHours, todayStudySeconds;
import 'package:study_support_app/screens/link/room/space/room_chat_screen.dart';
import 'package:study_support_app/screens/link/room/space/room_feature_screen.dart';
import 'package:study_support_app/screens/link/room/space/room_member_screen.dart';
import 'package:study_support_app/screens/link/room/space/room_share_note_screen.dart';
import 'package:study_support_app/screens/record/comparison/compare_user_picker.dart'
    show PartnerAvatar;
import 'package:study_support_app/services/study_timer_remote.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/error_dialog.dart';
import 'package:study_support_app/screens/home/subject_picker.dart';
import 'package:study_support_app/theme/app_palette.dart';

class RoomSpaceScreen extends StatefulWidget {
  final String roomTitle;
  final String roomId;

  const RoomSpaceScreen({
    super.key,
    required this.roomTitle,
    required this.roomId,
  });

  @override
  State<RoomSpaceScreen> createState() => _RoomSpaceScreenState();
}

class _RoomSpaceScreenState extends State<RoomSpaceScreen> {
  // 中身の幅のいちばん大きい値（パソコンなど広い画面でも、これより広げない）
  static const double _maxWidth = 600;

  // 描き直すたびに作り直さないよう、最初に1回だけ作る
  late final DocumentReference<Map<String, dynamic>> _roomRef;
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _roomStream;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _memberStream;

  // メンバーのプロフィール（名前・アイコン・勉強中か）。変わったらすぐ出し直す
  final Map<String, StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>>
  _userSubscriptions = {};
  final Map<String, Map<String, dynamic>> _users = {};

  // 今いるメンバーのプロフィールを受け取る（いなくなった人の分はやめる）
  void _watchUsers(Set<String> uids) {
    _userSubscriptions.removeWhere((uid, subscription) {
      if (uids.contains(uid)) return false;
      subscription.cancel();
      _users.remove(uid);
      return true;
    });

    for (final uid in uids) {
      if (_userSubscriptions.containsKey(uid)) continue;

      _userSubscriptions[uid] = FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .snapshots()
          .listen((doc) {
            if (!mounted) return;
            setState(() => _users[uid] = doc.data() ?? {});
          }, onError: (Object e) => debugPrint('メンバーを読み込めませんでした: $e'));
    }
  }

  @override
  void dispose() {
    for (final subscription in _userSubscriptions.values) {
      subscription.cancel();
    }
    super.dispose();
  }

  @override
  void initState() {
    super.initState();

    _roomRef = FirebaseFirestore.instance
        .collection('rooms')
        .doc(widget.roomId);

    _roomStream = _roomRef.snapshots();

    _memberStream = _roomRef
        .collection('members')
        .orderBy('joinedAt')
        .snapshots();
  }

  // ============================================================
  // 色（メインの色から作る。テーマの色を変えても合う）
  // ============================================================

  // 画面の地：メインの色を、夜の机のような深い色にしたもの
  Color get _field {
    final h = HSLColor.fromColor(AppColors.primaryStrong);
    return h
        .withLightness(0.15)
        .withSaturation((h.saturation * 0.75).clamp(0.0, 1.0))
        .toColor();
  }

  // 地より一段明るい面（リセット・進み具合の土台）
  Color get _fieldRaised =>
      HSLColor.fromColor(_field).withLightness(0.22).toColor();

  // 地の上の明るい色（勉強中の人の輪・進み具合）
  Color get _glow =>
      HSLColor.fromColor(AppColors.primary).withLightness(0.74).toColor();

  // 地の上の、少し弱い文字
  Color get _softText {
    final h = HSLColor.fromColor(AppColors.primary);
    return h
        .withLightness(0.84)
        .withSaturation((h.saturation * 0.6).clamp(0.0, 1.0))
        .toColor();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _roomStream,
      builder: (context, roomSnapshot) {
        final roomData = roomSnapshot.data?.data();

        // 作った人がルームを消したとき（スマホに残っていた古い情報ではないとき）
        final snapshot = roomSnapshot.data;
        if (snapshot != null &&
            !snapshot.exists &&
            !snapshot.metadata.isFromCache) {
          _leaveDeletedRoom();
        }

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _memberStream,
          builder: (context, memberSnapshot) {
            final memberDocs = memberSnapshot.data?.docs ?? [];
            if (memberSnapshot.hasData) {
              _watchUsers({for (final doc in memberDocs) doc.id});
            }
            final ownerId = (roomData?['ownerId'] ?? '').toString();

            // 左上の矢印（とスマホの戻る操作）を押したら、退出するか確かめる
            return PopScope(
              canPop: false,
              onPopInvokedWithResult: (didPop, _) {
                if (!didPop) _showExitDialog();
              },
              child: Scaffold(
                backgroundColor: _field,
                appBar: _buildAppBar(roomData, memberDocs.length),
                // 自分のタイマーを動かしたら、すぐ「勉強中」にする
                body: ValueListenableBuilder<bool>(
                  valueListenable: StudyTimerRemote.isRunning,
                  builder: (context, running, _) => Column(
                    children: [
                      // 上：集中の画面（低い画面では、ここだけスクロールする）
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            return SingleChildScrollView(
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: constraints.maxHeight,
                                ),
                                child: Center(
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: _maxWidth,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        20,
                                        4,
                                        20,
                                        20,
                                      ),
                                      child: _buildFocus(
                                        memberDocs,
                                        ownerId: ownerId,
                                        isMeStudying: running,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),

                      // 下：チャット・共有ノート・メンバー
                      _buildBottomBar(),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ============================================================
  // 上の帯：ルーム名と「公開・〇人」、右上のメニュー
  // ============================================================

  PreferredSizeWidget _buildAppBar(
    Map<String, dynamic>? roomData,
    int memberCount,
  ) {
    final title = (roomData?['title'] ?? widget.roomTitle).toString();
    final isPublic = roomData?['isPublic'] ?? true;

    return AppBar(
      backgroundColor: _field,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 0,
      // 深い色の地なので、上の時計や電池の表示は白
      systemOverlayStyle: SystemUiOverlayStyle.light,
      iconTheme: const IconThemeData(color: Colors.white),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 1),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(
                isPublic ? AppIcons.globe : AppIcons.lock,
                size: 13,
                color: _softText,
              ),
              const SizedBox(width: 3),
              Text(
                "${isPublic ? "公開" : "非公開"}・$memberCount人",
                style: TextStyle(color: _softText, fontSize: 12),
              ),
            ],
          ),
        ],
      ),
      actions: [
        IconButton(
          icon: const AppIcon(AppIcons.dotsThreeVertical, color: Colors.white),
          onPressed: () => _showMenu(roomData, memberCount),
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  // ============================================================
  // 集中の画面：いっしょにいる人・教科・タイマー・開始と停止
  // ============================================================

  Widget _buildFocus(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> memberDocs, {
    required String ownerId,
    required bool isMeStudying,
  }) {
    final me = FirebaseAuth.instance.currentUser?.uid;

    bool isStudying(String uid) => uid == me
        ? isMeStudying
        : StudyTimerRemote.studyingSinceOf(_users[uid]) != null;

    final sorted = _sortedMembers(memberDocs, ownerId, isStudying);
    final studyingCount = sorted.where((d) => isStudying(d.id)).length;

    // 丸は7人まで。それより多いときは「+3」のように出す
    final shown = sorted.take(7).toList();
    final more = sorted.length - shown.length;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // いっしょにいる人（勉強中の人は明るい輪、休んでいる人はうすく）
        Semantics(
          button: true,
          label: "メンバーを見る",
          child: InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: _openMembers,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Column(
                children: [
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final doc in shown)
                        _presenceAvatar(
                          icon: (_users[doc.id]?['icon'] ?? '').toString(),
                          on: isStudying(doc.id),
                        ),
                      if (more > 0)
                        Container(
                          width: 34,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _fieldRaised,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            "+$more",
                            style: TextStyle(
                              color: _softText,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    studyingCount == 0
                        ? "${sorted.length}人のルーム"
                        : "$studyingCount人がいっしょに勉強中",
                    style: TextStyle(
                      color: _softText,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        const SizedBox(height: 30),

        // 今から勉強する教科（ホームと同じ。えらぶとホームも変わる）
        const SubjectPicker(onSky: true),

        const SizedBox(height: 10),

        // 「残りの時間」（時間を決めて計るとき）
        ValueListenableBuilder<bool>(
          valueListenable: StudyTimerRemote.isCountdown,
          builder: (context, isCountdown, _) => isCountdown
              ? Text(
                  "残りの時間",
                  style: TextStyle(
                    color: _softText,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                )
              : const SizedBox.shrink(),
        ),

        // 時間（ホームのタイマーと同じもの）
        FittedBox(
          fit: BoxFit.scaleDown,
          child: ValueListenableBuilder<String>(
            valueListenable: StudyTimerRemote.timeText,
            builder: (context, time, _) => Text(
              time,
              style: GoogleFonts.outfit(
                color: Colors.white,
                fontSize: 72,
                fontWeight: FontWeight.w300,
                height: 1.1,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),

        const SizedBox(height: 4),

        // 今日の学習時間と、目標までの残り
        ValueListenableBuilder<double>(
          valueListenable: dailyTargetHours,
          builder: (context, targetHours, _) {
            return ValueListenableBuilder<int>(
              valueListenable: todayStudySeconds,
              builder: (context, studySeconds, _) {
                final goalSeconds = (targetHours * 3600).round();
                final remaining = goalSeconds - studySeconds;
                final progress = goalSeconds > 0
                    ? (studySeconds / goalSeconds).clamp(0.0, 1.0)
                    : 0.0;

                final goalText = goalSeconds <= 0
                    ? "目標は未設定"
                    : (remaining <= 0
                          ? "今日の目標を達成！"
                          : "目標まで あと${_durationLabel(remaining)}");

                return Column(
                  children: [
                    Text(
                      "今日 ${_studyTimeLabel(studySeconds)}　$goalText",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: _softText, fontSize: 13.5),
                    ),
                    if (goalSeconds > 0) ...[
                      const SizedBox(height: 14),
                      SizedBox(
                        width: 220,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 5,
                            color: _glow,
                            backgroundColor: _fieldRaised,
                          ),
                        ),
                      ),
                    ],
                  ],
                );
              },
            );
          },
        ),

        const SizedBox(height: 28),

        // 開始・停止（まん中）と、リセット（右の小さな丸）
        ValueListenableBuilder<bool>(
          // ホームのタイマーがまだ準備できていないときは押せない
          valueListenable: StudyTimerRemote.isAttached,
          builder: (context, isAttached, _) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(width: 62),
                _startStopButton(running: isMeStudying, enabled: isAttached),
                const SizedBox(width: 14),
                Tooltip(
                  message: "リセット",
                  child: Material(
                    color: _fieldRaised,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: isAttached ? StudyTimerRemote.reset : null,
                      child: SizedBox.square(
                        dimension: 48,
                        child: Center(
                          child: AppIcon(
                            AppIcons.arrowClockwise,
                            size: 22,
                            color: isAttached ? Colors.white : _softText,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),

        const SizedBox(height: 14),

        Text(
          "ホームのタイマーと同じです。止めると学習記録に残ります",
          textAlign: TextAlign.center,
          style: TextStyle(color: _softText, fontSize: 11, height: 1.4),
        ),
      ],
    );
  }

  // 開始・停止の白いボタン
  Widget _startStopButton({required bool running, required bool enabled}) {
    final ink = _field;

    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Material(
        color: Colors.white,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: enabled
              ? (running ? StudyTimerRemote.stop : StudyTimerRemote.start)
              : null,
          child: SizedBox(
            width: 160,
            height: 54,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AppIcon(
                  running ? AppIcons.pauseFill : AppIcons.playFill,
                  size: 20,
                  color: ink,
                ),
                const SizedBox(width: 6),
                Text(
                  running ? "停止" : "開始",
                  style: TextStyle(
                    color: ink,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // いっしょにいる人の丸（勉強中は明るい輪をつける）
  Widget _presenceAvatar({required String icon, required bool on}) {
    return Container(
      width: 34,
      height: 34,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: on ? _glow : Colors.transparent,
      ),
      child: Opacity(
        opacity: on ? 1 : 0.4,
        child: PartnerAvatar(icon: icon, radius: 15),
      ),
    );
  }

  // 勉強中の人、オーナー、参加した順にならべる
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _sortedMembers(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> memberDocs,
    String ownerId,
    bool Function(String uid) isStudying,
  ) {
    int rank(String uid) => isStudying(uid) ? 0 : (uid == ownerId ? 1 : 2);
    final order = {for (final (i, doc) in memberDocs.indexed) doc.id: i};
    return [...memberDocs]..sort((a, b) {
      final byRank = rank(a.id).compareTo(rank(b.id));
      return byRank != 0 ? byRank : order[a.id]!.compareTo(order[b.id]!);
    });
  }

  // 「2時間15分」「45分」のような書き方（1分未満は「0分」）
  String _durationLabel(int seconds) {
    final h = seconds ~/ 3600;
    final m = seconds ~/ 60 % 60;

    if (h == 0) return "$m分";
    if (m == 0) return "$h時間";
    return "$h時間$m分";
  }

  // 今日の学習時間の書き方（ホームとそろえる）
  // 1時間未満は秒まで「30分45秒」、1時間以上は秒を出さない「2時間30分」
  String _studyTimeLabel(int seconds) {
    final h = seconds ~/ 3600;
    final m = seconds ~/ 60 % 60;
    final s = seconds % 60;

    if (h == 0) return "$m分$s秒";
    return "$h時間$m分";
  }

  // ============================================================
  // 下の帯：チャット・共有ノート・メンバー（押すと大きな画面で開く）
  // ============================================================

  Widget _buildBottomBar() {
    final p = context.pal;

    return Container(
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxWidth),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                children: [
                  // チャットはオレンジ、共有ノートは緑、メンバーは青（アイコンだけに使う色）
                  _bottomButton(
                    // ルームのチャットは大勢で話すので、吹き出しが2つのアイコン
                    icon: AppIcons.chatsCircle,
                    title: "チャット",
                    color: AppColors.orange,
                    onTap: _openChat,
                  ),
                  _bottomButton(
                    icon: AppIcons.notepad,
                    title: "共有ノート",
                    color: AppColors.green,
                    onTap: _openNotes,
                  ),
                  _bottomButton(
                    icon: AppIcons.usersThree,
                    title: "メンバー",
                    color: AppColors.primary,
                    onTap: _openMembers,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _bottomButton({
    required IconData icon,
    required String title,
    required Color color,
    required VoidCallback onTap,
  }) {
    final p = context.pal;

    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: SizedBox(
          height: 68,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AppIcon(icon, color: color, size: 26),
              const SizedBox(height: 5),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  title,
                  maxLines: 1,
                  style: TextStyle(
                    color: p.text,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openMembers() {
    _openFeatureScreen(
      title: "メンバー",
      child: RoomMemberScreen(roomId: widget.roomId),
    );
  }

  void _openChat() {
    _openFeatureScreen(
      title: "チャット",
      child: RoomChatScreen(roomId: widget.roomId),
    );
  }

  void _openNotes() {
    _openFeatureScreen(
      title: "共有ノート",
      child: RoomShareNoteScreen(roomId: widget.roomId),
    );
  }

  // ============================================================
  // 各機能を専用画面として開く
  // ============================================================

  void _openFeatureScreen({required String title, required Widget child}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RoomFeatureScreen(title: title, child: child),
      ),
    );
  }

  // ============================================================
  // 右上のメニュー
  // ============================================================

  void _showMenu(Map<String, dynamic>? roomData, int memberCount) {
    final p = context.pal;

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      backgroundColor: p.card,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: AppIcon(AppIcons.info, color: AppColors.primary),
                title: Text("ルームの情報", style: TextStyle(color: p.text)),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _showRoomInfo(roomData, memberCount);
                },
              ),
              ListTile(
                leading: AppIcon(AppIcons.signOut, color: AppColors.red),
                title: Text("ルームから退出", style: TextStyle(color: AppColors.red)),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _showExitDialog();
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  void _showRoomInfo(Map<String, dynamic>? roomData, int memberCount) {
    final p = context.pal;

    final title = (roomData?['title'] ?? widget.roomTitle).toString();
    final description = (roomData?['description'] ?? '').toString().trim();
    final isPublic = roomData?['isPublic'] ?? true;
    final createdAt = roomData?['createdAt'];

    Widget infoLine(String label, String value) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 72,
              child: Text(
                label,
                style: TextStyle(color: p.secondary, fontSize: 13),
              ),
            ),
            Expanded(
              child: Text(
                value,
                style: TextStyle(color: p.text, fontSize: 13, height: 1.5),
              ),
            ),
          ],
        ),
      );
    }

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: p.card,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            title,
            style: TextStyle(
              color: p.text,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              infoLine("説明", description.isEmpty ? "なし" : description),
              infoLine("公開", isPublic ? "公開ルーム" : "非公開ルーム"),
              infoLine("メンバー", "$memberCount人"),
              if (createdAt is Timestamp)
                infoLine("作成日", _dateLabel(createdAt.toDate())),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(
                "閉じる",
                style: TextStyle(
                  color: AppColors.primaryInk,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  String _dateLabel(DateTime date) {
    return "${date.year}年${date.month}月${date.day}日";
  }

  // ============================================================
  // ルームから退出
  // ============================================================

  // ルームが消されていたら、1回だけ知らせて、外へ戻る
  bool _roomGone = false;

  void _leaveDeletedRoom() {
    if (_roomGone) return;
    _roomGone = true;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;

      // ルームの中で開いている画面（チャット・メニューなど）を閉じて、ルームに戻る
      final navigator = Navigator.of(context);
      final route = ModalRoute.of(context);
      navigator.popUntil((r) => r == route || r.isFirst);

      await showErrorDialog(context, 'このルームは、作った人が削除しました。');

      // ルームを閉じる
      if (mounted && route != null && route.isActive) {
        navigator.removeRoute(route);
      }
    });
  }

  void _showExitDialog() {
    final p = context.pal;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: p.card,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            "ルームから退出",
            style: TextStyle(
              color: p.text,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Text(
            "このルームから退出しますか？",
            style: TextStyle(color: p.text, fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text("キャンセル", style: TextStyle(color: p.secondary)),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                _leaveRoom();
              },
              child: Text(
                "退出する",
                style: TextStyle(
                  color: AppColors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _leaveRoom() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      await _roomRef.collection('members').doc(user.uid).delete();

      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      debugPrint("ルームの退出に失敗しました: $e");

      if (!mounted) return;

      final p = context.pal;

      showDialog(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: p.card,
          surfaceTintColor: Colors.transparent,
          content: Text(
            "ルームから退出できませんでした。\n通信の状態を確かめて、もう一度お試しください。",
            style: TextStyle(color: p.text, fontSize: 14, height: 1.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text("閉じる", style: TextStyle(color: AppColors.primaryInk)),
            ),
          ],
        ),
      );
    }
  }
}
