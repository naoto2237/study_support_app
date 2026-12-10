// ======================================================================
// 【部品】Link 画面の下の「新しい質問」（Q&A の新しい質問を3つまで出す）
//
// 主なクラス: NewQuestionsSection（読みこみ）/ NewQuestionsList（見た目）
// ・押すとその質問へ。「すべて見る」で Q&A の一覧へ
// ・ブロックした人の質問は出さない。読みこめないときは、何も出さない
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/screens/link/qna_screen.dart';
import 'package:study_support_app/services/block_list.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/see_all_button.dart';

class NewQuestionsSection extends StatefulWidget {
  const NewQuestionsSection({super.key});

  @override
  State<NewQuestionsSection> createState() => _NewQuestionsSectionState();
}

class _NewQuestionsSectionState extends State<NewQuestionsSection> {
  // ブロックした人の分を除いても3つ残るように、少し多めに読む
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _questions =
      FirebaseFirestore.instance
          .collection('questions')
          .orderBy('createdAt', descending: true)
          .limit(10)
          .snapshots();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _questions,
      builder: (context, snapshot) {
        if (snapshot.hasError || !snapshot.hasData) {
          return SizedBox.shrink();
        }

        return NewQuestionsList(
          questions: snapshot.data!.docs
              .map(Question.fromFirestore)
              .where((q) => !BlockList.isBlocked(q.userId))
              .take(3)
              .toList(),
        );
      },
    );
  }
}

class NewQuestionsList extends StatelessWidget {
  final List<Question> questions;

  const NewQuestionsList({super.key, required this.questions});

  void _open(BuildContext context, Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '新しい質問',
                style: TextStyle(
                  color: p.text,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            SeeAllButton(onPressed: () => _open(context, QnaListScreen())),
          ],
        ),
        SizedBox(height: 4),
        Material(
          color: p.field,
          borderRadius: BorderRadius.circular(24),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              if (questions.isEmpty)
                _row(
                  context,
                  title: '最初の質問をしてみよう',
                  sub: 'わからないことを、みんなに聞けます',
                  onTap: () => _open(context, QnaListScreen()),
                ),
              for (final (i, q) in questions.indexed) ...[
                if (i > 0) Divider(height: 1, indent: 52, color: p.divider),
                _row(
                  context,
                  title: q.displayTitle,
                  sub:
                      '${q.totalAnswers > 0 ? '回答 ${q.totalAnswers}件' : '回答募集中'}'
                      '・${q.postedAtText}',
                  onTap: () => _open(context, QnaDetailScreen(question: q)),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _row(
    BuildContext context, {
    required String title,
    required String sub,
    required VoidCallback onTap,
  }) {
    final p = context.pal;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(18, 14, 12, 14),
        child: Row(
          children: [
            QaMark(letter: 'Q', size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.text,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: p.secondary, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            AppIcon(AppIcons.caretRight, size: 22, color: p.muted),
          ],
        ),
      ),
    );
  }
}
