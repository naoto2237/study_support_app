// ======================================================================
// 【部品】Link 画面の上の部分（2026-12-12：案A「上に検索欄・下に2つの入口」に決定）
//
// 主なクラス: LinkSearchBar（上の検索欄）/ LinkDoor（入口の見た目）/ RoomDoor / QnaDoor
// ・検索欄：押すと、ユーザー検索の画面（すぐ字を打てる）。Instagram の「発見」と同じ形
//   （前の「ユーザー検索」の入口はやめた。同じ目標の人は、ユーザー検索の画面の最初に出る）
// ・ルーム：「◯このルーム」「◯人が勉強中」と、メンバーのアイコン（勉強中の人は緑の輪）
//   ・勉強中の人 ＝ users/{uid}.studyingSince が12時間以内の人（study_timer_remote.dart と同じ）で、
//     公開ルームのどれかのメンバーの人
// ・Q&A：新しい質問20件のうち、まだ回答のない質問の数
// ・読めないときは、数の代わりに説明の文を出す
// ======================================================================

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/screens/link/qna_screen.dart';
import 'package:study_support_app/screens/link/room/room_screen.dart';
import 'package:study_support_app/screens/link/user_search_screen.dart';
import 'package:study_support_app/screens/record/comparison/compare_user_picker.dart'
    show PartnerAvatar;
import 'package:study_support_app/services/block_list.dart';
import 'package:study_support_app/services/study_timer_remote.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:study_support_app/theme/app_palette.dart';

void _open(BuildContext context, Widget screen) {
  Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
}

// ======================================================================
// 上の検索欄（押すと、ユーザー検索の画面を開く。ここでは字を打たない）
// ・ほかの検索欄と同じ、両はしが丸い灰色の面（LinkSearchField と同じ見た目）
// ======================================================================
class LinkSearchBar extends StatelessWidget {
  const LinkSearchBar({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return Semantics(
      button: true,
      label: 'ユーザーを探す',
      child: Material(
        color: HomeTone.fill(context),
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _open(context, const UserSearchScreen(autofocus: true)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  AppIcon(AppIcons.magnifyingGlass, size: 20, color: p.text),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '名前やユーザーIDで探す',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 15, color: p.muted),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ======================================================================
// 入口1つ分の見た目（左上にアイコン、右上に「>」、下に名前と今のようす）
// ・extra（ルームのメンバーの顔など）は、上の段のアイコンと「>」の間に出す
//   （下の文の横に置くと、文の幅がせまくなり、とちゅうで折り返してしまうため）
// ======================================================================
class LinkDoor extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String info;
  final Widget? extra;
  final VoidCallback onTap;

  const LinkDoor({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.info,
    required this.onTap,
    this.extra,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return Material(
      // 扉は、Instagram の「フォローする人を見つけよう」のカードと同じ
      // 白い地に細い線の枠（角丸14）
      color: HomeTone.bg(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: HomeTone.line(context), width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          // 文字を大きくする設定でも切れないよう、高さは「少なくとも」にする
          constraints: const BoxConstraints(minHeight: 120),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AppIcon(icon, size: 28, color: iconColor),
                  const Spacer(),
                  if (extra != null) ...[extra!, const SizedBox(width: 6)],
                  AppIcon(AppIcons.caretRight, size: 18, color: p.muted),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                title,
                style: TextStyle(
                  color: p.text,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                info,
                style: TextStyle(
                  color: p.secondary,
                  fontSize: 13,
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ======================================================================
// ルーム
// ======================================================================
class RoomDoor extends StatefulWidget {
  const RoomDoor({super.key});

  @override
  State<RoomDoor> createState() => _RoomDoorState();
}

class _RoomDoorState extends State<RoomDoor> {
  final _db = FirebaseFirestore.instance;

  StreamSubscription? _roomsSub;
  StreamSubscription? _studyingSub;

  // 公開ルームの数（読みこむまでは null）
  int? _roomCount;

  // ルーム → メンバーの uid
  final Map<String, List<String>> _members = {};

  // メンバーのアイコン（uid → アイコンの URL。ルームごとに4人まで読み、3人まで出す）
  final Map<String, String> _icons = {};

  // 勉強中の人（uid → プロフィール）
  Map<String, Map<String, dynamic>> _studying = {};

  @override
  void initState() {
    super.initState();

    _roomsSub = _db
        .collection('rooms')
        .where('isPublic', isEqualTo: true)
        .snapshots()
        .listen((snap) {
          if (!mounted) return;
          final ids = snap.docs.map((d) => d.id).toSet();
          setState(() {
            _roomCount = ids.length;
            // なくなったルームは数えない
            _members.removeWhere((id, _) => !ids.contains(id));
          });
          _loadMembers(ids);
        }, onError: (Object e) => debugPrint('ルームを読めませんでした: $e'));

    // 12時間より前に始めた人は、勉強中に数えない
    final since = DateTime.now().subtract(StudyTimerRemote.studyingLimit);
    _studyingSub = _db
        .collection('users')
        .where('studyingSince', isGreaterThan: Timestamp.fromDate(since))
        .snapshots()
        .listen((snap) {
          if (!mounted) return;
          setState(() {
            _studying = {for (final d in snap.docs) d.id: d.data()};
          });
        }, onError: (Object e) => debugPrint('勉強中の人を読めませんでした: $e'));

    BlockList.ids.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  // ルームごとに、メンバーが変わるたびに受け取る
  // （あとから入った人・抜けた人も、画面を開き直さずに「〇人が勉強中」に入る）
  final Map<String, StreamSubscription> _memberSubs = {};

  void _loadMembers(Set<String> roomIds) {
    // なくなったルームは、受け取るのをやめる
    for (final id in _memberSubs.keys.toList()) {
      if (!roomIds.contains(id)) _memberSubs.remove(id)?.cancel();
    }

    for (final id in roomIds.where((id) => !_memberSubs.containsKey(id))) {
      _memberSubs[id] = _db
          .collection('rooms')
          .doc(id)
          .collection('members')
          .snapshots()
          .listen((snap) async {
            final uids = snap.docs.map((d) => d.id).toList();
            _members[id] = uids;
            if (mounted) setState(() {});

            // 入口に出すアイコンの分だけ、まだ読んでいない人のプロフィールを読む
            final need = uids
                .where((u) => !BlockList.isBlocked(u))
                .take(4)
                .where((u) => !_icons.containsKey(u))
                .toList();
            if (need.isEmpty) return;
            for (final u in need) {
              _icons[u] = '';
            }
            try {
              await Future.wait(
                need.map((u) async {
                  final user = await _db.collection('users').doc(u).get();
                  _icons[u] = (user.data()?['icon'] ?? '').toString();
                }),
              );
            } catch (e) {
              debugPrint('メンバーのアイコンを読めませんでした: $e');
            }
            if (mounted) setState(() {});
          }, onError: (Object e) => debugPrint('ルームのメンバーを読めませんでした: $e'));
    }
  }

  @override
  void dispose() {
    _roomsSub?.cancel();
    _studyingSub?.cancel();
    for (final sub in _memberSubs.values) {
      sub.cancel();
    }
    BlockList.ids.removeListener(_refresh);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = _roomCount;

    // 公開ルームのメンバー（ブロックした人はのぞく）
    final members = {
      for (final uids in _members.values)
        for (final uid in uids)
          if (!BlockList.isBlocked(uid)) uid,
    };
    final studying = members.where(_studying.containsKey).toList();

    final String info;
    if (count == null || count == 0) {
      info = '仲間と同じ場所で\n勉強できる';
    } else if (studying.isEmpty) {
      info = '$count個のルーム';
    } else {
      info = '$count個のルーム\n${studying.length}人が勉強中';
    }

    // 勉強中の人を前に、ほかのメンバーをうしろに（4人まで）
    final faces = [
      for (final uid in studying)
        (icon: (_studying[uid]!['icon'] ?? '').toString(), studying: true),
      for (final uid in members)
        if (!_studying.containsKey(uid) && _icons.containsKey(uid))
          (icon: _icons[uid]!, studying: false),
    ].take(3).toList();

    // Q&A と横に並ぶので、アイコンは3人まで
    return LinkDoor(
      icon: AppIcons.usersThree,
      iconColor: AppColors.green,
      title: 'ルーム',
      info: info,
      extra: faces.isEmpty ? null : _faces(faces),
      onTap: () => _open(context, const RoomScreen()),
    );
  }

  // アイコンを少し重ねて並べる（勉強中の人は緑の輪）
  Widget _faces(List<({String icon, bool studying})> faces) {
    return SizedBox(
      width: 28 + (faces.length - 1) * 18.0,
      height: 28,
      child: Stack(
        children: [
          for (final (i, face) in faces.indexed)
            Positioned(
              left: i * 18.0,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  // 勉強中の人は緑の輪。それ以外は、扉の面と同じ色のすき間
                  color: face.studying ? AppColors.green : HomeTone.bg(context),
                  shape: BoxShape.circle,
                ),
                child: PartnerAvatar(icon: face.icon, radius: 12),
              ),
            ),
        ],
      ),
    );
  }
}

// ======================================================================
// Q&A（新しい質問20件のうち、まだ回答のない質問の数）
// ======================================================================
class QnaDoor extends StatefulWidget {
  const QnaDoor({super.key});

  @override
  State<QnaDoor> createState() => _QnaDoorState();
}

class _QnaDoorState extends State<QnaDoor> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _questions =
      FirebaseFirestore.instance
          .collection('questions')
          .orderBy('createdAt', descending: true)
          .limit(20)
          .snapshots();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _questions,
      builder: (context, snapshot) {
        final waiting = snapshot.data?.docs
            .map(Question.fromFirestore)
            .where((q) => !BlockList.isBlocked(q.userId))
            .where((q) => q.totalAnswers == 0)
            .length;

        return LinkDoor(
          icon: AppIcons.question,
          iconColor: AppColors.orange,
          title: 'Q&A',
          info: waiting == null || waiting == 0
              ? '質問・回答で\n疑問を解決する'
              : '回答を待っている\n質問 $waiting',
          onTap: () => _open(context, QnaListScreen()),
        );
      },
    );
  }
}
