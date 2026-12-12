// ======================================================================
// 【部品】ルームのカードの見た目（「作成」タブと「検索」タブで同じ形にする）
//
// 主なクラス: RoomCardBody
// 使う場所: create_tab/room_card.dart（自分のルーム）
//          search_tab/public_room_card.dart（公開ルーム）
// ・2026-12-12：縦長の小さなカードにして、2列ずつ並べる（RoomGrid）
// ・上：オーナーのアイコン（写真がない人は人のマーク。オーナーが分からないときだけ
//   ルームのアイコン）と、右上にメニュー（trailing）
// ・まん中：ルーム名（2行まで）、説明（2行まで）、タグ、オーナーの名前とID、「公開・〇人」
// ・下：横いっぱいのボタン（action。公開ルームの「参加」）
// ・白い地に細い線の枠・角丸14（Link の扉と同じ。DESIGN.md）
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

  // 右上の角に出すもの（自分のルームのメニューなど）
  final Widget? trailing;

  // いちばん下に横いっぱいで出すボタン（公開ルームの「参加」など）
  final Widget? action;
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
    this.action,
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

  // ルームのアイコンの色（ルームごとに決まる。青・オレンジ・緑）
  Color get _tileColor {
    final colors = [AppColors.primary, AppColors.orange, AppColors.green];
    return colors[widget.roomId.codeUnits.fold<int>(0, (s, c) => s + c) %
        colors.length];
  }

  // 左の丸：オーナーのアイコン。オーナーが分からないときは、ルームのアイコン
  Widget _buildIcon() {
    final roomMark = Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: HomeTone.fill(context),
        shape: BoxShape.circle,
      ),
      child: AppIcon(AppIcons.usersThree, color: _tileColor, size: 22),
    );
    if (_owner == null) return roomMark;

    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: _owner,
      builder: (context, snapshot) {
        // 読みこむまでは、灰色の丸だけ（あとで写真に変わってもちらつかない）
        if (!snapshot.hasData && !snapshot.hasError) {
          return Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: HomeTone.fill(context),
              shape: BoxShape.circle,
            ),
          );
        }
        if (snapshot.hasError || !snapshot.data!.exists) return roomMark;
        return PartnerAvatar(
          icon: (snapshot.data!.data()?['icon'] ?? '').toString(),
          radius: 22,
        );
      },
    );
  }

  // オーナーの行：名前（太字）、ID（うすい灰色）
  // ・読みこむまでは「…」。オーナーが見つからない・読めないときは、行ごと出さない
  Widget _buildOwner() {
    final p = context.pal;

    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: _owner,
      builder: (context, snapshot) {
        if (snapshot.hasError || (snapshot.hasData && !snapshot.data!.exists)) {
          return const SizedBox.shrink();
        }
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

    // 2列に並べる、縦長の小さなカード（Link の扉と同じ、白い地に細い線の枠・角丸14）
    return Material(
      color: HomeTone.bg(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: HomeTone.line(context), width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ---------------- 上：オーナーのアイコンと、右上のメニュー ----------------
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [_buildIcon(), const Spacer(), ?widget.trailing],
                  ),

                  const SizedBox(height: 10),

                  // ---------------- ルーム名・説明 ----------------
                  Text(
                    widget.title.isEmpty ? "名前のないルーム" : widget.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.text,
                      fontSize: 15,
                      height: 1.35,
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
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ],

                  // タグ（「#数学」など。えらばれているときだけ）
                  if (widget.tags.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    RoomTagChips(tags: widget.tags),
                  ],

                  // オーナーの名前とID
                  if (_owner != null) ...[
                    const SizedBox(height: 6),
                    _buildOwner(),
                  ],

                  const SizedBox(height: 4),

                  // 公開・人数
                  StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: _members,
                    builder: (context, snapshot) {
                      final count = snapshot.data?.docs.length;
                      final meta = TextStyle(color: p.secondary, fontSize: 12);

                      return Row(
                        children: [
                          AppIcon(
                            widget.isPublic ? AppIcons.globe : AppIcons.lock,
                            size: 14,
                            color: p.secondary,
                          ),
                          const SizedBox(width: 3),
                          Text(widget.isPublic ? "公開" : "非公開", style: meta),
                          const SizedBox(width: 10),
                          AppIcon(AppIcons.user, size: 14, color: p.secondary),
                          const SizedBox(width: 3),
                          Text(count == null ? "-人" : "$count人", style: meta),
                        ],
                      );
                    },
                  ),
                ],
              ),

              // ---------------- 下：参加ボタンなど ----------------
              if (widget.action != null) ...[
                const SizedBox(height: 10),
                SizedBox(width: double.infinity, child: widget.action),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ======================================================================
// ルームのカードを、2列ずつ並べる（左右の高さはそろえる。数が奇数のときは右があく）
// ======================================================================
class RoomGrid extends StatelessWidget {
  final List<Widget> children;

  const RoomGrid({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < children.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: children[i]),
                  const SizedBox(width: 10),
                  Expanded(
                    child: i + 1 < children.length
                        ? children[i + 1]
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
