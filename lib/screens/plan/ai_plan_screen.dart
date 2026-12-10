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
          items: _items,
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
      await StudyPlan.applyAiPlan(turn.plan, _items);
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
      backgroundColor: p.page,
      appBar: AppBar(
        backgroundColor: p.page,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        iconTheme: IconThemeData(color: p.text),
        title: Text(
          'AIと計画を立てる',
          style: TextStyle(
            color: p.text,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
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
                          style: TextStyle(fontSize: 13.5, color: p.secondary),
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
          padding: const EdgeInsets.only(top: 4, bottom: 8),
          child: _PlanProposal(
            plan: turn.plan,
            applied: turn.applied,
            busy: _applying,
            onApply: () => _apply(turn),
            onChange: () => _inputFocus.requestFocus(),
          ),
        ),
    ];
  }

  Widget _inputBar(AppPalette p) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 12, 10),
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
                  fillColor: p.card,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 13,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide(color: p.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide(color: p.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide(
                      color: AppColors.primary,
                      width: 1.5,
                    ),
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
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        decoration: BoxDecoration(
          color: isUser ? AppColors.primaryStrong : p.card,
          borderRadius: BorderRadius.circular(18),
        ),
        child: SelectableText(
          text,
          style: TextStyle(
            fontSize: 14.5,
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
                  fontSize: 15,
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
                      style: TextStyle(fontSize: 13, color: p.secondary),
                    ),
                  ),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '${item.subject}　',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          TextSpan(text: item.title),
                        ],
                      ),
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.4,
                        color: p.text,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    StudyPlan.minutesLabel(item.minutes),
                    style: TextStyle(fontSize: 13, color: p.secondary),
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
                        backgroundColor: AppColors.primaryStrong,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: const StadiumBorder(),
                      ),
                      child: const Text(
                        'この計画にする',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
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
                        backgroundColor: p.primarySoft,
                        foregroundColor: AppColors.primaryInk,
                        elevation: 0,
                        shape: const StadiumBorder(),
                      ),
                      child: const Text(
                        'もう少し変える',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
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
