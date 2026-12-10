// ======================================================================
// 【部品】上の帯（AppBar）のチャットのマーク
//
// 主なクラス: ChatButton
// 使う画面: ホーム・Link・学習記録
// ・まだ読んでいないメッセージがあると、マークの右上に赤い丸で数を出す（10以上は「9+」）
//   数えるもの: users/{自分}/chats/{相手}.unread の合計
//   （相手がメッセージを送ると 1 増え、その人とのチャットを開くと 0 になる。chat_room_screen.dart）
// ・押すとチャット一覧（chat_list_screen.dart）を開く
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/screens/chat/chat_list_screen.dart';
import 'package:study_support_app/screens/notification/notification_bell.dart';

class ChatButton extends StatefulWidget {
  // マークの色（青い帯の上では白）
  final Color color;

  // 赤い丸のふちの色（帯の色に合わせると、丸がマークから浮いて見える）
  final Color badgeBorderColor;

  const ChatButton({
    super.key,
    this.color = Colors.white,
    required this.badgeBorderColor,
  });

  @override
  State<ChatButton> createState() => _ChatButtonState();
}

class _ChatButtonState extends State<ChatButton> {
  // Stream は1回だけ作る（画面が作りなおされても、読みなおさない）
  late final Stream<int> _unread;

  @override
  void initState() {
    super.initState();

    final uid = FirebaseAuth.instance.currentUser?.uid;

    _unread = uid == null
        ? Stream.value(0)
        : FirebaseFirestore.instance
              .collection('users')
              .doc(uid)
              .collection('chats')
              .snapshots()
              .map(
                (snap) => snap.docs.fold<int>(
                  0,
                  (total, doc) =>
                      total + ((doc.data()['unread'] as num?)?.toInt() ?? 0),
                ),
              );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<int>(
      stream: _unread,
      builder: (context, snapshot) {
        final count = snapshot.data ?? 0;

        return IconButton(
          tooltip: 'チャット',
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ChatListScreen()),
            );
          },
          icon: Stack(
            clipBehavior: Clip.none,
            children: [
              AppIcon(AppIcons.chatCircle, size: 25, color: widget.color),
              if (count > 0)
                Positioned(
                  right: -5,
                  top: -4,
                  child: CountBadge(
                    count: count,
                    borderColor: widget.badgeBorderColor,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
