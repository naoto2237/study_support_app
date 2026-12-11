// ======================================================================
// 【部品】ルームのカードの見た目（「作成」タブと「検索」タブで同じ形にする）
//
// 主なクラス: RoomCardBody
// 使う場所: create_tab/room_card.dart（自分のルーム）
//          search_tab/public_room_card.dart（公開ルーム）
// ・左：オーナーのアイコン（丸。写真がない人は、ほかの所と同じ人のマーク）
//   オーナーが分からないときだけ、灰色の丸にのせたルームのアイコン
// ・まん中：ルーム名、説明（あれば2行まで）、オーナーの名前とID、「公開・〇人」
// ・右：それぞれのカードが渡すもの（メニューや「参加」ボタン）
// ・箱にはのせず、白い地にそのまま。下に細い線（ホームと同じ。DESIGN.md）
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/screens/record/comparison/compare_user_picker.dart'
    show PartnerAvatar;
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/screens/link/room/room_tags.dart';
import 'package:study_support_app/theme/app_palette.dart';

class RoomCardBody extends StatefulWidget {
  final String roomId;
  final String title;
  final String description;

  // ルームのタグ（ないときは空）
  final List<String> tags;
  final bool isPublic;
  final String ownerId;
  final Widget? trailing;
  final VoidCallback? onTap;

  const RoomCardBody({
    super.key,
    required this.roomId,
    required this.title,
    required this.description,
    this.tags = const [],
    required this.isPublic,
    this.ownerId = "",
    this.trailing,
    this.onTap,
  });

  @override
  State<RoomCardBody> createState() => _RoomCardBodyState();
}

class _RoomCardBodyState extends State<RoomCardBody> {
  // 参加している人数（描き直すたびに作り直さないよう、最初に1回だけ作る）
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _members =
      FirebaseFirestore.instance
          .collection('rooms')
          .doc(widget.roomId)
          .collection('members')
          .snapshots();

  // オーナーのプロフィール（オーナーが分からないときは null。1回だけ読む）
  late final Future<DocumentSnapshot<Map<String, dynamic>>>? _owner =
      widget.ownerId.isEmpty
      ? null
      : FirebaseFirestore.instance
            .collection('users')
            .doc(widget.ownerId)
            .get();

  // オーナーの行：名前（太字）、ID（うすい灰色）。アイコンは左に大きく出す
  // ルームのアイコンの色（ルームごとに決まる。青・オレンジ・緑）
  Color get _tileColor {
    final colors = [AppColors.primary, AppColors.orange, AppColors.green];
    return colors[widget.roomId.codeUnits.fold<int>(0, (s, c) => s + c) %
        colors.length];
  }

  // 左の丸：オーナーのアイコン。オーナーが分からないときは、ルームのアイコン
  Widget _buildIcon() {
    final roomMark = Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: HomeTone.fill(context),
        shape: BoxShape.circle,
      ),
      child: AppIcon(AppIcons.usersThree, color: _tileColor, size: 28),
    );
    if (_owner == null) return roomMark;

    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: _owner,
      builder: (context, snapshot) {
        // 読みこむまでは、灰色の丸だけ（あとで写真に変わってもちらつかない）
        if (!snapshot.hasData && !snapshot.hasError) {
          return Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: HomeTone.fill(context),
              shape: BoxShape.circle,
            ),
          );
        }
        if (snapshot.hasError || !snapshot.data!.exists) return roomMark;
        return PartnerAvatar(
          icon: (snapshot.data!.data()?['icon'] ?? '').toString(),
          radius: 28,
        );
      },
    );
  }

  Widget _buildOwner() {
    final p = context.pal;

    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: _owner,
      builder: (context, snapshot) {
        final data = snapshot.data?.data();
        final name = (data?['name'] ?? '').toString();
        final userId = (data?['userId'] ?? '').toString();

        return Row(
          children: [
            Flexible(
              child: Text(
                name.isEmpty ? "…" : name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: p.text,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (userId.isNotEmpty) ...[
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  userId,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: p.muted, fontSize: 12),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final description = widget.description.trim();

    // 箱で囲まず、白い地にそのまま。下に細い線（ホームと同じ）
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: widget.onTap,
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: HomeTone.line(context), width: 0.5),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(0, 14, 0, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ---------------- アイコン（オーナーのアイコン） ----------------
              _buildIcon(),

              const SizedBox(width: 12),

              // ---------------- ルームの情報 ----------------
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title.isEmpty ? "名前のないルーム" : widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),

                    if (description.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.secondary,
                          fontSize: 14,
                          height: 1.4,
                        ),
                      ),
                    ],

                    // タグ（「#数学」など。えらばれているときだけ）
                    if (widget.tags.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      RoomTagChips(tags: widget.tags),
                    ],

                    // オーナー（アイコン・名前・ID）
                    if (_owner != null) ...[
                      const SizedBox(height: 7),
                      _buildOwner(),
                    ],

                    const SizedBox(height: 6),

                    // 公開・人数
                    StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: _members,
                      builder: (context, snapshot) {
                        final count = snapshot.data?.docs.length;

                        return Row(
                          children: [
                            AppIcon(
                              widget.isPublic ? AppIcons.globe : AppIcons.lock,
                              size: 15,
                              color: p.secondary,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              widget.isPublic ? "公開" : "非公開",
                              style: TextStyle(
                                color: p.secondary,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(width: 12),
                            AppIcon(
                              AppIcons.user,
                              size: 15,
                              color: p.secondary,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              count == null ? "-人" : "$count人",
                              style: TextStyle(
                                color: p.secondary,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),

              if (widget.trailing != null) ...[
                const SizedBox(width: 4),
                widget.trailing!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
