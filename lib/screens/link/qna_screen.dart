// ======================================================================
// 【画面】Q&A（質問の一覧・投稿・詳細・回答・返信）
//
// 主なクラス: QnaListScreen（一覧）/ QnaPostScreen（投稿）/ QnaDetailScreen（詳細）
//           Question / Answer / Reply（データの形）/ UserIcon
// 開き方: Link 画面の「Q&A」
// ・使うデータ: questions, questions/{id}/answers, questions/{id}/answers/{id}/replies, users
// ・回答と返信は、1件ずつ別のデータ（ほかの人の回答を書きかえたり消したりできない）
//   古い質問の回答は、質問の answers（配列）に入っている。これは表示するだけ
// ・ブロックした人の質問・回答・返信は出さない（BlockList）
// ・ほかの人の投稿は「…」から報告・ブロックできる（report_block_menu.dart）
// ・旧ファイル名: qanda_screen.dart
// ======================================================================

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:study_support_app/services/save_or_queue.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/app_field.dart';
import 'package:study_support_app/services/qna_notifier.dart';
import 'package:study_support_app/theme/empty_message.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/screens/notification/notification_bell.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/theme/error_dialog.dart';
import 'package:study_support_app/theme/confirm_dialog.dart';
import 'package:study_support_app/services/block_list.dart';
import 'package:study_support_app/services/firestore_cleanup.dart';
import 'package:study_support_app/screens/safety/report_block_menu.dart';
import 'package:study_support_app/screens/link/user_profile_screen.dart';
import 'package:study_support_app/screens/link/link_widgets.dart';

// =========================
// モデル
// =========================

// 投稿日時の表示（今日：17:06、昨日：昨日、今年：11/3、去年以前：2025/11/3）
String qnaTimeText(DateTime? date) {
  if (date == null) return "たった今";

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(date.year, date.month, date.day);
  final diff = today.difference(day).inDays;

  if (diff == 0) {
    final h = date.hour.toString().padLeft(2, "0");
    final m = date.minute.toString().padLeft(2, "0");
    return "$h:$m";
  }
  if (diff == 1) return "昨日";
  if (date.year == now.year) return "${date.month}/${date.day}";
  return "${date.year}/${date.month}/${date.day}";
}

class Reply {
  // 1件ずつのデータになってからの返信の ID（古い返信は空）
  String id;
  String userName;
  String text;
  String userId;

  Reply({
    this.id = "",
    required this.userName,
    required this.text,
    required this.userId,
  });

  Map<String, dynamic> toMap() => {
    "userName": userName,
    "text": text,
    "userId": userId,
  };

  factory Reply.fromMap(Map<String, dynamic> map, {String id = ""}) {
    return Reply(
      id: id,
      userName: map["userName"] ?? "名無し",
      text: map["text"] ?? "",
      userId: map["userId"] ?? "",
    );
  }
}

class Answer {
  String id;
  String userName;
  String text;
  String userId;
  List<Reply> replies;
  // 古い質問の answers（配列）に入っている回答か（表示するだけ）
  bool legacy;
  // 回答した日時（古い回答と、保存される前は null）
  DateTime? createdAt;

  Answer({
    required this.id,
    required this.userName,
    required this.text,
    required this.userId,
    List<Reply>? replies,
    this.legacy = false,
    this.createdAt,
  }) : replies = replies ?? [];

  factory Answer.fromMap(
    String id,
    Map<String, dynamic> map, {
    bool legacy = false,
  }) {
    var rawReplies = map["replies"] as List? ?? [];
    List<Reply> parsedReplies = rawReplies
        .map((r) => Reply.fromMap(r as Map<String, dynamic>))
        .toList();

    return Answer(
      id: id,
      userName: map["userName"] ?? "名無し",
      text: map["text"] ?? "",
      userId: map["userId"] ?? "",
      replies: parsedReplies,
      legacy: legacy,
      createdAt: map["createdAt"] is Timestamp
          ? (map["createdAt"] as Timestamp).toDate()
          : null,
    );
  }
}

class Question {
  String id;
  // タイトル（タイトル欄を足す前の質問では空）
  String title;
  String content;
  // 投稿した日時（保存される前は null）
  DateTime? createdAt;
  String userName;
  String userId;
  // 古い質問の回答（answers の配列。表示するだけ）
  List<Answer> answers;
  // 1件ずつのデータになってからの回答の数（answers/{id} を足す・消すときに増やす・減らす）
  int answerCount;

  Question({
    required this.id,
    this.title = "",
    required this.content,
    this.createdAt,
    required this.userName,
    required this.userId,
    List<Answer>? answers,
    this.answerCount = 0,
  }) : answers = answers ?? [];

  // 回答の数（古い回答と新しい回答の合計）
  int get totalAnswers => answers.length + (answerCount < 0 ? 0 : answerCount);

  // 一覧や詳細に出すタイトル（タイトルがない古い質問は、内容の1行目）
  String get displayTitle {
    if (title.trim().isNotEmpty) return title.trim();
    return content.trim().split("\n").first;
  }

  // 投稿日時の表示
  String get postedAtText => qnaTimeText(createdAt);

  // タイトルの下に出す本文（タイトルがない古い質問は、内容の2行目以降）
  String get previewBody {
    if (title.trim().isNotEmpty) return content.trim();
    final lines = content.trim().split("\n");
    return lines.skip(1).join("\n").trim();
  }

  factory Question.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    var rawAnswers = data["answers"] as List? ?? [];
    List<Answer> parsedAnswers = rawAnswers.map((a) {
      final map = a as Map<String, dynamic>;
      return Answer.fromMap(map["id"] ?? "", map, legacy: true);
    }).toList();

    return Question(
      id: doc.id,
      title: data["title"] ?? "",
      content: data["content"] ?? "",
      createdAt: (data["createdAt"] as Timestamp?)?.toDate(),
      userName: data["userName"] ?? "名無し",
      userId: data["userId"] ?? "",
      answers: parsedAnswers,
      answerCount: (data["answerCount"] as num?)?.toInt() ?? 0,
    );
  }
}

// =========================
// 一覧画面
// =========================

class QnaListScreen extends StatefulWidget {
  const QnaListScreen({super.key});

  @override
  State<QnaListScreen> createState() => _QnaListScreenState();
}

class _QnaListScreenState extends State<QnaListScreen> {
  // その場で読む（テーマの色を変えたら、すぐ変わる）
  Color get primaryColor => AppColors.primary;
  final TextEditingController searchController = TextEditingController();
  String keyword = "";

  // 検索の文字を打つたびに読み直さないよう、最初に1回だけ作る
  final Stream<QuerySnapshot> _questions = FirebaseFirestore.instance
      .collection("questions")
      .orderBy("createdAt", descending: true)
      .snapshots();

  // マイページのユーザー名を取得するヘルパー関数
  Future<String> _getCurrentUserName() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return "ゲスト";

    try {
      final userDoc = await FirebaseFirestore.instance
          .collection("users")
          .doc(user.uid)
          .get();
      if (userDoc.exists && userDoc.data()!["name"] != null) {
        return userDoc.data()!["name"];
      }
    } catch (_) {}
    return "名前未設定";
  }

  // 質問投稿画面を開こうとしているところか
  bool _opening = false;

  // 質問投稿画面へ遷移
  Future<void> goPost() async {
    final user = FirebaseAuth.instance.currentUser;
    // アプリはログインしてから使うので、ふつうはここに来ない
    if (user == null || _opening) return;

    // マイページの名前を自動取得（待つあいだに、もう一度押せないように）
    _opening = true;
    final String currentUserName;
    try {
      currentUserName = await _getCurrentUserName();
    } finally {
      _opening = false;
    }

    if (!mounted) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => QnaPostScreen(
          // マイページの名前をそのまま保存する
          onSubmit: (title, content) => saveOrQueue(
            FirebaseFirestore.instance.collection("questions").add({
              "title": title,
              "content": content,
              "userName": currentUserName,
              "userId": user.uid,
              "answerCount": 0,
              "createdAt": FieldValue.serverTimestamp(),
            }),
          ),
        ),
      ),
    );
  }

  void goDetail(Question q) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => QnaDetailScreen(question: q)),
    );
  }

  static Color get _blue => AppColors.primary;

  // ブロックした人が変わったら、一覧を出しなおす
  void _onBlockChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    BlockList.ids.addListener(_onBlockChanged);
  }

  @override
  void dispose() {
    BlockList.ids.removeListener(_onBlockChanged);
    searchController.dispose();
    super.dispose();
  }

  // 入力欄の×で、文字と絞り込みを消す
  void _clearSearch() {
    searchController.clear();
    setState(() => keyword = "");
  }

  // 質問がないときなどの案内（上のほうに出す）
  Widget _buildMessage({
    required IconData icon,
    required String title,
    String? subtitle,
  }) {
    return Align(
      alignment: const Alignment(0, -0.5),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: _blue, width: 2),
            ),
            child: AppIcon(icon, color: _blue, size: 30),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: context.pal.text),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: context.pal.muted),
            ),
          ],
        ],
      ),
    );
  }

  // 質問1件分のカード（上に回答の札と日時、まん中に題名と内容、下に名前）
  Widget _buildQuestionCard(Question q) {
    final p = context.pal;
    final answerCount = q.totalAnswers;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: LinkCard(
        onTap: () => goDetail(q),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                answerCount == 0
                    ? const LinkPill('回答募集中', tone: LinkPillTone.orange)
                    : LinkPill('回答 $answerCount件', icon: AppIcons.chatCircle),
                const Spacer(),
                Text(
                  q.postedAtText,
                  style: TextStyle(fontSize: 12, color: p.muted),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              q.displayTitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 16,
                height: 1.45,
                fontWeight: FontWeight.bold,
                color: p.text,
              ),
            ),
            if (q.previewBody.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                q.previewBody,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.5,
                  color: p.secondary,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                UserIcon(
                  // 一覧では、カード全体が質問を開くボタン
                  tappable: false,
                  userId: q.userId,
                  userName: q.userName,
                  radius: 11,
                ),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    q.userName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: p.secondary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // しぼりこみ：0 すべて／1 回答募集中／2 自分の質問
  int _filter = 0;
  static const _filters = ['すべて', '回答募集中', '自分の質問'];

  bool _matchesFilter(Question q) {
    switch (_filter) {
      case 1:
        return q.totalAnswers == 0;
      case 2:
        return q.userId == FirebaseAuth.instance.currentUser?.uid;
      default:
        return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return Scaffold(
      backgroundColor: p.page,
      appBar: AppBar(
        backgroundColor: p.page,
        foregroundColor: p.text,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        titleSpacing: 0,
        title: const Text(
          "Q&A",
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 7),
            child: NotificationBellButton(
              color: p.text,
              badgeBorderColor: p.page,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: LinkSearchField(
              controller: searchController,
              hint: "質問を検索",
              onChanged: (v) => setState(() => keyword = v),
              onClear: _clearSearch,
            ),
          ),
          LinkFilterChips(
            labels: _filters,
            selected: _filter,
            onSelected: (i) => setState(() => _filter = i),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _questions,
              builder: (context, snapshot) {
                if (!snapshot.hasData && !snapshot.hasError) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return const EmptyMessage(
                    icon: AppIcons.cloudSlash,
                    text: "質問を読み込めませんでした",
                    subText: "通信の状態を確かめて、もう一度お試しください",
                  );
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return _buildMessage(
                    icon: AppIcons.question,
                    title: "質問はまだありません",
                    subtitle: "右下の「質問する」から投稿できます",
                  );
                }

                final questions = snapshot.data!.docs
                    .map((doc) => Question.fromFirestore(doc))
                    .toList();

                // ブロックした人の質問は出さない
                final filteredQuestions = questions.where((q) {
                  if (BlockList.isBlocked(q.userId)) return false;
                  if (!_matchesFilter(q)) return false;
                  if (keyword.isEmpty) return true;
                  return q.title.contains(keyword) ||
                      q.content.contains(keyword) ||
                      q.userName.contains(keyword);
                }).toList();

                if (filteredQuestions.isEmpty) {
                  return _buildMessage(
                    icon: AppIcons.magnifyingGlassMinus,
                    title: keyword.isNotEmpty
                        ? "一致する質問が見つかりません"
                        : _filter == 2
                        ? "まだ質問していません"
                        : "回答を待っている質問はありません",
                  );
                }

                // 右下のボタンに隠れないよう、下を広めにあける
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                  itemCount: filteredQuestions.length,
                  itemBuilder: (_, i) =>
                      _buildQuestionCard(filteredQuestions[i]),
                );
              },
            ),
          ),
        ],
      ),

      // 質問する（文字付きの丸いボタン）
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primaryStrong,
        foregroundColor: Colors.white,
        elevation: 3,
        shape: const StadiumBorder(),
        onPressed: goPost,
        icon: const AppIcon(AppIcons.pencilSimple),
        label: const Text(
          "質問する",
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

// =========================
// 投稿画面（名前入力なし）
// =========================

class QnaPostScreen extends StatefulWidget {
  // その場で読む（テーマの色を変えたら、すぐ変わる）
  Color get primaryColor => AppColors.primary;

  // 質問を保存する（失敗したら例外）
  final Future<void> Function(String title, String content) onSubmit;

  const QnaPostScreen({super.key, required this.onSubmit});

  @override
  State<QnaPostScreen> createState() => _QnaPostScreenState();
}

class _QnaPostScreenState extends State<QnaPostScreen> {
  static Color get _blue => AppColors.primary;

  final title = TextEditingController();
  final content = TextEditingController();

  bool _sending = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();

    // 文字数の表示と、ボタンの押せる・押せないを入力に合わせて変える
    title.addListener(() {
      if (mounted) setState(() {});
    });
    content.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    title.dispose();
    content.dispose();
    super.dispose();
  }

  // タイトルと内容の両方が入っているときだけ投稿できる
  // 失敗したときは、書いた文を残したまま、ボタンの上に赤い文字で知らせる
  Future<void> submit() async {
    if (_sending || title.text.trim().isEmpty || content.text.trim().isEmpty) {
      return;
    }

    setState(() {
      _sending = true;
      _errorText = null;
    });

    try {
      await widget.onSubmit(title.text.trim(), content.text);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint("質問を投稿できませんでした: $e");
      if (!mounted) return;
      setState(() {
        _sending = false;
        _errorText = "投稿できませんでした。もう一度ためしてください";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final canSubmit =
        !_sending &&
        title.text.trim().isNotEmpty &&
        content.text.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: context.pal.card,

      appBar: AppBar(
        backgroundColor: context.pal.card,
        foregroundColor: context.pal.text,
        elevation: 0,
        surfaceTintColor: context.pal.card,
        scrolledUnderElevation: 0,
        titleSpacing: 0,
        title: const Text(
          "質問投稿",
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 19),
        ),
      ),

      body: SafeArea(
        child: Column(
          children: [
            // ==========================================
            // 入力欄（スクロールできる）
            // ==========================================
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(17, 4, 17, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AppFieldLabel("タイトル"),

                    TextField(
                      controller: title,
                      autofocus: true,
                      maxLength: 40,
                      textInputAction: TextInputAction.next,
                      cursorColor: _blue,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: context.pal.text,
                      ),
                      decoration: appFieldDecoration(
                        context,
                        "例：英単語を効率よく覚えるコツは？",
                      ).copyWith(counterText: ""),
                    ),

                    Padding(
                      padding: const EdgeInsets.only(top: 6, right: 2),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          "${title.text.characters.length}/40",
                          style: TextStyle(
                            fontSize: 12,
                            color: context.pal.muted,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 10),

                    const AppFieldLabel("質問の内容"),

                    TextField(
                      controller: content,
                      minLines: 6,
                      maxLines: 12,
                      keyboardType: TextInputType.multiline,
                      cursorColor: _blue,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.6,
                        color: context.pal.text,
                      ),
                      decoration: appFieldDecoration(
                        context,
                        "くわしい内容を書いてください\n例：毎日100個覚えても、すぐ忘れてしまいます",
                      ),
                    ),

                    const SizedBox(height: 8),

                    // 公開されることの案内と、文字数
                    Row(
                      children: [
                        AppIcon(
                          AppIcons.globe,
                          size: 14,
                          color: context.pal.muted,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            "投稿した質問は、ほかのユーザーにも公開されます",
                            style: TextStyle(
                              fontSize: 12,
                              color: context.pal.muted,
                            ),
                          ),
                        ),
                        Text(
                          "${content.text.characters.length}文字",
                          style: TextStyle(
                            fontSize: 12,
                            color: context.pal.muted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // ==========================================
            // 投稿するボタン（下に固定。キーボードが出たらその上に来る）
            // ==========================================
            Container(
              padding: const EdgeInsets.fromLTRB(17, 10, 17, 12),
              decoration: BoxDecoration(color: context.pal.card),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_errorText != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        _errorText!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.red,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: canSubmit ? submit : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryStrong,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: context.pal.isDark
                            ? Colors.white12
                            : AppColors.border,
                        disabledForegroundColor: context.pal.muted,
                        elevation: 0,
                        // 両端が丸いボタン
                        shape: const StadiumBorder(),
                      ),
                      child: Text(
                        _sending ? "投稿しています…" : "投稿する",
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =========================
// 詳細・回答・返信画面
// =========================

class QnaDetailScreen extends StatefulWidget {
  final Question question;
  // その場で読む（テーマの色を変えたら、すぐ変わる）
  Color get primaryColor => AppColors.primary;

  const QnaDetailScreen({super.key, required this.question});

  @override
  State<QnaDetailScreen> createState() => _QnaDetailScreenState();
}

class _QnaDetailScreenState extends State<QnaDetailScreen> {
  final answerText = TextEditingController();
  bool _sending = false;

  late final DocumentReference<Map<String, dynamic>> _questionRef =
      FirebaseFirestore.instance
          .collection("questions")
          .doc(widget.question.id);

  // 質問（編集されたら、すぐに出しなおす）
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _questionStream =
      _questionRef.snapshots();

  // 回答（1件ずつのデータ。古い順）
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _answerStream =
      _questionRef.collection("answers").orderBy("createdAt").snapshots();

  // マイページのユーザー名を取得するヘルパー
  Future<String> _getCurrentUserName() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return "ゲスト";

    try {
      final userDoc = await FirebaseFirestore.instance
          .collection("users")
          .doc(user.uid)
          .get();
      if (userDoc.exists && userDoc.data()!["name"] != null) {
        return userDoc.data()!["name"];
      }
    } catch (_) {}
    return "名前未設定";
  }

  // 回答を足す（answers/{id} を1件作り、質問の回答の数を1つ増やす）
  Future<void> addAnswer() async {
    final text = answerText.text.trim();
    if (text.isEmpty || _sending) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    setState(() => _sending = true);
    try {
      final currentUserName = await _getCurrentUserName();

      final batch = FirebaseFirestore.instance.batch();
      final answerRef = _questionRef.collection("answers").doc();
      batch.set(answerRef, {
        "userId": user.uid,
        "userName": currentUserName,
        "text": text,
        "createdAt": FieldValue.serverTimestamp(),
      });
      batch.update(_questionRef, {"answerCount": FieldValue.increment(1)});
      await saveOrQueue(batch.commit());

      answerText.clear();

      // 質問した人に知らせる
      unawaited(
        QnaNotifier.send(
          type: QnaNotifier.answer,
          myUid: user.uid,
          myName: currentUserName,
          questionId: widget.question.id,
          answerId: answerRef.id,
          to: [widget.question.userId],
        ),
      );
    } catch (e) {
      debugPrint("回答を送れませんでした: $e");
      if (mounted) await showErrorDialog(context, "回答を送れませんでした。もう一度ためしてください。");
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  // 回答を消す（その回答への返信もいっしょに消す）
  Future<void> deleteAnswer(Answer a) async {
    if (!await _confirmDelete("回答を削除", "この回答を削除しますか？\nついている返信も消えます。")) {
      return;
    }
    try {
      final ref = _questionRef.collection("answers").doc(a.id);
      final replies = await ref.collection("replies").get();

      final batch = FirebaseFirestore.instance.batch();
      for (final r in replies.docs) {
        batch.delete(r.reference);
      }
      batch.delete(ref);
      batch.update(_questionRef, {"answerCount": FieldValue.increment(-1)});
      await saveOrQueue(batch.commit());
    } catch (e) {
      debugPrint("回答を消せませんでした: $e");
      if (mounted) await showErrorDialog(context, "回答を消せませんでした。もう一度ためしてください。");
    }
  }

  // 古い回答（配列）を消す。配列を書きかえられるのは、質問を書いた人だけ
  Future<void> _deleteLegacyAnswer(Question q, Answer a) async {
    if (!await _confirmDelete("回答を削除", "この回答を削除しますか？")) return;
    final rest = q.answers.where((x) => x != a).map((x) {
      return {
        "id": x.id,
        "userName": x.userName,
        "text": x.text,
        "userId": x.userId,
        "replies": x.replies.map((r) => r.toMap()).toList(),
      };
    }).toList();

    try {
      await saveOrQueue(_questionRef.update({"answers": rest}));
    } catch (e) {
      debugPrint("回答を消せませんでした: $e");
      if (mounted) await showErrorDialog(context, "回答を消せませんでした。もう一度ためしてください。");
    }
  }

  // 返信の画面を開こうとしているところか
  bool _openingReply = false;

  // 返信を足す（answers/{回答}/replies/{id} を1件作る）
  Future<void> addReply(Answer a) async {
    final textController = TextEditingController();
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _openingReply) return;

    // 名前を読むあいだに、もう一度押せないように
    _openingReply = true;
    final String currentUserName;
    try {
      currentUserName = await _getCurrentUserName();
    } finally {
      _openingReply = false;
    }

    if (!mounted) return;

    final p = context.pal;
    var sending = false;
    await showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: p.card,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            "${a.userName} さんに返信",
            style: TextStyle(
              color: p.text,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: TextField(
            controller: textController,
            autofocus: true,
            maxLength: 500,
            minLines: 1,
            maxLines: 5,
            cursorColor: _blue,
            style: TextStyle(color: p.text, fontSize: 15),
            decoration: dialogFieldDecoration(context, "返信を入力"),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text("キャンセル", style: TextStyle(color: p.secondary)),
            ),
            TextButton(
              onPressed: sending
                  ? null
                  : () async {
                      final text = textController.text.trim();
                      if (text.isNotEmpty) {
                        // 送っている間は、もう一度押せない
                        setDialogState(() => sending = true);
                        try {
                          final replyRef = _questionRef
                              .collection("answers")
                              .doc(a.id)
                              .collection("replies")
                              .doc();
                          await saveOrQueue(
                            replyRef.set({
                              "userId": user.uid,
                              "userName": currentUserName,
                              "text": text,
                              "createdAt": FieldValue.serverTimestamp(),
                            }),
                          );

                          // 回答した人と、質問した人に知らせる
                          unawaited(
                            QnaNotifier.send(
                              type: QnaNotifier.reply,
                              myUid: user.uid,
                              myName: currentUserName,
                              questionId: widget.question.id,
                              answerId: a.id,
                              replyId: replyRef.id,
                              to: [a.userId, widget.question.userId],
                            ),
                          );
                        } catch (e) {
                          debugPrint("返信を送れませんでした: $e");
                          // 書いた文は残したまま、知らせる
                          if (!dialogContext.mounted) return;
                          setDialogState(() => sending = false);
                          await showErrorDialog(
                            dialogContext,
                            "返信を送れませんでした。もう一度ためしてください。",
                          );
                          return;
                        }
                      }
                      if (!dialogContext.mounted) return;
                      Navigator.pop(dialogContext);
                    },
              child: Text(
                sending ? "送信中…" : "送信",
                style: TextStyle(
                  color: sending ? p.muted : _blue,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    // textController は dispose しない（閉じる動きの間も入力欄が使うため。あとは自動で消える）
  }

  // 質問編集
  Future<void> editQuestion(Question q) async {
    final t = TextEditingController(text: q.title);
    final c = TextEditingController(text: q.content);

    final p = context.pal;
    final fieldStyle = TextStyle(color: p.text, fontSize: 15);
    var saving = false;
    await showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: p.card,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            "質問を編集",
            style: TextStyle(
              color: p.text,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: t,
                  maxLength: 40,
                  cursorColor: _blue,
                  style: fieldStyle,
                  decoration: dialogFieldDecoration(context, "タイトル"),
                ),
                const SizedBox(height: 4),
                TextField(
                  controller: c,
                  minLines: 3,
                  maxLines: 8,
                  cursorColor: _blue,
                  style: fieldStyle,
                  decoration: dialogFieldDecoration(context, "質問の内容"),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text("キャンセル", style: TextStyle(color: p.secondary)),
            ),
            TextButton(
              onPressed: saving
                  ? null
                  : () async {
                      // タイトルと内容のどちらかが空なら、保存しない（投稿のときと同じ）
                      if (t.text.trim().isEmpty || c.text.trim().isEmpty) {
                        return;
                      }
                      // 保存しているあいだは、もう一度押せない
                      setDialogState(() => saving = true);
                      try {
                        await saveOrQueue(
                          _questionRef.update({
                            "title": t.text.trim(),
                            "content": c.text,
                          }),
                        );
                      } catch (e) {
                        debugPrint("質問を保存できませんでした: $e");
                        if (!dialogContext.mounted) return;
                        setDialogState(() => saving = false);
                        await showErrorDialog(
                          dialogContext,
                          "質問を保存できませんでした。もう一度ためしてください。",
                        );
                        return;
                      }
                      if (!dialogContext.mounted) return;
                      Navigator.pop(dialogContext);
                    },
              child: Text(
                saving ? "保存中…" : "保存",
                style: TextStyle(
                  color: saving ? p.muted : _blue,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 削除してよいか、たしかめる
  Future<bool> _confirmDelete(String title, String message) async {
    final ok = await showConfirmDialog(
      context,
      title: title,
      message: message,
      okText: "削除",
      okColor: AppColors.red,
    );
    return ok == true && mounted;
  }

  // 質問削除（回答と返信を先に消してから、質問を消す）
  Future<void> deleteQuestion() async {
    if (!await _confirmDelete("質問を削除", "この質問を削除しますか？\nついている回答と返信も消えます。")) {
      return;
    }
    try {
      await deleteQuestionCompletely(_questionRef);
    } catch (e) {
      debugPrint("質問を消せませんでした: $e");
      if (mounted) await showErrorDialog(context, "質問を消せませんでした。もう一度ためしてください。");
      return;
    }
    if (!mounted) return;
    Navigator.pop(context);
  }

  static Color get _blue => AppColors.primary;

  @override
  void initState() {
    super.initState();

    // ブロックした人が変わったら、回答を出しなおす
    BlockList.ids.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    BlockList.ids.removeListener(_refresh);
    answerText.dispose();
    super.dispose();
  }

  // 「質問者」の小さな札
  Widget _askerBadge() => const LinkPill('質問者', size: 10.5);

  // うすい灰色の角丸のカード
  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: context.pal.card,
      borderRadius: BorderRadius.circular(20),
    );
  }

  // ==============================================================
  // 質問のカード（だれが・いつ・タイトル・内容）
  // ==============================================================
  Widget _buildQuestionCard(Question q) {
    final p = context.pal;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              UserIcon(userId: q.userId, userName: q.userName, radius: 17),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      q.userName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: p.text,
                      ),
                    ),
                    Text(
                      q.postedAtText,
                      style: TextStyle(fontSize: 12, color: p.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SelectableText(
            q.displayTitle,
            style: TextStyle(
              fontSize: 18,
              height: 1.45,
              fontWeight: FontWeight.bold,
              color: p.text,
            ),
          ),
          if (q.previewBody.isNotEmpty) ...[
            const SizedBox(height: 8),
            SelectableText(
              q.previewBody,
              style: TextStyle(fontSize: 15, height: 1.65, color: p.text),
            ),
          ],
        ],
      ),
    );
  }

  // ==============================================================
  // 回答1件分のカード（だれが・回答・返信・返信するボタン）
  // ==============================================================
  Widget _buildAnswerCard(Question q, Answer a, User? currentUser) {
    final bool isMyAnswer = currentUser != null && a.userId == currentUser.uid;
    final bool isAsker = a.userId.isNotEmpty && a.userId == q.userId;
    final bool isMyQuestion =
        currentUser != null && q.userId == currentUser.uid;
    final bool canDelete = a.legacy ? isMyQuestion : isMyAnswer;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(16, 12, 6, 6),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              UserIcon(userId: a.userId, userName: a.userName, radius: 14),
              const SizedBox(width: 8),
              // 名前と札は左に詰め、メニューは右端に置く
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        a.userName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: context.pal.text,
                        ),
                      ),
                    ),
                    if (isAsker) ...[const SizedBox(width: 6), _askerBadge()],
                    if (!a.legacy) ...[
                      Text(
                        "  ・  ${qnaTimeText(a.createdAt)}",
                        style: TextStyle(
                          fontSize: 12,
                          color: context.pal.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // 自分の回答は削除、ほかの人の回答は報告・ブロック
              // 古い回答（配列）を消せるのは、質問を書いた人だけ
              if (canDelete)
                PopupMenuButton(
                  icon: AppIcon(AppIcons.dotsThree, color: context.pal.muted),
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: "delete", child: Text("削除")),
                    if (!isMyAnswer)
                      const PopupMenuItem(
                        value: "report",
                        child: Text("報告・ブロック"),
                      ),
                  ],
                  onSelected: (v) {
                    if (v == "delete") {
                      a.legacy ? _deleteLegacyAnswer(q, a) : deleteAnswer(a);
                    }
                    if (v == "report") _reportAnswer(q, a);
                  },
                )
              else if (!isMyAnswer)
                IconButton(
                  tooltip: "報告・ブロック",
                  icon: AppIcon(AppIcons.dotsThree, color: context.pal.muted),
                  onPressed: () => _reportAnswer(q, a),
                )
              else
                const SizedBox(height: 40),
            ],
          ),

          Padding(
            padding: const EdgeInsets.only(right: 10, top: 2),
            child: Text(
              a.text,
              style: TextStyle(
                fontSize: 15,
                height: 1.6,
                color: context.pal.text,
              ),
            ),
          ),

          // 新しい回答の返信（1件ずつのデータ）
          if (!a.legacy)
            _AnswerReplies(
              key: ValueKey("replies_${a.id}"),
              repliesRef: _questionRef
                  .collection("answers")
                  .doc(a.id)
                  .collection("replies"),
              questionId: q.id,
              answerId: a.id,
            ),

          // 古い回答の返信（うすい灰色の面にまとめ、少し右に下げる）
          if (a.legacy && a.replies.isNotEmpty)
            Container(
              margin: const EdgeInsets.fromLTRB(0, 10, 10, 0),
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
              decoration: BoxDecoration(
                color: context.pal.page,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final r in a.replies.where(
                    (r) => !BlockList.isBlocked(r.userId),
                  ))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          UserIcon(
                            userId: r.userId,
                            userName: r.userName,
                            radius: 11,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: "${r.userName}  ",
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  TextSpan(text: r.text),
                                ],
                              ),
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 1.5,
                                color: context.pal.text,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),

          // 古い回答には返信できない（配列は、質問を書いた人しか書きかえられないため）
          if (a.legacy)
            const SizedBox(height: 10)
          else
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => addReply(a),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primaryInk,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  minimumSize: const Size(0, 36),
                ),
                icon: const AppIcon(AppIcons.arrowBendUpLeft, size: 18),
                label: const Text(
                  "返信する",
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // 回答を報告・ブロック
  void _reportAnswer(Question q, Answer a) {
    showReportBlockMenu(
      context,
      userId: a.userId,
      userName: a.userName,
      target: ReportTarget.answer,
      path: a.legacy
          ? "questions/${q.id}（answers の id: ${a.id}）"
          : "questions/${q.id}/answers/${a.id}",
      text: a.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _questionStream,
      builder: (context, questionSnap) {
        final doc = questionSnap.data;
        final q = (doc != null && doc.exists)
            ? Question.fromFirestore(doc)
            : widget.question;

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _answerStream,
          builder: (context, answerSnap) {
            final newAnswers = (answerSnap.data?.docs ?? []).map(
              (d) => Answer.fromMap(d.id, d.data()),
            );
            // 古い回答（配列）が先、そのあとに新しい回答。ブロックした人の回答は出さない
            final answers = [
              ...q.answers,
              ...newAnswers,
            ].where((a) => !BlockList.isBlocked(a.userId)).toList();

            return _buildPage(q, answers);
          },
        );
      },
    );
  }

  Widget _buildPage(Question q, List<Answer> answers) {
    final currentUser = FirebaseAuth.instance.currentUser;
    final bool isMyQuestion =
        currentUser != null && q.userId == currentUser.uid;

    return Scaffold(
      backgroundColor: context.pal.card,

      appBar: AppBar(
        backgroundColor: context.pal.card,
        foregroundColor: context.pal.text,
        elevation: 0,
        surfaceTintColor: context.pal.card,
        scrolledUnderElevation: 0,
        titleSpacing: 0,
        title: const Text(
          "質問",
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
        ),
        actions: [
          if (isMyQuestion)
            PopupMenuButton(
              icon: AppIcon(AppIcons.dotsThreeVertical),
              itemBuilder: (_) => [
                PopupMenuItem(value: "edit", child: Text("質問を編集")),
                PopupMenuItem(value: "delete", child: Text("質問を削除")),
              ],
              onSelected: (v) {
                if (v == "edit") editQuestion(q);
                if (v == "delete") deleteQuestion();
              },
            )
          else
            IconButton(
              tooltip: "報告・ブロック",
              icon: AppIcon(AppIcons.dotsThreeVertical),
              onPressed: () => showReportBlockMenu(
                context,
                userId: q.userId,
                userName: q.userName,
                target: ReportTarget.question,
                path: "questions/${q.id}",
                text: "${q.title}\n${q.content}",
              ),
            ),
        ],
      ),

      body: SafeArea(
        child: Column(
          children: [
            // ==========================================
            // 質問と回答（スクロールできる）
            // ==========================================
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(16, 4, 16, 16),
                children: [
                  _buildQuestionCard(q),

                  SizedBox(height: 18),

                  Padding(
                    padding: EdgeInsets.fromLTRB(4, 0, 4, 10),
                    child: Text(
                      "回答 ${answers.length}件",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: context.pal.text,
                      ),
                    ),
                  ),

                  if (answers.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 28),
                      child: Column(
                        children: [
                          AppIcon(
                            AppIcons.chatCircle,
                            color: context.pal.muted,
                            size: 28,
                          ),
                          SizedBox(height: 8),
                          Text(
                            "まだ回答はありません",
                            style: TextStyle(
                              fontSize: 14,
                              color: context.pal.secondary,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            "下の入力欄から、最初の回答を書いてみよう",
                            style: TextStyle(
                              fontSize: 12,
                              color: context.pal.muted,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    for (final a in answers)
                      _buildAnswerCard(q, a, currentUser),
                ],
              ),
            ),

            // ==========================================
            // 回答の入力欄（下に固定。チャットの入力欄と同じ形）
            // ==========================================
            Container(
              padding: const EdgeInsets.fromLTRB(17, 8, 12, 10),
              decoration: BoxDecoration(color: context.pal.card),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: answerText,
                      minLines: 1,
                      maxLines: 4,
                      keyboardType: TextInputType.multiline,
                      cursorColor: _blue,
                      style: const TextStyle(fontSize: 15, height: 1.4),
                      decoration: InputDecoration(
                        hintText: "回答を書く",
                        hintStyle: TextStyle(color: context.pal.muted),
                        filled: true,
                        fillColor: context.pal.page,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(color: _blue, width: 1.5),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 8),

                  // 送信ボタン（文字がないときは灰色で押せない）
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    // 打つたびに画面全体を作りなおさず、ボタンの色だけ変える
                    child: ValueListenableBuilder(
                      valueListenable: answerText,
                      builder: (context, value, _) {
                        final canSend =
                            value.text.trim().isNotEmpty && !_sending;
                        return Material(
                          color: canSend
                              ? AppColors.primaryStrong
                              : (context.pal.isDark
                                    ? Colors.white12
                                    : AppColors.border),
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: canSend ? addAnswer : null,
                            child: SizedBox(
                              width: 42,
                              height: 42,
                              child: AppIcon(
                                AppIcons.paperPlaneRightFill,
                                size: 22,
                                color: canSend
                                    ? Colors.white
                                    : context.pal.muted,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =========================
// 回答についた返信（1件ずつのデータ。古い順）
// ・自分の返信は、長押しで消せる。ほかの人の返信は、長押しで報告・ブロック
// ・ブロックした人の返信は出さない
// =========================

class _AnswerReplies extends StatefulWidget {
  final CollectionReference<Map<String, dynamic>> repliesRef;
  final String questionId;
  final String answerId;
  // その場で読む（テーマの色を変えたら、すぐ変わる）
  Color get primaryColor => AppColors.primary;

  const _AnswerReplies({
    super.key,
    required this.repliesRef,
    required this.questionId,
    required this.answerId,
  });

  @override
  State<_AnswerReplies> createState() => _AnswerRepliesState();
}

class _AnswerRepliesState extends State<_AnswerReplies> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream = widget
      .repliesRef
      .orderBy("createdAt")
      .snapshots();

  Future<void> _onLongPress(Reply r) async {
    final me = FirebaseAuth.instance.currentUser?.uid;

    if (r.userId != me) {
      await showReportBlockMenu(
        context,
        userId: r.userId,
        userName: r.userName,
        target: ReportTarget.reply,
        path:
            "questions/${widget.questionId}/answers/${widget.answerId}/replies/${r.id}",
        text: r.text,
      );
      return;
    }

    final ok = await showConfirmDialog(
      context,
      title: "返信を削除",
      message: "この返信を削除しますか？",
      okText: "削除",
      okColor: AppColors.red,
    );
    if (ok != true) return;

    try {
      await widget.repliesRef.doc(r.id).delete();
    } catch (e) {
      debugPrint("返信を消せませんでした: $e");
      if (mounted) await showErrorDialog(context, "返信を消せませんでした。もう一度ためしてください。");
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snapshot) {
        final replies = (snapshot.data?.docs ?? [])
            .map((d) => Reply.fromMap(d.data(), id: d.id))
            .where((r) => !BlockList.isBlocked(r.userId))
            .toList();

        if (replies.isEmpty) return SizedBox.shrink();

        return Container(
          margin: EdgeInsets.fromLTRB(0, 10, 10, 0),
          padding: EdgeInsets.fromLTRB(4, 6, 4, 2),
          decoration: BoxDecoration(
            color: context.pal.page,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final r in replies)
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onLongPress: () => _onLongPress(r),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(8, 4, 8, 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        UserIcon(
                          userId: r.userId,
                          userName: r.userName,
                          radius: 11,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: "${r.userName}  ",
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                                TextSpan(text: r.text),
                              ],
                            ),
                            style: TextStyle(
                              fontSize: 13.5,
                              height: 1.5,
                              color: context.pal.text,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

// =========================
// Q・A の印（Q：青い四角に白い字 / A：うすい青に青い字）
// =========================

class QaMark extends StatelessWidget {
  final String letter;
  final double size;

  const QaMark({super.key, required this.letter, this.size = 22});

  @override
  Widget build(BuildContext context) {
    final isQ = letter == "Q";
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isQ ? AppColors.primary : context.pal.primarySoft,
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Text(
        letter,
        style: TextStyle(
          fontSize: size * 0.6,
          height: 1,
          fontWeight: FontWeight.w800,
          color: isQ ? Colors.white : AppColors.primaryInk,
        ),
      ),
    );
  }
}

class UserIcon extends StatefulWidget {
  final String userId;
  final String userName;
  final double radius;
  // その場で読む（テーマの色を変えたら、すぐ変わる）
  Color get primaryColor => AppColors.primary;

  // 押すと、その人のページを開くか
  final bool tappable;

  // 丸の色
  final Color? backgroundColor;

  const UserIcon({
    this.backgroundColor,
    this.tappable = true,
    super.key,
    required this.userId,
    required this.userName,
    required this.radius,
  });

  @override
  State<UserIcon> createState() => _UserIconState();
}

class _UserIconState extends State<UserIcon> {
  // 描き直すたびに読み直さないよう、1回だけ作る（人が変わったときだけ作りなおす）
  late Stream<DocumentSnapshot<Map<String, dynamic>>> _user = _read();

  Stream<DocumentSnapshot<Map<String, dynamic>>> _read() => FirebaseFirestore
      .instance
      .collection("users")
      .doc(widget.userId)
      .snapshots();

  @override
  void didUpdateWidget(UserIcon old) {
    super.didUpdateWidget(old);
    if (old.userId != widget.userId && widget.userId.isNotEmpty) {
      _user = _read();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.tappable || widget.userId.isEmpty) return _buildIcon(context);

    return Semantics(
      button: true,
      label: "${widget.userName}さんのページを開く",
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => openUserProfile(context, widget.userId),
        child: _buildIcon(context),
      ),
    );
  }

  Widget _buildIcon(BuildContext context) {
    if (widget.userId.isEmpty) {
      return _defaultIcon(context);
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _user,
      builder: (context, snapshot) {
        // 読み込み中・データが存在しない
        if (!snapshot.hasData || !snapshot.data!.exists) {
          return _defaultIcon(context);
        }

        final data = snapshot.data!.data();

        // マイページで保存している「icon」を取得
        final String icon = data?["icon"]?.toString() ?? "";

        // アイコン未設定
        if (icon.isEmpty) {
          return _defaultIcon(context);
        }

        // マイページと同じ画像を表示
        return CircleAvatar(
          radius: widget.radius,
          backgroundColor: widget.backgroundColor ?? AppColors.primarySoft,
          backgroundImage: NetworkImage(icon),
        );
      },
    );
  }

  // 写真がない人のアイコン（指定された大きさで出す）
  Widget _defaultIcon(BuildContext context) {
    return CircleAvatar(
      radius: widget.radius,
      backgroundColor: widget.backgroundColor ?? AppColors.primarySoft,
      child: NoPhotoMark(diameter: widget.radius * 2),
    );
  }
}
