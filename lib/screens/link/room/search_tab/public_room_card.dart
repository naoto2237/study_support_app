// ======================================================================
// 【部品】公開ルームのカード1枚分（「検索」タブの一覧に表示）
//
// 主なクラス: PublicRoomCard
// ・ルームへの参加、「入る」でルームの中（room_space_screen.dart）へ
// ・見た目は room_card_body.dart（「作成」タブのカードと同じ形）
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:study_support_app/services/save_or_queue.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/theme/confirm_dialog.dart';
import 'package:study_support_app/screens/link/room/space/room_space_screen.dart';
import 'package:study_support_app/screens/link/room/room_card_body.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/error_dialog.dart';

// =============================================================
// 自分がもう参加しているルームか（Link のおすすめで、まだ参加していないルームを先に出すために使う）
// ・ルームごとに1回だけ読んで覚えておく。参加したらすぐ true にする
// =============================================================

class JoinedRooms {
  JoinedRooms._();

  // ルームの id → 参加しているか（読みおわったものだけ入る）
  static final ValueNotifier<Map<String, bool>> known = ValueNotifier({});

  // まだ調べていないルームについて、参加しているかを読む
  static void check(Iterable<String> roomIds) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    for (final id in roomIds.where(_asked.add)) {
      FirebaseFirestore.instance
          .collection('rooms')
          .doc(id)
          .collection('members')
          .doc(uid)
          .get()
          .then(
            (doc) => known.value = {...known.value, id: doc.exists},
            onError: (Object e) {
              // 読めないときは、参加していないとして出す
              debugPrint('参加しているか読めませんでした: $e');
              known.value = {...known.value, id: false};
            },
          );
    }
  }

  // 一度読みに行ったルーム（二度読まないため）
  static final Set<String> _asked = {};

  static void mark(String roomId) {
    known.value = {...known.value, roomId: true};
  }
}

// =============================================================
// 公開ルームカード
// =============================================================

class PublicRoomCard extends StatelessWidget {
  final String title;
  final String roomId;
  final String ownerId;
  final String description;
  final List<String> tags;

  // 自分が作ったルーム（「参加」ではなく、灰色で「自分のルーム」と出す）
  final bool isMine;

  const PublicRoomCard({
    super.key,
    required this.title,
    required this.roomId,
    this.ownerId = "",
    this.description = "",
    this.tags = const [],
    this.isMine = false,
  });

  // ===========================================================
  // ルーム参加
  // ===========================================================

  Future<void> _joinRoom(BuildContext context) async {
    try {
      // -------------------------------------------------------
      // ユーザー取得
      // -------------------------------------------------------

      User? user = FirebaseAuth.instance.currentUser;

      // ログインしていなければ匿名ログイン
      if (user == null) {
        final credential = await FirebaseAuth.instance.signInAnonymously();

        user = credential.user;
      }

      if (user == null) {
        throw Exception("ユーザー情報を取得できませんでした");
      }

      // -------------------------------------------------------
      // ルーム取得
      // -------------------------------------------------------

      final roomRef = FirebaseFirestore.instance
          .collection("rooms")
          .doc(roomId);

      final roomSnapshot = await roomRef.get().timeout(
        const Duration(seconds: 15),
      );

      if (!roomSnapshot.exists) {
        throw Exception("このルームは存在しません");
      }

      final data = roomSnapshot.data() as Map<String, dynamic>;

      // -------------------------------------------------------
      // 公開ルームか確認
      // -------------------------------------------------------

      final bool isPublic = data["isPublic"] ?? false;

      if (!isPublic) {
        throw Exception("このルームは非公開です");
      }

      // -------------------------------------------------------
      // membersにユーザー追加
      // -------------------------------------------------------

      // まだメンバーでないときだけ、参加した時刻を入れる
      // （入るたびに入れると、参加した時刻が今に変わり、
      //   ルームの「最近のできごと」に「参加しました」が何度も出てしまう）
      final memberRef = roomRef.collection("members").doc(user.uid);
      final memberSnapshot = await memberRef.get().timeout(
        const Duration(seconds: 15),
      );

      if (!memberSnapshot.exists) {
        await saveOrQueue(
          memberRef.set({"joinedAt": FieldValue.serverTimestamp()}),
        );
      }
      JoinedRooms.mark(roomId);

      // -------------------------------------------------------
      // RoomSpaceScreenへ
      // -------------------------------------------------------

      if (!context.mounted) return;

      Navigator.push(
        context,

        MaterialPageRoute(
          builder: (_) => RoomSpaceScreen(
            roomTitle: data["title"] ?? title,

            roomId: roomId,
          ),
        ),
      );
    } catch (e) {
      debugPrint("ルームへの参加に失敗しました: $e");

      if (!context.mounted) return;

      showErrorDialog(context, "ルームに参加できませんでした。\n通信の状態を確かめて、もう一度お試しください。");
    }
  }

  // ===========================================================
  // Build（見た目は room_card_body.dart。「作成」タブのカードと同じ形）
  // ===========================================================

  @override
  Widget build(BuildContext context) {
    return RoomCardBody(
      roomId: roomId,
      title: title,
      description: description,
      tags: tags,
      isPublic: true,
      ownerId: ownerId,
      onTap: () => _confirmAndJoin(context),

      // 下の青い「参加」ボタン（横いっぱい・高さ32・角丸8）
      // どのルームでも同じ見た目・同じ動き（押すと確かめてから入る）
      // 自分が作ったルームだけは、押せない灰色の「自分のルーム」にする
      action: isMine
          ? _mineLabel(context)
          : SizedBox(
              height: 32,
              child: ElevatedButton(
                onPressed: () => _confirmAndJoin(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text(
                  "参加",
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
            ),
    );
  }

  // 自分が作ったルームのしるし（ボタンと同じ大きさの灰色の面）
  Widget _mineLabel(BuildContext context) {
    final p = context.pal;
    return Container(
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: HomeTone.fill(context),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        "自分のルーム",
        style: TextStyle(
          color: p.secondary,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // 確かめてから参加する
  Future<void> _confirmAndJoin(BuildContext context) async {
    // ほかの画面と同じ確かめの画面（showConfirmDialog）
    final result = await showConfirmDialog(
      context,
      title: "ルームに入る",
      message: "「$title」に入りますか？",
      okText: "入る",
    );

    if (result == true && context.mounted) {
      await _joinRoom(context);
    }
  }
}
