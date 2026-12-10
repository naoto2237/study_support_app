// ======================================================================
// 【画面】ブロックした人
//
// 主なクラス: BlockedUsersScreen
// 開き方: 設定 → 「ブロックした人」
// ・ブロックした人の一覧（新しい順）。「解除」でブロックをやめる
// ・使うデータ: users/{自分}/blocked（BlockList）、users（名前・アイコン）
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/services/block_list.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/empty_message.dart';
import 'package:study_support_app/theme/error_dialog.dart';

class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key});

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream =
      BlockList.watchList();

  Future<void> _unblock(String uid, String name) async {
    final p = context.pal;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: p.card,
        surfaceTintColor: Colors.transparent,
        content: Text(
          '$name さんのブロックをやめますか？\n友達には、もどりません。',
          style: TextStyle(color: p.text, fontSize: 14, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text('キャンセル', style: TextStyle(color: p.secondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text('解除する', style: TextStyle(color: AppColors.primaryInk)),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      await BlockList.unblock(uid);
    } catch (e) {
      debugPrint('ブロックを解除できませんでした: $e');
      if (mounted) {
        await showErrorDialog(context, 'ブロックを解除できませんでした。もう一度ためしてください。');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return Scaffold(
      backgroundColor: p.card,
      appBar: AppBar(
        // 戻る矢印のすぐ右に画面の名前を出す（ほかの画面と同じ位置）
        titleSpacing: 0,
        title: const Text(
          'ブロックした人',
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
        ),
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        backgroundColor: p.card,
        iconTheme: IconThemeData(color: p.text),
        foregroundColor: p.text,
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const EmptyMessage(
              icon: AppIcons.cloudSlash,
              text: '一覧を取得できませんでした',
            );
          }
          if (!snapshot.hasData) {
            return Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            );
          }

          final docs = snapshot.data!.docs;
          if (docs.isEmpty) {
            return const EmptyMessage(
              icon: AppIcons.prohibit,
              text: 'ブロックした人はいません',
              subText: '相手のプロフィールやチャットの「…」からブロックできます',
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(17, 4, 17, 32),
            itemCount: docs.length,
            separatorBuilder: (_, _) => const SizedBox(height: 2),
            itemBuilder: (context, i) {
              final doc = docs[i];
              return _BlockedRow(
                uid: doc.id,
                savedName: (doc.data()['name'] ?? '').toString(),
                onUnblock: _unblock,
              );
            },
          );
        },
      ),
    );
  }
}

class _BlockedRow extends StatelessWidget {
  final String uid;
  final String savedName;
  final Future<void> Function(String uid, String name) onUnblock;

  const _BlockedRow({
    required this.uid,
    required this.savedName,
    required this.onUnblock,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    // 今の名前とアイコン（相手が消えていたら、ブロックしたときの名前）
    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: FirebaseFirestore.instance.collection('users').doc(uid).get(),
      builder: (context, snapshot) {
        final data = snapshot.data?.data();
        final name = (data?['name'] ?? (savedName.isEmpty ? 'ユーザー' : savedName))
            .toString();
        final icon = (data?['icon'] ?? '').toString();

        return Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: AppColors.primarySoft,
                backgroundImage: icon.isNotEmpty ? NetworkImage(icon) : null,
                child: icon.isEmpty ? NoPhotoMark(diameter: 52) : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.text,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => onUnblock(uid, name),
                style: TextButton.styleFrom(
                  backgroundColor: p.primarySoft,
                  foregroundColor: p.primaryText,
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                ),
                child: const Text(
                  '解除',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
