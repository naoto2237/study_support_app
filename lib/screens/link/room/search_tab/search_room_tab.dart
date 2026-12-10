// ======================================================================
// 【タブ】ルーム画面の「検索」タブ（公開ルームを探す）
//
// 主なクラス: SearchRoomTab
// ・公開ルームの検索・絞り込み（1枚ずつのカードは public_room_card.dart）
// ・旧ファイル名: room_search.dart
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:study_support_app/screens/link/link_widgets.dart';
import 'package:flutter/material.dart';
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
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),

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
                Material(
                  color: _tags.isNotEmpty
                      ? AppColors.primaryStrong
                      : context.pal.card,
                  shape: CircleBorder(
                    side: _tags.isNotEmpty
                        ? BorderSide.none
                        : BorderSide(color: context.pal.border),
                  ),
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
                              : AppColors.primary,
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
                fontSize: 15,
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
                        color: context.pal.isDark
                            ? Colors.white
                            : AppColors.primary,
                      ),
                      // 暗い画面では、明るいうすい面が浮かないよう、テーマの色を少し透かした面にする
                      backgroundColor: context.pal.isDark
                          ? AppColors.primary.withValues(alpha: 0.22)
                          : AppColors.primarySoft,
                      side: BorderSide.none,
                      shape: const StadiumBorder(),
                      visualDensity: VisualDensity.compact,
                      deleteIconColor: context.pal.isDark
                          ? Colors.white70
                          : AppColors.primary,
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
                            border: Border.all(
                              color: AppColors.primary,
                              width: 2,
                            ),
                          ),
                          child: AppIcon(
                            AppIcons.usersThree,
                            size: 30,
                            color: AppColors.primary,
                          ),
                        ),

                        const SizedBox(height: 12),

                        Text(
                          _searchText.isNotEmpty
                              ? "検索結果がありません"
                              : "公開されているルームはありません",

                          style: TextStyle(fontSize: 15, color: textColor),
                        ),
                      ],
                    ),
                  );
                }

                // =============================================
                // ルーム一覧
                // =============================================

                final rooms = snapshot.data!.docs.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;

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
                            border: Border.all(
                              color: AppColors.primary,
                              width: 2,
                            ),
                          ),
                          child: AppIcon(
                            AppIcons.magnifyingGlassMinus,
                            size: 30,
                            color: AppColors.primary,
                          ),
                        ),

                        const SizedBox(height: 12),

                        Text(
                          _searchText.isEmpty
                              ? "このタグのルームはありません"
                              : "「$_searchText」に一致するルームはありません",

                          textAlign: TextAlign.center,

                          style: TextStyle(fontSize: 15, color: textColor),
                        ),
                      ],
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

                return Column(
                  children: rooms.map((doc) {
                    final data = doc.data() as Map<String, dynamic>;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 15),

                      child: PublicRoomCard(
                        title: data["title"] ?? "",

                        roomId: doc.id,

                        ownerId: (data["ownerId"] ?? "").toString(),

                        description: (data["description"] ?? "").toString(),

                        tags: ProfileOptions.roomTagsOf(data),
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
