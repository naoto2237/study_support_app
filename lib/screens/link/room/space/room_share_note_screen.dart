// ======================================================================
// 【部品】ルームの中の「共有ノート」の一覧
//
// 主なクラス: RoomShareNoteScreen / _NoteTile（ノート1つ分）
// ・使うデータ: rooms/{id}/notes
//   { title, body, createdBy, createdByName, updatedBy, updatedByName,
//     createdAt, updatedAt }
// ・新しく更新した順に並べる。ノートを押すと読む・直す画面（room_note_edit_screen.dart）
// ・右下の「＋」で新しいノートを作る
// ・ルームのメンバーなら、だれでも読んで直せる（消せるのは作った人だけ）
// ・旧ファイル名: room_sharenote_screen.dart
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/screens/link/room/space/room_note_edit_screen.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/empty_message.dart';

class RoomShareNoteScreen extends StatefulWidget {
  final String roomId;

  const RoomShareNoteScreen({super.key, required this.roomId});

  @override
  State<RoomShareNoteScreen> createState() => _RoomShareNoteScreenState();
}

class _RoomShareNoteScreenState extends State<RoomShareNoteScreen> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _notes =
      FirebaseFirestore.instance
          .collection('rooms')
          .doc(widget.roomId)
          .collection('notes')
          .orderBy('updatedAt', descending: true)
          .snapshots();

  void _openNote({String? noteId}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            RoomNoteEditScreen(roomId: widget.roomId, noteId: noteId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _notes,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const EmptyMessage(
                  icon: AppIcons.cloudSlash,
                  text: 'ノートを読み込めませんでした',
                );
              }

              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                );
              }

              final notes = snapshot.data?.docs ?? [];

              if (notes.isEmpty) {
                return const EmptyMessage(
                  icon: AppIcons.notepad,
                  text: 'まだノートはありません',
                  subText: '右下の「＋」から、最初のノートを作ってみましょう',
                );
              }

              return ListView.separated(
                // 下は「＋」ボタンに重ならないよう広めにあける
                padding: const EdgeInsets.fromLTRB(17, 4, 17, 96),
                itemCount: notes.length,
                separatorBuilder: (_, _) => const SizedBox.shrink(),
                itemBuilder: (context, index) {
                  final doc = notes[index];

                  return _NoteTile(
                    key: ValueKey(doc.id),
                    data: doc.data(),
                    onTap: () => _openNote(noteId: doc.id),
                  );
                },
              );
            },
          ),
        ),

        // 新しいノート
        Positioned(
          right: 18,
          bottom: 18,
          child: SafeArea(
            // Q&A の「質問する」と同じ形（字つき・角丸10）
            child: FloatingActionButton.extended(
              onPressed: () => _openNote(),
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 0,
              highlightElevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              icon: const AppIcon(AppIcons.plus, size: 24),
              label: const Text(
                'ノート',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// =========================================================
// ノート1つ分
// 左：緑のノートのアイコン（ルームの中のボタンと同じ色）
// まん中：題名、本文の書き出し（1行）、「更新：今日 9:15・たろう」
// =========================================================

class _NoteTile extends StatelessWidget {
  final Map<String, dynamic> data;
  final VoidCallback onTap;

  const _NoteTile({super.key, required this.data, required this.onTap});

  // 今日なら「今日 9:15」、昨日なら「昨日 21:30」、それより前は「11/18」
  static String timeLabel(DateTime time) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(time.year, time.month, time.day);
    final hm = "${time.hour}:${time.minute.toString().padLeft(2, '0')}";

    if (day == today) return "今日 $hm";
    if (day == today.subtract(const Duration(days: 1))) return "昨日 $hm";
    if (time.year != now.year) return "${time.year}/${time.month}/${time.day}";
    return "${time.month}/${time.day}";
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    final title = (data['title'] ?? '').toString().trim();
    final body = (data['body'] ?? '').toString().trim().replaceAll('\n', ' ');
    final updatedAt = data['updatedAt'];
    final updatedByName = (data['updatedByName'] ?? '').toString();

    final updatedText = [
      if (updatedAt is Timestamp) "更新：${timeLabel(updatedAt.toDate())}",
      if (updatedByName.isNotEmpty) updatedByName,
    ].join("・");

    // 箱にせず、下の細い線で区切る（Instagram の一覧と同じ）
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: HomeTone.line(context), width: 0.5),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(0, 14, 0, 14),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: AppIcon(
                  AppIcons.notepad,
                  size: 24,
                  color: AppColors.green,
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title.isEmpty ? "題名なし" : title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: title.isEmpty ? p.muted : p.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (body.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        body,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: p.secondary, fontSize: 13),
                      ),
                    ],
                    if (updatedText.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        updatedText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: p.muted, fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),

              AppIcon(AppIcons.caretRight, color: p.muted),
            ],
          ),
        ),
      ),
    );
  }
}
