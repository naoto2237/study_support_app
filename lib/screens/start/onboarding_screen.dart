// ======================================================================
// 【画面】初回登録画面（ユーザーネーム・学年・学習目標・ユーザーID）
// ・学年・職種と学習目標は、自由入力ではなく一覧からえらぶ（絞り込みに使うため）
//
// 主なクラス: OnboardingScreen
// 開き方: はじめの画面（welcome_screen.dart）で「ゲスト」か「Google」をえらんだあと
// ・上に「プロフィールを入力」、その下の白いカードに4つの入力欄、いちばん下に「保存してはじめる」
// ・入力内容を Firestore の users に保存し、使い方の画面（tutorial_screen.dart）へ進む
// ・Google と連携してきた人には、上に「Google と連携しました」を出し、名前を入れておく
// ・うまくいかなかったことは、赤い文字で出す（ユーザーIDのことは、その欄の下に出す）
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:study_support_app/services/save_or_queue.dart';
import 'package:study_support_app/main.dart' show MainNavigationScreen;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/data/user_id.dart';
import 'package:study_support_app/theme/app_field.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:study_support_app/screens/start/tutorial_screen.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/services/google_account.dart';
import 'package:study_support_app/data/profile_options.dart';
import 'package:study_support_app/theme/option_picker.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static Color get _blue => AppColors.primary;

  final _formKey = GlobalKey<FormState>();

  final nameController = TextEditingController();
  // 学年・職種と学習目標は、一覧からえらぶ（profile_options.dart）
  String? _grade;
  String? _goal;
  final userIdController = TextEditingController();

  // 保存中（ボタンを2回押せないようにする）
  bool _isSaving = false;

  // 保存できなかったときに、ボタンの上に赤い文字で出す文（なければ出さない）
  String? _errorText;

  // ユーザーIDの欄の下に出す文（すでに使われているときなど）
  String? _userIdError;

  // はじめの画面で Google と連携してきたか（連携していたら、上に出す）
  final bool _googleLinked = GoogleAccount.isLinked;

  @override
  void initState() {
    super.initState();

    // Google と連携してきた人は、Google の名前を入れておく（あとで書きかえられる）
    final googleName =
        FirebaseAuth.instance.currentUser?.displayName?.trim() ?? '';
    if (_googleLinked && googleName.isNotEmpty) {
      nameController.text = googleName.length > 20
          ? googleName.substring(0, 20)
          : googleName;
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    userIdController.dispose();
    super.dispose();
  }

  // 入れたユーザーIDを、保存する形（@から始まる）にそろえる
  String get _userId => normalizeUserId(userIdController.text);

  // ======================================================
  // 保存してはじめる
  // ======================================================

  Future<void> save() async {
    if (_isSaving) return;

    setState(() {
      _errorText = null;
      _userIdError = null;
    });

    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      // ログインしていなければ、名前のないアカウント（匿名ログイン）で始める
      User? user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        final credential = await FirebaseAuth.instance.signInAnonymously();
        user = credential.user;
      }

      if (user == null) {
        throw Exception("ユーザーを用意できませんでした");
      }

      final userId = _userId;

      // ユーザーIDが、ほかの人と同じでないか
      final users = FirebaseFirestore.instance.collection("users");
      final uid = user.uid;

      // もう登録してある人は、前の情報を上書きせずに、そのまま始める
      if ((await serverOnly(users.doc(uid).get)).exists) {
        if (!mounted) return;

        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const MainNavigationScreen()),
          (_) => false,
        );
        return;
      }

      final existingUser = await serverOnly(
        users.where("userId", isEqualTo: userId).limit(1).get,
      );

      if (existingUser.docs.isNotEmpty) {
        if (!mounted) return;

        setState(() => _userIdError = "このユーザーIDは、すでに使われています");
        return;
      }

      await saveOrQueue(
        users.doc(uid).set({
          "name": nameController.text.trim(),
          "grade": _grade,
          "goal": _goal,
          "userId": userId,
          "createdAt": FieldValue.serverTimestamp(),
        }, SetOptions(merge: true)),
      );

      if (!mounted) return;

      // はじめの画面（ゲストか Google か）も閉じてから進む
      // （下に残ると、ホームなどの上の帯に「←」が出てしまうため）
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const TutorialScreen()),
        (_) => false,
      );
    } catch (e) {
      debugPrint("プロフィールの保存に失敗しました: $e");

      if (!mounted) return;

      setState(() => _errorText = "保存できませんでした。通信の状態を確かめて、もう一度お試しください");
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // ======================================================
  // 見た目
  // ======================================================

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return Scaffold(
      backgroundColor: HomeTone.bg(context),
      // 左上の「←」で、はじめの画面（ゲストか Google か）に戻れる
      appBar: Navigator.of(context).canPop()
          ? AppBar(
              backgroundColor: HomeTone.bg(context),
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              leading: IconButton(
                icon: AppIcon(AppIcons.arrowLeft, color: p.text),
                onPressed: () => Navigator.of(context).pop(),
              ),
            )
          : null,
      body: SafeArea(
        child: GestureDetector(
          // 入力欄の外を押したら、キーボードを閉じる
          onTap: () => FocusScope.of(context).unfocus(),
          behavior: HitTestBehavior.translucent,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              // パソコンの広い画面でも、横に広がりすぎないようにする
              constraints: const BoxConstraints(maxWidth: 520),
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  17,
                  Navigator.of(context).canPop() ? 4 : 28,
                  17,
                  24,
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildWelcome(p),

                      const SizedBox(height: 24),

                      if (_googleLinked) ...[
                        _buildLinkedNote(p),
                        const SizedBox(height: 16),
                      ],

                      _buildForm(p),

                      const SizedBox(height: 8),

                      Text(
                        "※ あとから、マイページでいつでも変えられます",
                        style: TextStyle(color: p.secondary, fontSize: 12),
                      ),

                      const SizedBox(height: 20),

                      if (_errorText != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            _errorText!,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.5,
                              color: AppColors.red,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),

                      _buildSaveButton(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // 上の「ようこそ」
  Widget _buildWelcome(AppPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "プロフィールを入力",
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: p.text,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          "はじめに、あなたのことを教えてください",
          style: TextStyle(fontSize: 14, color: p.secondary),
        ),
      ],
    );
  }

  // Google と連携してきた人に出す「連携ずみ」
  Widget _buildLinkedNote(AppPalette p) {
    final email = GoogleAccount.email;

    // 灰色の箱には入れず、白い面にそのまま出す
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          AppIcon(AppIcons.checkCircleFill, color: AppColors.green, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Google と連携しました",
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: p.text,
                  ),
                ),
                if (email.isNotEmpty)
                  Text(
                    email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: p.secondary),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // 4つの入力欄
  Widget _buildForm(AppPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildField(
          p,
          title: "名前",
          hint: "例）たろう",
          controller: nameController,
          maxLength: 20,
          validator: (value) =>
              (value == null || value.trim().isEmpty) ? "名前を入れてください" : null,
        ),
        _buildSelect(
          p,
          title: "学年・職種",
          options: ProfileOptions.grades,
          value: _grade,
          onChanged: (v) => setState(() => _grade = v),
        ),
        _buildSelect(
          p,
          title: "学習目標",
          options: ProfileOptions.goals,
          value: _goal,
          onChanged: (v) => setState(() => _goal = v),
        ),
        _buildField(
          p,
          title: "ユーザーID",
          hint: "例）study1234",
          controller: userIdController,
          maxLength: 20,
          isLast: true,
          prefixText: "@",
          note: "友達があなたを探すときに使います。ほかの人と同じIDは使えません",
          errorText: _userIdError,
          onChanged: (_) {
            if (_userIdError != null) setState(() => _userIdError = null);
          },
          validator: userIdProblem,
        ),
      ],
    );
  }

  // 一覧からえらぶ欄1つ分（見出し・えらぶ欄）
  Widget _buildSelect(
    AppPalette p, {
    required String title,
    required List<String> options,
    required String? value,
    required ValueChanged<String> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppFieldLabel(title),
          OptionField(
            bordered: false,
            title: title,
            options: options,
            value: value,
            onChanged: onChanged,
            validator: (v) =>
                (v == null || v.isEmpty) ? "$titleをえらんでください" : null,
          ),
        ],
      ),
    );
  }

  // 入力欄1つ分（見出し・入力・説明）
  Widget _buildField(
    AppPalette p, {
    required String title,
    required String hint,
    required TextEditingController controller,
    required String? Function(String?) validator,
    required int maxLength,
    bool isLast = false,
    String? prefixText,
    String? note,
    String? errorText,
    ValueChanged<String>? onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppFieldLabel(title),
          TextFormField(
            controller: controller,
            validator: validator,
            onChanged: onChanged,
            maxLength: maxLength,
            textInputAction: isLast
                ? TextInputAction.done
                : TextInputAction.next,
            onFieldSubmitted: isLast ? (_) => save() : null,
            style: TextStyle(fontSize: 15, color: p.text),
            decoration: appFieldDecoration(context, hint).copyWith(
              prefixText: prefixText,
              prefixStyle: TextStyle(
                color: p.secondary,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
              errorText: errorText,
              errorMaxLines: 4,
              errorStyle: TextStyle(color: AppColors.red, fontSize: 12),
              helperText: note,
              helperMaxLines: 4,
              helperStyle: TextStyle(color: p.secondary, fontSize: 12),
              // 文字数（0/20）は出さない（上限だけかける）
              counterText: "",
            ),
          ),
        ],
      ),
    );
  }

  // 保存してはじめる
  Widget _buildSaveButton() {
    return SizedBox(
      // はじめの画面・使い方の説明と同じ（高さ48・15 w600）
      height: 48,
      child: ElevatedButton(
        onPressed: _isSaving ? null : save,
        style: ElevatedButton.styleFrom(
          backgroundColor: _blue,
          foregroundColor: Colors.white,
          disabledBackgroundColor: _blue.withValues(alpha: 0.6),
          disabledForegroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: _isSaving
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2.5,
                ),
              )
            : const Text(
                "保存してはじめる",
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
      ),
    );
  }
}
