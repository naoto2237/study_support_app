// ======================================================================
// 【部品】ルームの中の「チャット」
//
// 主なクラス: RoomChatScreen / RoomChatBubble（吹き出し）
// ・使うデータ: rooms/{id}/messages, users
// ・見た目は友達とのチャット（chat/chat_room_screen.dart）とそろえる
//   自分：右に青い吹き出し／相手：上にアイコンと名前、その下に吹き出し
//   時刻は吹き出しの横の下。新しいメッセージは、いちばん下（入力欄の上）
// ・下の入力欄は、RoomFeatureScreen がキーボードで背景を動かさないため、
//   キーボードの高さぶんを自分で上げる（_ChatInputArea）
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:study_support_app/services/save_or_queue.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/screens/record/comparison/compare_user_picker.dart'
    show PartnerAvatar;
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/empty_message.dart';
import 'package:study_support_app/services/block_list.dart';
import 'package:study_support_app/screens/safety/report_block_menu.dart';
import 'package:study_support_app/screens/link/user_profile_screen.dart';
import 'package:study_support_app/screens/chat/date_divider.dart';
import 'package:study_support_app/theme/error_dialog.dart';

class RoomChatScreen extends StatefulWidget {
  final String roomId;

  const RoomChatScreen({super.key, required this.roomId});

  @override
  State<RoomChatScreen> createState() => _RoomChatScreenState();
}

class _RoomChatScreenState extends State<RoomChatScreen> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // 新しい順（いちばん新しいものを下に出すため、リストを下から並べる）
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _messageStream;

  // 送った人のアイコン（同じ人を何度も読まないよう、uid ごとに取っておく）
  final Map<String, Future<String>> _iconCache = {};

  bool _isSending = false;

  @override
  void initState() {
    super.initState();

    _messageStream = _firestore
        .collection('rooms')
        .doc(widget.roomId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .snapshots();

    // ブロックした人が変わったら、出しなおす
    BlockList.ids.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    BlockList.ids.removeListener(_refresh);
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<String> _iconOf(String uid) {
    return _iconCache.putIfAbsent(uid, () async {
      if (uid.isEmpty) return '';
      final doc = await _firestore.collection('users').doc(uid).get();
      return (doc.data()?['icon'] ?? '').toString();
    });
  }

  // =========================
  // メッセージ送信
  // =========================
  Future<void> _sendMessage() async {
    final message = _controller.text.trim();
    if (message.isEmpty || _isSending) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    _isSending = true;

    try {
      // 今のユーザー名（メッセージといっしょに保存する）
      final userDoc = await _firestore.collection('users').doc(user.uid).get();
      final userName = userDoc.data()?['name'] as String? ?? 'ユーザー';

      _controller.clear();

      await saveOrQueue(
        _firestore
            .collection('rooms')
            .doc(widget.roomId)
            .collection('messages')
            .add({
              'uid': user.uid,
              'name': userName,
              'message': message,
              'createdAt': FieldValue.serverTimestamp(),
            }),
        wait: const Duration(seconds: 2),
      );

      // いちばん新しいメッセージ（下のはし）へ
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
        );
      }
    } catch (e) {
      debugPrint('メッセージ送信エラー: $e');

      // 送れなかったときは、書いた文を入力欄に戻す
      if (!mounted) return;
      if (_controller.text.isEmpty) _controller.text = message;
      showErrorDialog(context, 'メッセージを送れませんでした。\n通信の状態を確かめて、もう一度お試しください。');
    } finally {
      _isSending = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;

    return Column(
      children: [
        // ==========================================
        // メッセージの一覧
        // ==========================================
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _messageStream,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const EmptyMessage(
                  icon: AppIcons.cloudSlash,
                  text: 'メッセージを読み込めませんでした',
                );
              }

              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                );
              }

              // ブロックした人のメッセージは出さない
              final messages = (snapshot.data?.docs ?? [])
                  .where(
                    (d) => !BlockList.isBlocked(
                      (d.data()['uid'] ?? '').toString(),
                    ),
                  )
                  .toList();

              if (messages.isEmpty) {
                return const EmptyMessage(
                  icon: AppIcons.chatsCircle,
                  text: 'まだメッセージはありません',
                  subText: '最初のメッセージを送ってみましょう',
                );
              }

              // 新しいメッセージを、いちばん下（入力欄のすぐ上）に出す（2026-12-11 に決定）
              // メッセージが少ないときは、下にくっつけず、上から並べる（2026-12-12）
              return Align(
                alignment: Alignment.topCenter,
                child: ListView.builder(
                  shrinkWrap: true,
                  controller: _scrollController,
                  reverse: true,
                  // 左は少しせまくして、相手のアイコンと名前を左に寄せる
                  padding: const EdgeInsets.fromLTRB(12, 12, 17, 12),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final data = messages[index].data();
                    final uid = (data['uid'] ?? '').toString();
                    final createdAt = data['createdAt'];

                    // 1つ前（上）のメッセージとちがう人なら、上のすき間を広くする
                    final olderUid = index + 1 < messages.length
                        ? (messages[index + 1].data()['uid'] ?? '').toString()
                        : null;

                    DateTime timeOf(Object? value) =>
                        value is Timestamp ? value.toDate() : DateTime.now();

                    // その日の最初のメッセージの上に、日付を出す
                    final time = timeOf(createdAt);
                    final isFirstOfDay =
                        index + 1 >= messages.length ||
                        !isSameDay(
                          timeOf(messages[index + 1].data()['createdAt']),
                          time,
                        );

                    final name = (data['name'] ?? 'ユーザー').toString();
                    final message = (data['message'] ?? '').toString();

                    final bubble = RoomChatBubble(
                      name: name,
                      message: message,
                      isMine: uid == currentUid,
                      // ほかの人のメッセージは、長押しで報告・ブロック
                      onLongPress: uid == currentUid || uid.isEmpty
                          ? null
                          : () => showReportBlockMenu(
                              context,
                              userId: uid,
                              userName: name,
                              target: ReportTarget.roomMessage,
                              path:
                                  'rooms/${widget.roomId}/messages/${messages[index].id}',
                              text: message,
                            ),
                      time: time,
                      onTapSender: () => openUserProfile(context, uid),
                      showSender: isFirstOfDay || olderUid != uid,
                      icon: _iconOf(uid),
                    );

                    return Column(
                      key: ValueKey(messages[index].id),
                      children: [
                        if (isFirstOfDay) DateDivider(date: time),
                        bubble,
                      ],
                    );
                  },
                ),
              );
            },
          ),
        ),

        // ==========================================
        // 入力欄
        // ==========================================
        _ChatInputArea(controller: _controller, onSend: _sendMessage),
      ],
    );
  }
}

// =====================================================
// 入力欄（友達とのチャットと同じ形）
// 入力欄：丸い形（入力中は青い枠。長い文は4行まで広がる）
// 送るボタン：青い丸に白い紙飛行機（何も入れていないときは灰色で押せない）
//
// MediaQuery（キーボードの高さ）はここだけで使う。
// そうすると、キーボードが開いたときにメッセージの一覧まで描き直さずにすむ
// =====================================================

class _ChatInputArea extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onSend;

  const _ChatInputArea({required this.controller, required this.onSend});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;

    // 入力欄は、両はしが丸い形（Instagram の DM と同じ）
    OutlineInputBorder pill(Color color, double width) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(22),
        borderSide: width == 0
            ? BorderSide.none
            : BorderSide(color: color, width: width),
      );
    }

    return Padding(
      padding: EdgeInsets.only(bottom: keyboardHeight),
      child: Container(
        decoration: BoxDecoration(
          color: HomeTone.bg(context),
          // 上に細い線（ここから下が入力の帯だと分かるように）
          border: Border(
            top: BorderSide(color: HomeTone.line(context), width: 0.5),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    minLines: 1,
                    maxLines: 4,
                    keyboardType: TextInputType.multiline,
                    cursorColor: AppColors.primary,
                    style: TextStyle(color: p.text, fontSize: 15),
                    decoration: InputDecoration(
                      hintText: 'メッセージを入力',
                      hintStyle: TextStyle(color: p.muted, fontSize: 15),
                      filled: true,
                      fillColor: HomeTone.fill(context),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 11,
                      ),
                      border: pill(Colors.transparent, 0),
                      enabledBorder: pill(Colors.transparent, 0),
                      focusedBorder: pill(Colors.transparent, 0),
                    ),
                  ),
                ),

                const SizedBox(width: 8),

                // 入力があるかどうかで、ボタンの色を変える
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: controller,
                  builder: (context, value, child) {
                    final canSend = value.text.trim().isNotEmpty;

                    return Material(
                      color: canSend
                          ? AppColors.primary
                          : HomeTone.fill(context),
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: canSend ? onSend : null,
                        child: SizedBox(
                          width: 42,
                          height: 42,
                          child: AppIcon(
                            AppIcons.paperPlaneRightFill,
                            size: 20,
                            color: canSend ? Colors.white : p.muted,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// =====================================================
// 吹き出し1つ分
// 自分：右に青い吹き出し（白い文字）
// 相手：上にアイコンと名前、その下にうすい灰色の吹き出し
//       アイコンと名前は、メッセージ1つずつにつける（省かない。2026-12-11 に決定）
//       showSender：前とちがう人のときは、上のすき間を少し広くする
// 時刻は吹き出しの横の下にそろえて小さく出す（自分は左、相手は右）
// =====================================================

class RoomChatBubble extends StatelessWidget {
  final String name;
  final String message;
  final bool isMine;
  final DateTime time;
  final bool showSender;
  final Future<String> icon;
  final VoidCallback? onLongPress;

  // 相手のアイコンを押したとき
  final VoidCallback? onTapSender;

  const RoomChatBubble({
    this.onLongPress,
    this.onTapSender,
    super.key,
    required this.name,
    required this.message,
    required this.isMine,
    required this.time,
    required this.showSender,
    required this.icon,
  });

  // 相手のアイコンの大きさ
  static const double _avatarRadius = 14;

  // 相手の吹き出しの、アイコンの左はしからの下げ幅
  static const double _bubbleIndent = 22;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    final timeText = '${time.hour}:${time.minute.toString().padLeft(2, '0')}';

    final timeLabel = Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 3.5),
      child: Text(timeText, style: TextStyle(color: p.muted, fontSize: 11)),
    );

    final bubble = Flexible(
      child: GestureDetector(
        onLongPress: onLongPress,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * (isMine ? 0.7 : 0.62),
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isMine ? AppColors.primary : HomeTone.fill(context),
              // AIサポートと同じく、角を1つだけ小さく丸めて「とがり」をつける
              // （自分は右上、相手は左上）
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(isMine ? 20 : 6),
                topRight: Radius.circular(isMine ? 6 : 20),
                bottomLeft: const Radius.circular(20),
                bottomRight: const Radius.circular(20),
              ),
            ),
            child: Text(
              message,
              style: TextStyle(
                color: isMine ? Colors.white : p.text,
                fontSize: 15,
                height: 1.4,
              ),
            ),
          ),
        ),
      ),
    );

    // ---------------- 自分 ----------------
    if (isMine) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [timeLabel, bubble],
        ),
      );
    }

    // ---------------- 相手 ----------------
    // 上にアイコンと名前を1行で、その下に吹き出し（メッセージ1つずつ。2026-12-11 に決定）
    return Padding(
      padding: EdgeInsets.only(top: showSender ? 10 : 6, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 押すと、その人のページを開く
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTapSender,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                FutureBuilder<String>(
                  future: icon,
                  builder: (context, snapshot) => PartnerAvatar(
                    icon: snapshot.data ?? '',
                    radius: _avatarRadius,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.secondary,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          // 吹き出しは、アイコンより少し右から始める
          Padding(
            padding: const EdgeInsets.only(left: _bubbleIndent),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [bubble, timeLabel],
            ),
          ),
        ],
      ),
    );
  }
}
