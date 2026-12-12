// ======================================================================
// 【部品】自分のルームのカード1枚分（「作成」タブの一覧に表示）
//
// 主なクラス: RoomCard
// ・「入る」でルームの中（room_space_screen.dart）へ、ルームの削除
// ・見た目は room_card_body.dart（「検索」タブのカードと同じ形）
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:study_support_app/services/save_or_queue.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/screens/link/room/space/room_space_screen.dart';
import 'package:study_support_app/screens/link/room/room_card_body.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/confirm_dialog.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/error_dialog.dart';
import 'package:study_support_app/services/firestore_cleanup.dart';

// =============================================================
// ルームカード
// =============================================================

class RoomCard extends StatelessWidget {
  final String title;
  final bool isPublic;
  final String ownerId;
  final String docId;
  final String description;
  final List<String> tags;

  const RoomCard({
    super.key,
    required this.docId,
    required this.title,
    required this.isPublic,
    this.ownerId = "",
    this.description = "",
    this.tags = const [],
  });

  // ===========================================================
  // ルームを開く
  // ===========================================================

  Future<void> _openRoom(BuildContext context) async {
    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception("ログインしてください");
      }

      final roomRef = FirebaseFirestore.instance.collection("rooms").doc(docId);

      final roomSnapshot = await roomRef.get().timeout(
        const Duration(seconds: 15),
      );

      if (!roomSnapshot.exists) {
        throw Exception("このルームは存在しません");
      }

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

      if (!context.mounted) return;

      Navigator.push(
        context,

        MaterialPageRoute(
          builder: (_) => RoomSpaceScreen(roomTitle: title, roomId: docId),
        ),
      );
    } catch (e) {
      debugPrint("ルームを開けませんでした: $e");

      if (!context.mounted) return;

      showErrorDialog(context, "ルームを開けませんでした。\n通信の状態を確かめて、もう一度お試しください。");
    }
  }

  // ===========================================================
  // ルーム削除
  // ===========================================================

  Future<void> _deleteRoom(BuildContext context) async {
    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception("ログインしてください");
      }

      final roomRef = FirebaseFirestore.instance.collection("rooms").doc(docId);

      final roomSnapshot = await roomRef.get().timeout(
        const Duration(seconds: 15),
      );

      if (!roomSnapshot.exists) {
        throw Exception("このルームは存在しません");
      }

      final data = roomSnapshot.data() as Map<String, dynamic>;

      // -------------------------------------------------------
      // 自分のルームか確認
      // -------------------------------------------------------

      if (data["ownerId"] != user.uid) {
        throw Exception("自分が作成したルームではありません");
      }

      // 中のデータ（チャット・共有ノート・メンバー）ごと消す（firestore_cleanup.dart）
      // 消せたら、カードが一覧から消えるので、お知らせは出さない
      await deleteRoomCompletely(roomRef);
    } catch (e) {
      debugPrint("ルームの削除に失敗しました: $e");

      if (!context.mounted) return;

      showErrorDialog(context, "ルームを削除できませんでした。\n通信の状態を確かめて、もう一度お試しください。");
    }
  }

  // ===========================================================
  // Build（見た目は room_card_body.dart。「検索」タブのカードと同じ形）
  // ===========================================================

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return RoomCardBody(
      roomId: docId,
      title: title,
      description: description,
      tags: tags,
      isPublic: isPublic,
      ownerId: ownerId,

      // ルームを開く（確かめてから入る）
      onTap: () async {
        final result = await showConfirmDialog(
          context,
          title: "ルームに入る",
          message: "「$title」に入りますか？",
          okText: "入る",
        );

        if (result == true && context.mounted) {
          await _openRoom(context);
        }
      },

      // 右上のメニュー（削除）。カードが小さいので、押せる所は32にしぼる
      trailing: PopupMenuButton<String>(
        icon: AppIcon(AppIcons.dotsThreeVertical, color: p.muted, size: 20),
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
        iconSize: 20,
        style: IconButton.styleFrom(
          minimumSize: const Size(32, 32),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        color: HomeTone.bg(context),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        onSelected: (value) async {
          if (value != "delete") return;

          final result = await showConfirmDialog(
            context,
            title: "ルームを削除",
            message: "「$title」を削除しますか？",
            okText: "削除",
            okColor: AppColors.red,
          );

          if (result == true && context.mounted) {
            await _deleteRoom(context);
          }
        },
        itemBuilder: (context) => [
          PopupMenuItem(
            value: "delete",
            child: Row(
              children: [
                AppIcon(AppIcons.trash, color: AppColors.red),
                SizedBox(width: 10),
                Text("削除", style: TextStyle(color: AppColors.red)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
