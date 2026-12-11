// ======================================================================
// 【部品】友達申請の「拒否」「承認」ボタンと、その処理
//
// 主なクラス: FriendRequestNotification
// ・FriendRequestNotification.accept() … 承認（相手のマイページの「承認する」からも使う）
//   friends に追加し、おたがいに「友達になりました」の通知を残し、申請を消す
// ・FriendRequestNotification.reject() … 拒否（申請を消す）
// ・ウィジェットとしては、通知画面の友達申請の行の下に出す2つのボタン
//   行の見た目（アイコン・名前・時刻）は notification_screen.dart
// ・うまくいったときもメッセージは出さない（通知の一覧から消える）
// ======================================================================

import 'package:flutter/material.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:study_support_app/services/save_or_queue.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/error_dialog.dart';

class FriendRequestNotification extends StatefulWidget {
  final String requestId;
  final String senderId;
  final String senderName;

  const FriendRequestNotification({
    super.key,
    required this.requestId,
    required this.senderId,
    required this.senderName,
  });

  // =========================================================
  // 友達申請を承認する処理（相手のマイページの「承認する」からも使う）
  // 成功したら相手の名前を返す。失敗したら例外を投げる
  // =========================================================
  static Future<String> accept({
    required String senderId,
    required String requestId,
    String fallbackName = 'ユーザー',
  }) async {
    final currentUser = FirebaseAuth.instance.currentUser;

    if (currentUser == null) {
      throw StateError('ログインしていません');
    }

    final myUid = currentUser.uid;

    // =====================================================
    // 自分の情報を取得
    // =====================================================
    // （圏外のときは、ここで失敗にする。とちゅうまで書いて止まらないように）
    final mySnapshot = await serverOnly(
      FirebaseFirestore.instance.collection('users').doc(myUid).get,
    );

    final myData = mySnapshot.data();

    final myName = myData?['username'] ?? myData?['name'] ?? 'ユーザー';

    // =====================================================
    // 申請してきた相手の情報を取得
    // =====================================================
    final senderSnapshot = await FirebaseFirestore.instance
        .collection('users')
        .doc(senderId)
        .get();

    final senderData = senderSnapshot.data();

    final String actualSenderName =
        senderData?['username'] ?? senderData?['name'] ?? fallbackName;

    // =====================================================
    // 自分の friends に相手を登録
    // =====================================================
    await FirebaseFirestore.instance
        .collection('users')
        .doc(myUid)
        .collection('friends')
        .doc(senderId)
        .set({
          'userId': senderId,
          'username': actualSenderName,
          'createdAt': FieldValue.serverTimestamp(),
        });

    // =====================================================
    // 相手の friends に自分を登録
    // =====================================================
    await FirebaseFirestore.instance
        .collection('users')
        .doc(senderId)
        .collection('friends')
        .doc(myUid)
        .set({
          'userId': myUid,
          'username': myName,
          'createdAt': FieldValue.serverTimestamp(),
        });

    // =====================================================
    // 申請した相手に承認通知を送る
    // （もう友達にはなれているので、通知を送れなくても先へ進む）
    // =====================================================
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(senderId)
          .collection('notifications')
          .add({
            'type': 'friend_accepted',
            'userId': myUid,
            'userName': myName,
            'userIcon': myData?['icon'] ?? '',
            'isRead': false,
            'createdAt': FieldValue.serverTimestamp(),
          });

      // =====================================================
      // 自分の通知にも「友達になりました」を残す
      // （通知画面では、友達申請の行がこの通知に変わって見える）
      // 自分で承認したので、はじめから既読にする（ベルの数は増やさない）
      // =====================================================
      await FirebaseFirestore.instance
          .collection('users')
          .doc(myUid)
          .collection('notifications')
          .add({
            'type': 'friend_accepted',
            'userId': senderId,
            'userName': actualSenderName,
            'userIcon': senderData?['icon'] ?? '',
            'isRead': true,
            'createdAt': FieldValue.serverTimestamp(),
          });
    } catch (e) {
      debugPrint('友達になった通知を送れませんでした: $e');
    }

    // =====================================================
    // 友達申請を削除
    // =====================================================
    await FirebaseFirestore.instance
        .collection('users')
        .doc(myUid)
        .collection('friend_requests')
        .doc(requestId)
        .delete();

    return actualSenderName;
  }

  // =========================================================
  // 友達申請を拒否する処理（申請を消す）
  // =========================================================
  static Future<void> reject(String requestId) async {
    final currentUser = FirebaseAuth.instance.currentUser;

    if (currentUser == null) {
      throw StateError('ログインしていません');
    }

    await saveOrQueue(
      FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .collection('friend_requests')
          .doc(requestId)
          .delete(),
    );
  }

  @override
  State<FriendRequestNotification> createState() =>
      _FriendRequestNotificationState();
}

class _FriendRequestNotificationState extends State<FriendRequestNotification> {
  // 押したあと、終わるまで両方のボタンを押せなくする
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, String label) async {
    if (_busy) return;

    setState(() => _busy = true);

    try {
      // できたら通知の一覧から消える
      await action();
    } catch (e) {
      // 失敗したときは通知が残る（もう一度押せる）
      debugPrint('友達申請の$labelに失敗しました: $e');
      if (mounted) {
        showErrorDialog(context, '$labelできませんでした。\n通信の状態を確かめて、もう一度お試しください。');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // ほかの灰色・青のボタンと同じ（高さ36・角丸8・14 w600）
    return Row(
      children: [
        // 拒否
        Expanded(
          child: SizedBox(
            height: 36,
            child: FilledButton(
              onPressed: _busy
                  ? null
                  : () => _run(
                      () => FriendRequestNotification.reject(widget.requestId),
                      '拒否',
                    ),
              style: FilledButton.styleFrom(
                // ほかの灰色のボタンと同じ、黒い字（Instagram の「削除」と同じ）
                backgroundColor: HomeTone.fill(context),
                foregroundColor: context.pal.text,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text(
                '拒否',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ),

        const SizedBox(width: 8),

        // 承認
        Expanded(
          child: SizedBox(
            height: 36,
            child: FilledButton(
              onPressed: _busy
                  ? null
                  : () => _run(
                      () => FriendRequestNotification.accept(
                        senderId: widget.senderId,
                        requestId: widget.requestId,
                        fallbackName: widget.senderName,
                      ),
                      '承認',
                    ),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text(
                '承認',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
