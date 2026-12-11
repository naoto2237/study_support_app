// ======================================================================
// 【画面】通知
//
// 主なクラス: NotificationScreen / _NotificationRow（通知1件分）
// 開き方: ホーム・Link・学習記録の上の通知ベル（notification_bell.dart）
// ・出す通知:
//     友達申請（friend_requests）… 下に「拒否」「承認」ボタン
//     友達になりました（notifications の type: friend_accepted）
//     質問に回答がついた・返信がついた（type: qna_answer / qna_reply）
//     （応援の通知は送らない。前に届いた type: cheer の通知も出さない）
// ・新しい通知（この画面を開いたときに、まだ読んでいなかったもの）は
//   右に青い点を出す（カードはいつも白）。開いたら既読にする（ベルの赤い数が消える）
// ・相手の名前・アイコンは、相手の今のプロフィールから出す
// ・行を押すと、相手のページ（Q&A の通知は、その質問）を開く
// ・ブロックした人の通知は出さない（友達申請をのぞく）
// ======================================================================

import 'dart:async';

import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/theme/error_dialog.dart';
import 'package:study_support_app/screens/link/qna_screen.dart';
import 'package:study_support_app/services/block_list.dart';
import 'package:study_support_app/services/qna_notifier.dart';
import 'package:study_support_app/screens/link/user_profile_screen.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/empty_message.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:study_support_app/screens/notification/friend_request_notification.dart';
import 'package:study_support_app/theme/app_colors.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  final String? _uid = FirebaseAuth.instance.currentUser?.uid;

  // Stream は1回だけ作る
  Stream<QuerySnapshot<Map<String, dynamic>>>? _requests;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _notifications;

  // この画面を開いたときに、まだ読んでいなかった通知（"kind/id" の形）
  final Set<String> _newKeys = {};

  @override
  void initState() {
    super.initState();

    final uid = _uid;

    if (uid == null) return;

    final me = FirebaseFirestore.instance.collection('users').doc(uid);

    _requests = me
        .collection('friend_requests')
        .orderBy('createdAt', descending: true)
        .snapshots();

    _notifications = me
        .collection('notifications')
        .orderBy('createdAt', descending: true)
        // 古いものまで全部は読まない
        .limit(50)
        .snapshots();

    _markRead(me.collection('friend_requests'), 'friend_request');
    _markRead(me.collection('notifications'), 'notification');
  }

  final List<StreamSubscription<Object?>> _unreadSubs = [];

  // まだ読んでいない通知を覚えてから、まとめて既読にする
  // （画面を開いている間に届いたものも、その場で既読にする）
  void _markRead(CollectionReference<Map<String, dynamic>> list, String kind) {
    _unreadSubs.add(
      list.where('isRead', isEqualTo: false).snapshots().listen((snap) async {
        if (snap.docs.isEmpty) return;

        final keys = snap.docs.map((doc) => '$kind/${doc.id}').toSet();

        // もう既読にしはじめたものは、くり返さない
        final isNew = !_newKeys.containsAll(keys);
        if (!isNew) return;

        if (mounted) setState(() => _newKeys.addAll(keys));

        final batch = FirebaseFirestore.instance.batch();

        for (final doc in snap.docs.take(400)) {
          batch.update(doc.reference, {'isRead': true});
        }

        try {
          await batch.commit();
        } catch (e) {
          debugPrint('通知を既読にできませんでした: $e');
        }
      }, onError: (Object e) => debugPrint('通知を既読にできませんでした: $e')),
    );
  }

  @override
  void dispose() {
    for (final sub in _unreadSubs) {
      sub.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return Scaffold(
      backgroundColor: HomeTone.bg(context),

      appBar: AppBar(
        titleSpacing: 0,
        backgroundColor: HomeTone.bg(context),
        surfaceTintColor: Colors.transparent,
        elevation: 0,

        leading: IconButton(
          icon: AppIcon(AppIcons.arrowLeft, color: p.text),
          onPressed: () {
            Navigator.pop(context);
          },
        ),

        title: Text(
          '通知',
          // 字を大きくする設定でも、右のアイコンにぶつからないよう 1.3倍まで
          textScaler: MediaQuery.textScalerOf(
            context,
          ).clamp(maxScaleFactor: 1.3),
          style: TextStyle(
            color: p.text,
            fontSize: 21,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),

      body: _uid == null
          ? const EmptyMessage(icon: AppIcons.signIn, text: 'ログインしてください')
          : _buildList(),
    );
  }

  Widget _buildList() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _requests,
      builder: (context, requestSnapshot) {
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _notifications,
          builder: (context, notificationSnapshot) {
            if (requestSnapshot.hasError || notificationSnapshot.hasError) {
              return const EmptyMessage(
                icon: AppIcons.cloudSlash,
                text: '通知を読み込めませんでした',
              );
            }

            // 読み込み中
            if (!requestSnapshot.hasData || !notificationSnapshot.hasData) {
              return Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              );
            }

            final items = <_NotificationItem>[];

            // 友達申請（返事をしていないものだけ）
            for (final doc in requestSnapshot.data!.docs) {
              final data = doc.data();

              if ((data['status'] ?? 'pending') != 'pending') continue;

              items.add(
                _NotificationItem(
                  kind: _Kind.friendRequest,
                  id: doc.id,
                  userId: (data['senderId'] ?? doc.id).toString(),
                  savedName: (data['senderName'] ?? 'ユーザー').toString(),
                  savedIcon: (data['senderIcon'] ?? '').toString(),
                  createdAt: data['createdAt'],
                  isNew: _newKeys.contains('friend_request/${doc.id}'),
                ),
              );
            }

            // そのほかの通知（友達になった・Q&A）
            for (final doc in notificationSnapshot.data!.docs) {
              final data = doc.data();

              final kind = switch (data['type']) {
                'friend_accepted' => _Kind.friendAccepted,
                QnaNotifier.answer => _Kind.answer,
                QnaNotifier.reply => _Kind.reply,
                _ => null,
              };

              if (kind == null) continue;

              if (BlockList.isBlocked((data['userId'] ?? '').toString())) {
                continue;
              }

              items.add(
                _NotificationItem(
                  kind: kind,
                  id: doc.id,
                  userId: (data['userId'] ?? '').toString(),
                  savedName: (data['userName'] ?? 'ユーザー').toString(),
                  savedIcon: (data['userIcon'] ?? '').toString(),
                  createdAt: data['createdAt'],
                  isNew: _newKeys.contains('notification/${doc.id}'),
                  questionId: (data['questionId'] ?? '').toString(),
                  questionTitle: (data['questionTitle'] ?? '').toString(),
                ),
              );
            }

            // 通知なし
            if (items.isEmpty) {
              return const EmptyMessage(
                icon: AppIcons.bell,
                text: '通知はありません',
                subText: '友達申請や、質問への回答が届くと、\nここに表示されます',
              );
            }

            // 新しい順（書きこんだ直後で時刻がまだないものは、いちばん上）
            items.sort((a, b) => b.time.compareTo(a.time));

            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(0, 4, 0, 32),
              itemCount: items.length,
              itemBuilder: (context, i) => _NotificationRow(
                key: ValueKey('${items[i].kind.name}/${items[i].id}'),
                item: items[i],
              ),
            );
          },
        );
      },
    );
  }
}

// ======================================================
// 通知1件分のデータ
// ======================================================

enum _Kind { friendRequest, friendAccepted, answer, reply }

class _NotificationItem {
  final _Kind kind;
  final String id;
  final String userId;
  final String savedName;
  final String savedIcon;
  final dynamic createdAt;
  final bool isNew;

  // Q&A の通知のときだけ（どの質問か）
  final String questionId;
  final String questionTitle;

  const _NotificationItem({
    required this.kind,
    required this.id,
    required this.userId,
    required this.savedName,
    required this.savedIcon,
    required this.createdAt,
    required this.isNew,
    this.questionId = '',
    this.questionTitle = '',
  });

  DateTime get time {
    final t = createdAt;
    return t is Timestamp ? t.toDate() : DateTime.now();
  }
}

// ======================================================
// 通知1件分の行
// 左に相手のアイコン、まん中に文と時刻、右に新しい印（青い点）
// 友達申請のときは、文の下に「拒否」「承認」ボタン
// ======================================================

class _NotificationRow extends StatefulWidget {
  final _NotificationItem item;

  const _NotificationRow({super.key, required this.item});

  @override
  State<_NotificationRow> createState() => _NotificationRowState();
}

class _NotificationRowState extends State<_NotificationRow> {
  _NotificationItem get item => widget.item;

  // 相手の今の名前・アイコン（描き直すたびに読み直さないよう、1回だけ作る）
  late final Stream<DocumentSnapshot<Map<String, dynamic>>>? _user =
      item.userId.isEmpty
      ? null
      : FirebaseFirestore.instance
            .collection('users')
            .doc(item.userId)
            .snapshots();

  // Q&A の通知に出す、質問の今の題名（通知には題名を入れず、質問から読む）
  // 古い通知で質問を読めないときは、通知に保存した題名
  late final Future<String> _title = item.questionId.isEmpty
      ? Future.value('')
      : FirebaseFirestore.instance
            .collection('questions')
            .doc(item.questionId)
            .get()
            .then(
              (doc) =>
                  doc.exists ? Question.fromFirestore(doc).displayTitle : '',
              onError: (Object _) => item.questionTitle,
            );

  // 「たった今」「5分前」「3時間前」「2日前」「11月3日」
  static String _timeAgo(DateTime time) {
    final diff = DateTime.now().difference(time);

    if (diff.inMinutes < 1) return 'たった今';
    if (diff.inHours < 1) return '${diff.inMinutes}分前';
    if (diff.inDays < 1) return '${diff.inHours}時間前';
    if (diff.inDays < 7) return '${diff.inDays}日前';

    return '${time.month}月${time.day}日';
  }

  // 文の後ろの部分（名前のあと）
  String get _message {
    switch (item.kind) {
      case _Kind.friendRequest:
        return 'さんから友達申請が届きました';
      case _Kind.friendAccepted:
        return 'さんと友達になりました';
      case _Kind.answer:
        return 'さんが質問に回答しました';
      case _Kind.reply:
        return 'さんが返信しました';
    }
  }

  IconData get _kindIcon {
    switch (item.kind) {
      case _Kind.friendRequest:
        return AppIcons.userPlus;
      case _Kind.friendAccepted:
        return AppIcons.users;
      case _Kind.answer:
        return AppIcons.question;
      case _Kind.reply:
        return AppIcons.arrowBendUpLeft;
    }
  }

  // 押したとき：Q&A の通知は質問を、ほかは相手のページを開く
  Future<void> _open(BuildContext context) async {
    if (item.questionId.isEmpty) {
      openUserProfile(context, item.userId);
      return;
    }

    try {
      final doc = await FirebaseFirestore.instance
          .collection('questions')
          .doc(item.questionId)
          .get();

      if (!context.mounted) return;

      if (!doc.exists) {
        await showErrorDialog(context, 'この質問は、もう削除されています。');
        return;
      }

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              QnaDetailScreen(question: Question.fromFirestore(doc)),
        ),
      );
    } catch (e) {
      debugPrint('質問を開けませんでした: $e');
      if (context.mounted) {
        await showErrorDialog(context, '質問を開けませんでした。もう一度ためしてください。');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      // 読めないときは、通知に保存した名前
      stream: _user,
      builder: (context, snapshot) {
        final data = snapshot.data?.data();

        final String name =
            (data?['name'] ?? data?['username'] ?? item.savedName).toString();
        final String icon = (data?['icon'] ?? item.savedIcon).toString();

        return Material(
          color: HomeTone.bg(context),
          child: InkWell(
            onTap: item.userId.isEmpty ? null : () => _open(context),
            child: Container(
              padding: const EdgeInsets.fromLTRB(17, 13, 17, 13),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 相手のアイコンと、通知の種類の小さい印
                  SizedBox(
                    width: 48,
                    height: 48,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // 白い縁（暗い画面ではカードの色）
                        // （うすい青の面の上でも、アイコンの形がわかるようにする）
                        Container(
                          width: 48,
                          height: 48,
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: HomeTone.bg(context),
                            shape: BoxShape.circle,
                          ),
                          child: CircleAvatar(
                            radius: 24,
                            backgroundColor: HomeTone.fill(context),
                            backgroundImage: icon.isNotEmpty
                                ? NetworkImage(icon)
                                : null,
                            child: icon.isEmpty
                                ? NoPhotoMark(diameter: 48)
                                : null,
                          ),
                        ),
                        Positioned(
                          right: -3,
                          bottom: -3,
                          child: Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: HomeTone.bg(context),
                                width: 2,
                              ),
                            ),
                            child: AppIcon(
                              _kindIcon,
                              size: 11,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(width: 12),

                  // 文・時刻・ボタン
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              TextSpan(text: _message),
                            ],
                          ),
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.4,
                            color: p.text,
                          ),
                        ),

                        FutureBuilder<String>(
                          future: _title,
                          builder: (context, title) {
                            final text = title.data ?? '';
                            if (text.isEmpty) return const SizedBox.shrink();
                            return Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                text,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: p.secondary,
                                ),
                              ),
                            );
                          },
                        ),

                        const SizedBox(height: 3),

                        Text(
                          _timeAgo(item.time),
                          style: TextStyle(fontSize: 12, color: p.muted),
                        ),

                        if (item.kind == _Kind.friendRequest) ...[
                          const SizedBox(height: 10),
                          FriendRequestNotification(
                            requestId: item.id,
                            senderId: item.userId,
                            senderName: name,
                          ),
                        ],
                      ],
                    ),
                  ),

                  // 新しい通知の印
                  if (item.isNew)
                    Padding(
                      padding: const EdgeInsets.only(left: 8, top: 6),
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
