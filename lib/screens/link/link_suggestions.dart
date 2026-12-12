// ======================================================================
// 【部品】Link 画面の「おすすめのユーザー」「おすすめのルーム」（2026-12-12）
//
// 主なクラス: SuggestedUsersSection / SuggestedRoomsSection
// ・おすすめのユーザー：自分と同じ学習目標の人、足りなければ同じ学年の人を、
//   横にすべらせて見るカードで出す（Instagram の「おすすめ」と同じ形）
//   ・それでも5人より少ないときは、最近はじめた人で足す
//   ・自分・ブロックした人・もう友達の人は出さない
//   ・押すと、その人のプロフィールへ
// ・おすすめのルーム：公開ルームの新しいもの4つ（自分が作ったルームはのぞく。まだ参加していないものが先、足りなければ参加ずみのものも）
//   ・ルームをさがすタブと同じカード（PublicRoomCard）を2列で4つ。「すべて見る」でルームへ
// ・読めないときや、出す人・ルームがないときは、何も出さない
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/screens/link/room/room_card_body.dart';
import 'package:study_support_app/data/profile_options.dart';
import 'package:study_support_app/screens/link/room/room_screen.dart';
import 'package:study_support_app/screens/link/room/search_tab/public_room_card.dart';
import 'package:study_support_app/screens/link/user_profile_screen.dart';
import 'package:study_support_app/screens/link/user_search_screen.dart';
import 'package:study_support_app/screens/record/comparison/compare_user_picker.dart'
    show PartnerAvatar;
import 'package:study_support_app/services/block_list.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/theme/see_all_button.dart';

void _open(BuildContext context, Widget screen) {
  Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
}

// 上のまとまりとの間の、太い灰色の帯（出すものがないときは、帯ごと出さない）
const _band = [SizedBox(height: 18), SectionBand(), SizedBox(height: 16)];

// 見出しと「すべて見る」（新しい質問と同じ形）
Widget _heading(BuildContext context, String title, VoidCallback onSeeAll) {
  final p = context.pal;

  return Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: TextStyle(
            color: p.text,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      SeeAllButton(onPressed: onSeeAll),
    ],
  );
}

// おすすめのユーザー（データと、おすすめのわけ）を10人まで読む
// ・Link の「おすすめのユーザー」と、ユーザー検索の画面の最初の一覧で使う
Future<List<(QueryDocumentSnapshot<Map<String, dynamic>>, String)>>
loadSuggestedUsers() async {
  final myUid = FirebaseAuth.instance.currentUser?.uid;
  if (myUid == null) return [];

  try {
    final users = FirebaseFirestore.instance.collection('users');
    final me = (await users.doc(myUid).get()).data() ?? {};

    // もう友達の人は出さない（読めなくても、おすすめは出す）
    final skip = {myUid};
    try {
      final friends = await users.doc(myUid).collection('friends').get();
      skip.addAll(friends.docs.map((d) => d.id));
    } catch (e) {
      debugPrint('友達を読めませんでした: $e');
    }

    final result = <(QueryDocumentSnapshot<Map<String, dynamic>>, String)>[];

    // 1つの読み方で見つけた人を足す（読めなくても、ほかの読み方は続ける）
    Future<void> add(Query<Map<String, dynamic>> query, String reason) async {
      if (result.length >= 10) return;
      try {
        final snap = await query.limit(30).get();
        for (final doc in snap.docs) {
          if (result.length >= 10) break;
          if (skip.contains(doc.id) || BlockList.isBlocked(doc.id)) continue;
          // 名前を決めていない人（はじめの入力の途中の人）は出さない
          if ((doc.data()['name'] ?? '').toString().trim().isEmpty) continue;
          skip.add(doc.id);
          result.add((doc, reason));
        }
      } catch (e) {
        debugPrint('おすすめのユーザーを読めませんでした（$reason）: $e');
      }
    }

    if (ProfileOptions.isGoal(me['goal'])) {
      await add(users.where('goal', isEqualTo: me['goal']), '同じ目標');
    }
    if (ProfileOptions.isGrade(me['grade'])) {
      await add(users.where('grade', isEqualTo: me['grade']), '同じ学年');
    }
    // 同じ目標・学年の人が少ないときは、最近はじめた人で足す
    if (result.length < 5) {
      await add(users.orderBy('createdAt', descending: true), '最近はじめた人');
    }
    return result;
  } catch (e) {
    debugPrint('おすすめのユーザーを読めませんでした: $e');
    return [];
  }
}

// ======================================================================
// おすすめのユーザー
// ======================================================================
class SuggestedUsersSection extends StatefulWidget {
  const SuggestedUsersSection({super.key});

  @override
  State<SuggestedUsersSection> createState() => _SuggestedUsersSectionState();
}

class _SuggestedUsersSectionState extends State<SuggestedUsersSection> {
  // おすすめの人（データと、おすすめのわけ）
  late final Future<List<(QueryDocumentSnapshot<Map<String, dynamic>>, String)>>
  _users = loadSuggestedUsers();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<
      List<(QueryDocumentSnapshot<Map<String, dynamic>>, String)>
    >(
      future: _users,
      builder: (context, snapshot) {
        final users = (snapshot.data ?? const [])
            .where((u) => !BlockList.isBlocked(u.$1.id))
            .toList();
        if (users.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ..._band,
            _heading(
              context,
              'おすすめのユーザー',
              () => _open(context, const UserSearchScreen()),
            ),
            const SizedBox(height: 6),
            // 横にすべらせて見る（画面のはしまで出す）
            SizedBox(
              height: 176,
              child: OverflowBox(
                maxWidth: MediaQuery.sizeOf(context).width,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 17),
                  itemCount: users.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, i) =>
                      _UserCard(doc: users[i].$1, reason: users[i].$2),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

// ユーザー1人分のカード（アイコン・名前・おすすめのわけ・「見る」）
class _UserCard extends StatelessWidget {
  final QueryDocumentSnapshot<Map<String, dynamic>> doc;
  final String reason;

  const _UserCard({required this.doc, required this.reason});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final data = doc.data();
    final name = (data['name'] ?? '名前なし').toString();
    final icon = (data['icon'] ?? '').toString();
    void open() => _open(context, UserProfileScreen(userId: doc.id));

    return SizedBox(
      width: 136,
      child: Material(
        // Link の扉と同じ、白い地に細い線の枠（角丸14）
        color: HomeTone.bg(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: HomeTone.line(context), width: 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: open,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 14, 10, 10),
            child: Column(
              children: [
                PartnerAvatar(icon: icon, radius: 30),
                const SizedBox(height: 8),
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: MediaQuery.textScalerOf(
                    context,
                  ).clamp(maxScaleFactor: 1.2),
                  style: TextStyle(
                    color: p.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  reason,
                  maxLines: 1,
                  textScaler: MediaQuery.textScalerOf(
                    context,
                  ).clamp(maxScaleFactor: 1.2),
                  style: TextStyle(color: p.secondary, fontSize: 12),
                ),
                const Spacer(),
                // ほかの灰色のボタンと同じ（高さ32・角丸8）
                SizedBox(
                  width: double.infinity,
                  height: 32,
                  child: TextButton(
                    onPressed: open,
                    style: TextButton.styleFrom(
                      backgroundColor: HomeTone.fill(context),
                      foregroundColor: p.text,
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      '見る',
                      textScaler: MediaQuery.textScalerOf(
                        context,
                      ).clamp(maxScaleFactor: 1.2),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ======================================================================
// おすすめのルーム
// ======================================================================
class SuggestedRoomsSection extends StatefulWidget {
  const SuggestedRoomsSection({super.key});

  @override
  State<SuggestedRoomsSection> createState() => _SuggestedRoomsSectionState();
}

class _SuggestedRoomsSectionState extends State<SuggestedRoomsSection> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _rooms =
      FirebaseFirestore.instance
          .collection('rooms')
          .where('isPublic', isEqualTo: true)
          .snapshots();

  @override
  Widget build(BuildContext context) {
    final myUid = FirebaseAuth.instance.currentUser?.uid;

    // 参加しているかが分かったら、出しなおす
    return ValueListenableBuilder<Map<String, bool>>(
      valueListenable: JoinedRooms.known,
      builder: (context, joined, _) =>
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _rooms,
            builder: (context, snapshot) {
              if (snapshot.hasError || !snapshot.hasData) {
                return const SizedBox.shrink();
              }

              // 自分が作ったルームと、ブロックした人のルームはのぞいて、新しい順に4つ
              final rooms = snapshot.data!.docs.where((d) {
                final owner = (d.data()['ownerId'] ?? '').toString();
                return owner != myUid && !BlockList.isBlocked(owner);
              }).toList();
              rooms.sort((a, b) {
                final at = a.data()['createdAt'];
                final bt = b.data()['createdAt'];
                if (at is! Timestamp) return 1;
                if (bt is! Timestamp) return -1;
                return bt.compareTo(at);
              });
              // まだ参加していないルームを先に出す（新しいものから順に、少し多めに調べる）
              // 4つに足りないときは、もう参加しているルームも出して、2列をうめる
              final candidates = rooms.take(12).toList();
              JoinedRooms.check(candidates.map((d) => d.id));
              final checked = candidates.where((d) => joined.containsKey(d.id));
              final shown = [
                ...checked.where((d) => joined[d.id] == false),
                ...checked.where((d) => joined[d.id] == true),
              ].take(4).toList();
              if (shown.isEmpty) return const SizedBox.shrink();

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ..._band,
                  _heading(
                    context,
                    'おすすめのルーム',
                    () => _open(context, const RoomScreen()),
                  ),
                  const SizedBox(height: 4),
                  // 2列ずつ並べる（ルームの画面と同じ）
                  RoomGrid(
                    children: [
                      for (final doc in shown)
                        PublicRoomCard(
                          title: (doc.data()['title'] ?? '').toString(),
                          roomId: doc.id,
                          ownerId: (doc.data()['ownerId'] ?? '').toString(),
                          description: (doc.data()['description'] ?? '')
                              .toString(),
                          tags: ProfileOptions.roomTagsOf(doc.data()),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
    );
  }
}
