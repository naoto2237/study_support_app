// ======================================================================
// 【タブ】ルーム画面の「作成」タブ（自分のルーム一覧）
//
// 主なクラス: CreateRoomTab / _MyRoomList（一覧）
// ・自分のルームの一覧（1枚ずつのカードは room_card.dart）
// ・新しいルームの作成画面（room_making_screen.dart）を開く
// ・旧ファイル名: room_make.dart
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:study_support_app/screens/link/room/room_card_body.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/empty_message.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/data/profile_options.dart';

import 'package:study_support_app/screens/link/room/create_tab/room_making_screen.dart';
import 'package:study_support_app/screens/link/room/create_tab/room_card.dart';
import 'package:study_support_app/theme/app_colors.dart';

class CreateRoomTab extends StatelessWidget {
  const CreateRoomTab({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return ListView(
      padding: const EdgeInsets.fromLTRB(17, 4, 17, 24),
      children: [
        // ルームを作る（青いボタン1つ。高さ44・角丸10。DESIGN.md）
        SizedBox(
          height: 44,
          child: FilledButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const RoomMakingScreen()),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            icon: const AppIcon(AppIcons.plus, size: 20, color: Colors.white),
            label: const Text(
              "ルームを作る",
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 18, 0, 10),
          child: Text(
            "作ったルーム",
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: p.text,
            ),
          ),
        ),
        _MyRoomList(),
      ],
    );
  }
}

// =============================================================
// マイルーム一覧
// =============================================================

class _MyRoomList extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    // ---------------------------------------------------------
    // 現在のユーザー
    // ---------------------------------------------------------

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: EmptyMessage(text: "ログインしてください"),
      );
    }

    // =========================================================
    // Firestore
    // =========================================================

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection("rooms")
          .where("ownerId", isEqualTo: user.uid)
          .snapshots(),

      builder: (context, snapshot) {
        // -----------------------------------------------------
        // 読み込み中
        // -----------------------------------------------------

        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        // -----------------------------------------------------
        // エラー
        // -----------------------------------------------------

        if (snapshot.hasError) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: EmptyMessage(
              icon: AppIcons.cloudSlash,
              text: "ルームを読み込めませんでした",
              subText: "通信の状態を確かめて、もう一度お試しください",
            ),
          );
        }

        // -----------------------------------------------------
        // ルームなし
        // -----------------------------------------------------

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          // 何もないときの表示（ほかの画面と同じ）
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: EmptyMessage(
              text: "まだルームを作成していません",
              subText: "「ルームを作る」から作成しましょう",
            ),
          );
        }

        // -----------------------------------------------------
        // 新しい順に並べる
        // -----------------------------------------------------

        final rooms = snapshot.data!.docs.toList();

        rooms.sort((a, b) {
          final aData = a.data() as Map<String, dynamic>;

          final bData = b.data() as Map<String, dynamic>;

          final aTime = aData["createdAt"];

          final bTime = bData["createdAt"];

          if (aTime == null && bTime == null) {
            return 0;
          }

          if (aTime == null) {
            return 1;
          }

          if (bTime == null) {
            return -1;
          }

          return bTime.compareTo(aTime);
        });

        // -----------------------------------------------------
        // カード
        // -----------------------------------------------------

        // 2列ずつ並べる（room_card_body.dart の RoomGrid）
        return RoomGrid(
          children: rooms.map((doc) {
            final data = doc.data() as Map<String, dynamic>;

            return Padding(
              padding: EdgeInsets.zero,

              child: RoomCard(
                docId: doc.id,

                title: data["title"] ?? "",

                isPublic: data["isPublic"] ?? false,

                ownerId: (data["ownerId"] ?? "").toString(),

                description: (data["description"] ?? "").toString(),
                tags: ProfileOptions.roomTagsOf(data),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}
