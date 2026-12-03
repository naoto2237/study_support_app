// ======================================================================
// 【しくみ】ブロックした人の一覧
//
// 主なクラス: BlockList
// 使う画面: 報告・ブロックのメニュー（report_block_menu.dart）、設定の「ブロックした人」、
//          Q&A・ルームのチャット・チャット一覧・ユーザー検索（ブロックした人を出さない）
// ・データ: users/{自分}/blocked/{相手}（name・createdAt）
// ・ログインしている間、自分の一覧をずっと見ていて、BlockList.ids が変わると画面も変わる
// ・ブロックすると、友達をやめ、おたがいの友達申請も消す
//   （ルールでも、ブロックしている・されている相手とは、メッセージも申請もできない）
// ======================================================================

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class BlockList {
  BlockList._();

  // ブロックしている人の uid
  static final ValueNotifier<Set<String>> ids = ValueNotifier(<String>{});

  static StreamSubscription<User?>? _authSub;
  static StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _listSub;

  static CollectionReference<Map<String, dynamic>> _collection(String uid) =>
      FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('blocked');

  // アプリの起動時に1回だけ呼ぶ（main.dart）
  static void start() {
    _authSub ??= FirebaseAuth.instance.authStateChanges().listen((user) {
      _listSub?.cancel();
      _listSub = null;
      ids.value = <String>{};
      if (user == null) return;

      _listSub = _collection(user.uid).snapshots().listen(
        (snap) => ids.value = snap.docs.map((d) => d.id).toSet(),
        onError: (Object e) => debugPrint('ブロックの一覧を読めませんでした: $e'),
      );
    });
  }

  static bool isBlocked(String uid) => ids.value.contains(uid);

  // ブロックする（友達をやめ、おたがいの友達申請も消す）
  static Future<void> block(String otherId, {String name = ''}) async {
    final me = FirebaseAuth.instance.currentUser?.uid;
    if (me == null || otherId.isEmpty || otherId == me) return;

    final users = FirebaseFirestore.instance.collection('users');
    final batch = FirebaseFirestore.instance.batch();

    batch.set(_collection(me).doc(otherId), {
      'name': name,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.delete(users.doc(me).collection('friends').doc(otherId));
    batch.delete(users.doc(otherId).collection('friends').doc(me));
    batch.delete(users.doc(me).collection('friend_requests').doc(otherId));
    batch.delete(users.doc(otherId).collection('friend_requests').doc(me));

    await batch.commit();

    // すぐに画面に反映する（一覧の読みなおしを待たない）
    ids.value = {...ids.value, otherId};
  }

  // ブロックをやめる（友達には、もどらない）
  static Future<void> unblock(String otherId) async {
    final me = FirebaseAuth.instance.currentUser?.uid;
    if (me == null) return;

    await _collection(me).doc(otherId).delete();
    ids.value = {...ids.value}..remove(otherId);
  }

  // 設定の「ブロックした人」で使う一覧（新しい順）
  static Stream<QuerySnapshot<Map<String, dynamic>>> watchList() {
    final me = FirebaseAuth.instance.currentUser?.uid;
    if (me == null) return const Stream.empty();
    return _collection(me).orderBy('createdAt', descending: true).snapshots();
  }
}
