// ======================================================================
// 【しくみ】Firestore のデータをまとめて消す
//
// 主な関数: deleteCollection / deleteRoomCompletely / deleteQuestionCompletely /
//          deleteMyAnswersAndReplies
// 使う場所: room_card.dart（ルームの削除）／qna_screen.dart（質問の削除）／
//          account_deleter.dart（アカウントの削除）
// ・Firestore では、ドキュメントを消しても、その下のコレクションは残る。
//   そのため、下のコレクションを先に1件ずつ消す
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';

// コレクションの中のドキュメントを、すべて消す
// （一度にまとめて消せるのは500件までなので、200件ずつ消す）
Future<void> deleteCollection(
  CollectionReference<Map<String, dynamic>> collection,
) async {
  while (true) {
    final snapshot = await collection.limit(200).get();

    if (snapshot.docs.isEmpty) return;

    final batch = FirebaseFirestore.instance.batch();

    for (final doc in snapshot.docs) {
      batch.delete(doc.reference);
    }

    await batch.commit();
  }
}

// ルームを、中のデータ（チャット・共有ノート・メンバー）ごと消す
// メンバーと本体は最後に消す（途中で失敗しても、ルームが一覧に残り、やり直せる）
Future<void> deleteRoomCompletely(
  DocumentReference<Map<String, dynamic>> roomRef,
) async {
  for (final name in const ["messages", "notes", "members"]) {
    await deleteCollection(roomRef.collection(name));
  }

  await roomRef.delete();
}

// Q&A の質問を、回答・返信ごと消す（質問を書いた人だけができる）
Future<void> deleteQuestionCompletely(
  DocumentReference<Map<String, dynamic>> questionRef,
) async {
  final answers = await questionRef.collection("answers").get();
  for (final answer in answers.docs) {
    await deleteCollection(answer.reference.collection("replies"));
  }
  await deleteCollection(questionRef.collection("answers"));

  await questionRef.delete();
}

// ほかの人の質問に書いた、自分の回答と返信を消す（アカウントを消すとき）
// 自分の回答についた返信も、いっしょに消す
Future<void> deleteMyAnswersAndReplies(String uid) async {
  final questions = await FirebaseFirestore.instance
      .collection("questions")
      .get();

  for (final question in questions.docs) {
    final answers = await question.reference.collection("answers").get();

    for (final answer in answers.docs) {
      final replies = answer.reference.collection("replies");

      if (answer.data()["userId"] == uid) {
        await deleteCollection(replies);
        final batch = FirebaseFirestore.instance.batch();
        batch.delete(answer.reference);
        batch.update(question.reference, {
          "answerCount": FieldValue.increment(-1),
        });
        await batch.commit();
        continue;
      }

      final mine = await replies.where("userId", isEqualTo: uid).get();
      for (final reply in mine.docs) {
        await reply.reference.delete();
      }
    }
  }
}
