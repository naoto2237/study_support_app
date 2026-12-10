// ======================================================================
// 【しくみ】Q&A の通知（回答・返信がついたことを、相手に知らせる）
//
// 主なクラス: QnaNotifier
// ・回答がついたとき → 質問した人に「質問に回答しました」
// ・返信がついたとき → 回答した人と質問した人に「返信しました」
// ・アプリの中の通知（ベル）だけ。自分には送らない
// ・保存する場所: users/{相手}/notifications
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class QnaNotifier {
  QnaNotifier._();

  static const answer = 'qna_answer';
  static const reply = 'qna_reply';

  // 通知を送る。失敗しても、回答や返信そのものは送れているので、止めない
  static Future<void> send({
    required String type,
    required String myUid,
    required String myName,
    required String questionId,
    required Iterable<String> to,
    // どの回答か（回答のときは、その回答。返信のときは、返信をつけた回答）
    required String answerId,
    // 返信のとき、どの返信か
    String? replyId,
  }) async {
    // 回答・返信が本当にあって、自分が書いたものかを、Firestore の決まりで確かめる
    // （そのため、回答や返信の場所を通知に入れる）
    // 質問の題名は入れない（通知の画面で、質問から読む）
    // 1人ずつ待たずに、全員分を出す（圏外でも、スマホの中にすぐ残る）
    final users = FirebaseFirestore.instance.collection('users');
    await Future.wait([
      for (final uid in receivers(to, myUid))
        users
            .doc(uid)
            .collection('notifications')
            .add({
              'type': type,
              'userId': myUid,
              'userName': myName,
              'questionId': questionId,
              'answerId': answerId,
              'replyId': ?replyId,
              'isRead': false,
              'createdAt': FieldValue.serverTimestamp(),
            })
            .then<void>(
              (_) {},
              onError: (Object e) => debugPrint('Q&Aの通知を送れませんでした: $e'),
            ),
    ]);
  }

  // 届ける相手（自分をのぞき、同じ人には1回だけ）
  static Set<String> receivers(Iterable<String> to, String myUid) =>
      to.where((uid) => uid.isNotEmpty && uid != myUid).toSet();
}
