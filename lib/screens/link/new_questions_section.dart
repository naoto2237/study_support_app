// ======================================================================
// 【部品】Link 画面の下の「新しい質問」（Q&A の新しい質問を3つまで出す）
//
// 主なクラス: NewQuestionsSection（読みこみ）/ NewQuestionsList（見た目）
// ・1つずつカードにする（時刻・回答募集中、質問、送った人・回答の数。2026-12-11）
// ・押すとその質問へ。「すべて見る」で Q&A の一覧へ
// ・ブロックした人の質問は出さない。読みこめないときは、何も出さない
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/screens/link/link_widgets.dart';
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
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            SeeAllButton(onPressed: () => _open(context, QnaListScreen())),
          ],
        ),
        const SizedBox(height: 6),
        if (questions.isEmpty)
          _card(
            context,
            onTap: () => _open(context, QnaListScreen()),
            child: Row(
              children: [
                QaMark(letter: 'Q', size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '最初の質問をしてみよう',
                        style: TextStyle(
                          color: p.text,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'わからないことを、みんなに聞けます',
                        style: TextStyle(color: p.secondary, fontSize: 14),
                      ),
                    ],
                  ),
                ),
                AppIcon(AppIcons.caretRight, size: 20, color: p.muted),
              ],
            ),
          ),
        for (final q in questions)
          _card(
            context,
            onTap: () => _open(context, QnaDetailScreen(question: q)),
            child: _question(context, q),
          ),
      ],
    );
  }

  // 質問1つ分（上：時刻と「回答募集中」、まん中：質問、下：送った人と回答の数）
  Widget _question(BuildContext context, Question q) {
    final p = context.pal;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                q.postedAtText,
                style: TextStyle(color: p.muted, fontSize: 12),
              ),
            ),
            if (q.totalAnswers == 0)
              const LinkPill('回答募集中', tone: LinkPillTone.orange),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          q.displayTitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: p.text,
            fontSize: 16,
            height: 1.45,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            UserIcon(
              userId: q.userId,
              userName: q.userName,
              radius: 11,
              tappable: false,
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                q.userName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: p.secondary,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            AppIcon(AppIcons.chatCircle, size: 17, color: p.muted),
            const SizedBox(width: 4),
            Text(
              '${q.totalAnswers}',
              style: TextStyle(
                color: p.secondary,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ],
    );
  }

  // 1つ分の行（箱にせず、下の細い線で区切る。Q&A の一覧と同じ）。押すと、その質問へ
  Widget _card(
    BuildContext context, {
    required VoidCallback onTap,
    required Widget child,
  }) {
    return LinkCard(
      flat: true,
      padding: const EdgeInsets.symmetric(vertical: 14),
      onTap: onTap,
      child: child,
    );
  }
}
