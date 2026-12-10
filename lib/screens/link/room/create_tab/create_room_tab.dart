// ======================================================================
// 【タブ】ルーム画面の「作成」タブ（自分のルーム一覧）
//
// 主なクラス: CreateRoomTab / _MyRoomList（一覧）
// ・自分のルームの一覧（1枚ずつのカードは room_card.dart）
// ・新しいルームの作成画面（room_making_screen.dart）を開く
// ・旧ファイル名: room_make.dart
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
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
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        // ルームを作る（青いカード。全体を押せる）
        Material(
          color: AppColors.primaryStrong,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const RoomMakingScreen()),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
              child: Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "ルームを作る",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          "仲間と同じ部屋で、いっしょに勉強",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: Colors.white,
                    child: AppIcon(
                      AppIcons.plus,
                      size: 22,
                      color: AppColors.primaryDeep,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
          child: Text(
            "作ったルーム",
            style: TextStyle(
              fontSize: 15,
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
    final cardColor = context.pal.card;

    final textColor = context.pal.text;

    final subtitleColor = context.pal.secondary;

    // ---------------------------------------------------------
    // 現在のユーザー
    // ---------------------------------------------------------

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return Container(
        padding: const EdgeInsets.all(20),

        decoration: BoxDecoration(
          color: cardColor,

          borderRadius: BorderRadius.circular(18),
        ),

        child: Text("ログインしてください", style: TextStyle(color: textColor)),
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
          return Container(
            padding: const EdgeInsets.symmetric(vertical: 40),

            alignment: Alignment.center,

            child: Column(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.primary, width: 2),
                  ),
                  child: AppIcon(
                    AppIcons.usersThree,
                    size: 30,
                    color: AppColors.primary,
                  ),
                ),

                const SizedBox(height: 12),

                Text(
                  "まだルームを作成していません",

                  style: TextStyle(fontSize: 15, color: textColor),
                ),

                const SizedBox(height: 6),

                Text(
                  "「ルームを作る」から作成しましょう",

                  style: TextStyle(fontSize: 12.5, color: subtitleColor),
                ),
              ],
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

        return Column(
          children: rooms.map((doc) {
            final data = doc.data() as Map<String, dynamic>;

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),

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
