// ======================================================================
// 【画面】AIと計画を立てる
//
// 主なクラス: AiPlanScreen
// 開き方: plan_screen.dart の「AIに計画を立てなおしてもらう／今日の予定を作ってもらう」
// ・開くと、最初のお願いを自動で送る（使う人の文として画面に出す）
// ・AI の答えに計画の行があれば、「新しい計画（案）」のカードを出す
//   「この計画にする」で、今の計画に入れる（services/study_plan.dart の applyAiPlan）
// ・AI へは、使う人の文に、今の計画と試験の日をつけて送る（StudyPlan.aiRequest）
// ・この画面の会話は保存しない
// ======================================================================

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/time_spans.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/screens/ai_support/ai_chat_message.dart';
import 'package:study_support_app/screens/ai_support/ai_consent.dart';
import 'package:study_support_app/screens/plan/plan_widgets.dart';
import 'package:study_support_app/services/ai_tutor.dart';
import 'package:study_support_app/services/study_plan.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/theme/error_dialog.dart';

class AiPlanScreen extends StatefulWidget {
  final PlanTest test;

  // true：今の計画を立てなおす／false：はじめて作る
  final bool remake;
  final List<PlanItem> items;

  const AiPlanScreen({
    super.key,
    required this.test,
    required this.items,
    required this.remake,
  });

  @override
  State<AiPlanScreen> createState() => _AiPlanScreenState();
}

// 会話の1件（AI の答えなら、計画の案と、入れたかどうかも持つ）
class _Turn {
  final AiChatMessage message;
  final List<PlanItem> plan;
  bool applied = false;

  _Turn(this.message, [this.plan = const []]);
}

class _AiPlanScreenState extends State<AiPlanScreen> {
  final _turns = <_Turn>[];
  final _input = TextEditingController();
  final _inputFocus = FocusNode();
  final _scroll = ScrollController();
  bool _loading = false;
  bool _applying = false;

  // 今の計画（計画に入れたあとも新しくなるよう、ずっと読む）
  late List<PlanItem> _items = widget.items;
  StreamSubscription<List<PlanItem>>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = StudyPlan.itemsFrom(StudyPlan.todayKey).listen(
      (items) => _items = items,
      onError: (Object e) => debugPrint('計画を読めませんでした: $e'),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _send(
        widget.remake
            ? '試験までの計画を立てなおしてください。できなかった分は、のこりの日に回してください。'
            : '試験の日までの計画を作ってください。',
      );
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _input.dispose();
    _inputFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send(String text) async {
    final userText = text.trim();
    if (userText.isEmpty || _loading) return;

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    // はじめて使うときは、年齢と注意を確かめる
    if (!await AiConsent.ensure(context, uid)) {
      if (mounted && _turns.isEmpty) Navigator.pop(context);
      return;
    }
    if (!mounted) return;

    // それまでのやりとり（失敗の知らせは AiTutor の側で外す）
    final history = _turns.map((t) => t.message).toList();

    setState(() {
      _turns.add(_Turn(AiChatMessage(isUser: true, text: userText)));
      _input.clear();
      _loading = true;
    });
    _scrollToEnd();

    try {
      final answer = await AiTutor.ask(
        StudyPlan.aiRequest(
          userText: userText,
          test: widget.test,
          // この試験のやることと、ほかの試験のやること（1日の合計を、むりなくするため）
          items: _items.where((i) => i.planId == widget.test.id).toList(),
          otherItems: _items.where((i) => i.planId != widget.test.id).toList(),
        ),
        history: history,
      );
      if (!mounted) return;
      setState(() {
        _turns.add(
          _Turn(
            AiChatMessage(isUser: false, text: answer),
            StudyPlan.parseAiPlan(answer, until: widget.test.date),
          ),
        );
      });
    } on AiTutorException catch (e) {
      if (!mounted) return;
      setState(() {
        _turns.add(
          _Turn(AiChatMessage(isUser: false, text: e.message, isError: true)),
        );
      });
    } finally {
      if (mounted) setState(() => _loading = false);
      _scrollToEnd();
    }
  }

  Future<void> _apply(_Turn turn) async {
    if (_applying) return;
    setState(() => _applying = true);
    try {
      await StudyPlan.applyAiPlan(turn.plan, _items, planId: widget.test.id);
      if (!mounted) return;
      setState(() => turn.applied = true);
    } catch (e) {
      debugPrint('AIの計画を保存できませんでした: $e');
      if (mounted) {
        await showErrorDialog(context, '計画を保存できませんでした。\nもう一度お試しください。');
      }
    } finally {
      if (mounted) setState(() => _applying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return Scaffold(
      backgroundColor: HomeTone.bg(context),
      appBar: AppBar(
        titleSpacing: 0,
        backgroundColor: HomeTone.bg(context),
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        iconTheme: IconThemeData(color: p.text),
        title: Text(
          'AIと計画を立てる',
          // 字を大きくする設定でも、右のアイコンにぶつからないよう 1.3倍まで
          textScaler: MediaQuery.textScalerOf(
            context,
          ).clamp(maxScaleFactor: 1.3),
          style: TextStyle(
            color: p.text,
            fontSize: 21,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(17, 4, 17, 12),
              children: [
                for (final turn in _turns) ..._turnWidgets(turn),
                if (_loading)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2.2),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'AIが考えています…',
                          style: TextStyle(fontSize: 13, color: p.secondary),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          _inputBar(p),
        ],
      ),
    );
  }

  List<Widget> _turnWidgets(_Turn turn) {
    final m = turn.message;
    final shown = m.isUser || m.isError
        ? m.text
        : StudyPlan.aiMessageText(m.text);
    return [
      if (shown.isNotEmpty)
        _Bubble(text: shown, isUser: m.isUser, isError: m.isError),
      if (turn.plan.isNotEmpty)
        Padding(
          // 上の吹き出しと分かれるよう、すき間を広くとる
          padding: const EdgeInsets.only(top: 12, bottom: 8),
          child: Column(
            children: [
              const HairDivider(bleed: 0),
              _PlanProposal(
                plan: turn.plan,
                applied: turn.applied,
                busy: _applying,
                onApply: () => _apply(turn),
                onChange: () => _inputFocus.requestFocus(),
              ),
            ],
          ),
        ),
    ];
  }

  Widget _inputBar(AppPalette p) {
    // 入力の帯：地の色で、上に細い線（チャット・Q&Aと同じ形）
    return Container(
      decoration: BoxDecoration(
        color: HomeTone.bg(context),
        border: Border(
          top: BorderSide(color: HomeTone.line(context), width: 0.5),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(17, 8, 12, 10),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  focusNode: _inputFocus,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 500,
                  textInputAction: TextInputAction.newline,
                  style: TextStyle(fontSize: 15, color: p.text),
                  decoration: InputDecoration(
                    hintText: '例：部活のある月・水は30分までにして',
                    hintStyle: TextStyle(fontSize: 14, color: p.muted),
                    counterText: '',
                    filled: true,
                    fillColor: HomeTone.fill(context),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 13,
                    ),
                    // 両はしが丸い形、枠線なし（検索欄・Instagram の入力欄と同じ）
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: '送る',
                onPressed: _loading ? null : () => _send(_input.text),
                icon: AppIcon(
                  AppIcons.paperPlaneRightFill,
                  size: 26,
                  color: _loading ? p.muted : AppColors.primaryInk,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final String text;
  final bool isUser;
  final bool isError;

  const _Bubble({
    required this.text,
    required this.isUser,
    this.isError = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        // チャットの吹き出しと同じ形（角を1つだけ小さく丸めて「とがり」をつける）
        decoration: BoxDecoration(
          color: isUser ? AppColors.primary : HomeTone.fill(context),
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(isUser ? 20 : 6),
            topRight: Radius.circular(isUser ? 6 : 20),
            bottomLeft: const Radius.circular(20),
            bottomRight: const Radius.circular(20),
          ),
        ),
        child: SelectableText(
          text,
          style: TextStyle(
            fontSize: 14,
            height: 1.5,
            color: isUser
                ? Colors.white
                : isError
                ? AppColors.red
                : p.text,
          ),
        ),
      ),
    );
  }
}

class _PlanProposal extends StatelessWidget {
  final List<PlanItem> plan;
  final bool applied;
  final bool busy;
  final VoidCallback onApply;
  final VoidCallback onChange;

  const _PlanProposal({
    required this.plan,
    required this.applied,
    required this.busy,
    required this.onApply,
    required this.onChange,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    // 案は、上下を細い線で区切る（上の線は呼ぶ側、下の線は PlanCard）
    return PlanCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppIcon(AppIcons.sparkle, size: 20, color: AppColors.primaryInk),
              const SizedBox(width: 6),
              Text(
                '新しい計画（案）',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: p.text,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final item in plan)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 86,
                    child: Text(
                      StudyPlan.shortLabel(item.date),
                      style: TextStyle(fontSize: 14, color: p.secondary),
                    ),
                  ),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          if (item.subject.isNotEmpty)
                            TextSpan(
                              text: '${item.subject}　',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          TextSpan(text: item.title),
                        ],
                      ),
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        color: p.text,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text.rich(
                    TextSpan(
                      children: timeSpans(
                        StudyPlan.minutesLabel(item.minutes),
                        color: p.secondary,
                        numberSize: 14,
                        unitSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          if (applied)
            Row(
              children: [
                AppIcon(
                  AppIcons.checkCircleFill,
                  size: 20,
                  color: AppColors.green,
                ),
                const SizedBox(width: 6),
                Text(
                  '計画に入れました',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.green,
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: ElevatedButton(
                      onPressed: busy ? null : onApply,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text(
                        'この計画にする',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: ElevatedButton(
                      onPressed: onChange,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: HomeTone.fill(context),
                        foregroundColor: context.pal.text,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text(
                        'もう少し変える',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
