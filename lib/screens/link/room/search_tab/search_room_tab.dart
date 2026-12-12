// ======================================================================
// 【タブ】ルーム画面の「検索」タブ（公開ルームを探す）
//
// 主なクラス: SearchRoomTab
// ・公開ルームの検索・絞り込み（1枚ずつのカードは public_room_card.dart）
// ・旧ファイル名: room_search.dart
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:study_support_app/screens/link/room/room_card_body.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:study_support_app/screens/link/link_widgets.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/services/block_list.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/theme/empty_message.dart';
import 'package:study_support_app/theme/app_palette.dart';

import 'package:study_support_app/screens/link/room/search_tab/public_room_card.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/data/profile_options.dart';
import 'package:study_support_app/theme/option_picker.dart';

class SearchRoomTab extends StatefulWidget {
  const SearchRoomTab({super.key});

  @override
  State<SearchRoomTab> createState() => _SearchRoomTabState();
}

class _SearchRoomTabState extends State<SearchRoomTab> {
  // =========================================================
  // 検索文字
  // =========================================================

  String _searchText = "";

  // 検索の文字を打つたびに読み直さないよう、最初に1回だけ作る
  final Stream<QuerySnapshot> _rooms = FirebaseFirestore.instance
      .collection("rooms")
      .where("isPublic", isEqualTo: true)
      .snapshots();

  // 絞り込み：ルームのタグ（えらんだタグのどれかがついているルームを出す。空なら全部）
  List<String> _tags = [];

  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textColor = context.pal.text;

    return GestureDetector(
      onTap: () {
        FocusScope.of(context).unfocus();
      },

      child: Container(
        color: Colors.transparent,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(17, 4, 17, 24),

          children: [
            // =================================================
            // 検索欄（丸い形）と、絞り込みのボタン
            // =================================================
            Row(
              children: [
                Expanded(
                  child: LinkSearchField(
                    controller: _searchController,
                    hint: "ルーム名・資格名で検索",
                    onChanged: (value) {
                      setState(() {
                        _searchText = value.trim().toLowerCase();
                      });
                    },
                    onClear: () {
                      _searchController.clear();
                      setState(() => _searchText = "");
                    },
                  ),
                ),
                const SizedBox(width: 10),

                // 絞り込み（ルームのタグ。いくつかえらべる）。えらんでいるときは青くぬる
                // えらんでいないときは、検索欄と同じ灰色の面（枠線なし）
                Material(
                  color: _tags.isNotEmpty
                      ? AppColors.primary
                      : HomeTone.fill(context),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () async {
                      final picked = await showMultiOptionPicker(
                        context,
                        title: "タグで絞り込む",
                        options: ProfileOptions.roomTags,
                        groups: ProfileOptions.roomTagCategories,
                        selected: _tags,
                        doneLabel: "絞り込む",
                      );
                      if (picked == null) return;
                      setState(() => _tags = picked);
                    },
                    child: SizedBox(
                      width: 48,
                      height: 48,
                      child: Tooltip(
                        message: "タグで絞り込む",
                        child: AppIcon(
                          AppIcons.slidersHorizontal,
                          color: _tags.isNotEmpty
                              ? Colors.white
                              : context.pal.text,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 18),
            // =================================================
            // 公開ルーム
            // =================================================
            Text(
              "公開ルーム",
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),

            // 絞り込み中は、どのタグで絞っているかを出す（×で1つずつ外せる）
            if (_tags.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final tag in _tags)
                    InputChip(
                      label: Text("#$tag"),
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryInk,
                      ),
                      // 札は、明るい画面も暗い画面も灰色の面に青い字（LinkPill と同じ）
                      backgroundColor: HomeTone.fill(context),
                      side: BorderSide.none,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      visualDensity: VisualDensity.compact,
                      deleteIconColor: AppColors.primaryInk,
                      onDeleted: () => setState(
                        () => _tags = [
                          for (final t in _tags)
                            if (t != tag) t,
                        ],
                      ),
                    ),
                ],
              ),
            ],

            const SizedBox(height: 10),

            // =================================================
            // Firestoreから公開ルームを取得
            // =================================================
            StreamBuilder<QuerySnapshot>(
              stream: _rooms,

              builder: (context, snapshot) {
                // =============================================
                // 読み込み中
                // =============================================

                if (!snapshot.hasData && !snapshot.hasError) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(30),

                      child: CircularProgressIndicator(),
                    ),
                  );
                }

                // =============================================
                // エラー
                // =============================================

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

                // =============================================
                // データなし
                // =============================================

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  // 何もないときの表示（太字の見出し。ほかの画面と同じ）
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: EmptyMessage(
                      text: _searchText.isNotEmpty
                          ? "検索結果がありません"
                          : "公開されているルームはありません",
                    ),
                  );
                }

                // =============================================
                // ルーム一覧
                // =============================================

                final myUid = FirebaseAuth.instance.currentUser?.uid;

                final rooms = snapshot.data!.docs.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;

                  // ブロックした人のルームは出さない（自分が作ったルームは出して、「自分のルーム」と書く）
                  final owner = (data["ownerId"] ?? "").toString();
                  if (BlockList.isBlocked(owner)) {
                    return false;
                  }

                  final title = (data["title"] ?? "").toString().toLowerCase();

                  final description = (data["description"] ?? "")
                      .toString()
                      .toLowerCase();

                  // タグで絞り込んでいるときは、えらんだタグのどれかがついているルームだけ
                  if (_tags.isNotEmpty &&
                      !ProfileOptions.roomTagsOf(data).any(_tags.contains)) {
                    return false;
                  }

                  // 検索文字がなければ全部表示
                  if (_searchText.isEmpty) {
                    return true;
                  }

                  // タイトルまたは説明に
                  // 検索文字が含まれているか
                  return title.contains(_searchText) ||
                      description.contains(_searchText);
                }).toList();

                // =============================================
                // 検索結果0件
                // =============================================

                if (rooms.isEmpty) {
                  // 何もないときの表示（太字の見出し。ほかの画面と同じ）
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: EmptyMessage(
                      text: _searchText.isEmpty
                          ? "このタグのルームはありません"
                          : "「$_searchText」に一致するルームはありません",
                    ),
                  );
                }

                // =============================================
                // 新しい順
                // =============================================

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

                // =============================================
                // カード表示
                // =============================================

                // 2列ずつ並べる（room_card_body.dart の RoomGrid）
                return RoomGrid(
                  children: rooms.map((doc) {
                    final data = doc.data() as Map<String, dynamic>;

                    return Padding(
                      padding: EdgeInsets.zero,

                      child: PublicRoomCard(
                        title: data["title"] ?? "",

                        roomId: doc.id,

                        ownerId: (data["ownerId"] ?? "").toString(),

                        description: (data["description"] ?? "").toString(),

                        tags: ProfileOptions.roomTagsOf(data),
                        isMine: (data['ownerId'] ?? '').toString() == myUid,
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
