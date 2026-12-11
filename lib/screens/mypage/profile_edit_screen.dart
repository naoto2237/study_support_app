// ======================================================================
// 【画面】プロフィール編集
//
// 主なクラス: ProfileEditScreen
// 開き方: マイページの編集ボタン
// ・名前・ユーザーID・アイコン（カメラ／写真）などを編集し、users に保存する
// ・入力欄の一部は profile_edit_fields.dart
// ======================================================================

import 'dart:io';

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:study_support_app/services/save_or_queue.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/data/user_id.dart';
import 'package:study_support_app/theme/app_field.dart';
import 'package:study_support_app/theme/app_palette.dart';
import 'package:image_picker/image_picker.dart';
import 'package:study_support_app/screens/mypage/profile_icon_adjust_screen.dart';
import 'package:study_support_app/screens/mypage/profile_edit_fields.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/data/profile_options.dart';
import 'package:study_support_app/screens/mypage/custom_profile_fields.dart';
import 'package:study_support_app/services/icon_storage.dart';
import 'package:study_support_app/theme/confirm_dialog.dart';

class ProfileEditScreen extends StatefulWidget {
  final Map<String, dynamic> data;

  const ProfileEditScreen({super.key, required this.data});

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  final TextEditingController _commentController = TextEditingController();

  final TextEditingController _nameController = TextEditingController();

  final TextEditingController _userIdController = TextEditingController();

  // 学年・職種と学習目標（一覧からえらぶ。profile_options.dart）
  String? _grade;
  String? _goal;

  // 自由項目（見出しと中身を自分で書く。custom_profile_fields.dart）
  final List<CustomProfileField> _customFields = [];

  File? _selectedImage;

  // 「アイコンを削除」を選んだ（保存したときに消す。保存せずに戻れば、そのまま）
  bool _iconRemoved = false;

  bool _isSaving = false;

  // 保存できなかったときの理由（黒いメッセージの代わりに、画面の中に赤い文字で出す）
  String? _userIdError;
  String? _saveError;

  @override
  void initState() {
    super.initState();

    _commentController.text = widget.data["comment"] ?? "";
    _nameController.text = widget.data["name"] ?? "";
    _userIdController.text = widget.data["userId"] ?? "";
    _grade = widget.data["grade"];
    _goal = widget.data["goal"];
    for (final item in CustomProfileField.read(widget.data["customFields"])) {
      _customFields.add(
        CustomProfileField(label: item.label, value: item.value),
      );
    }
    _saved = _contents;
    _savedUserId = (widget.data["userId"] ?? "").toString();
    _loadLatestProfile();
  }

  // 変えたかどうかを調べるための、今の中身と、保存ずみの中身
  List<Object?> get _contents => [
    widget.data["name"],
    widget.data["userId"],
    _commentController.text,
    _grade,
    _goal,
    for (final field in _customFields) ...[field.label.text, field.value.text],
    _selectedImage?.path,
    _iconRemoved,
  ];

  List<Object?> _saved = const [];

  // 保存ずみのユーザーID（変えていなければ、決まりを確かめない）
  late String _savedUserId = (widget.data["userId"] ?? "").toString();

  // 戻る前に、変えた内容があれば確かめる
  Future<void> _confirmLeave() async {
    if (_isSaving) return;

    if (!listEquals(_contents, _saved)) {
      final leave = await showConfirmDialog(
        context,
        title: "保存しないで戻る",
        message: "変えた内容は保存されません。戻りますか？",
        okText: "戻る",
        okColor: AppColors.red,
      );
      if (leave != true) return;
    }

    if (mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    for (final field in _customFields) {
      field.dispose();
    }
    _commentController.dispose();
    _nameController.dispose();
    _userIdController.dispose();
    super.dispose();
  }

  Future<void> _loadLatestProfile() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) return;

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection("users")
          .doc(user.uid)
          .get();

      if (!snapshot.exists) return;

      final latestData = snapshot.data();

      if (latestData == null || !mounted) return;

      setState(() {
        widget.data.clear();
        widget.data.addAll(latestData);
        _savedUserId = (latestData["userId"] ?? "").toString();

        _commentController.text = latestData["comment"] ?? "";
        _saved = _contents;
      });
    } catch (e) {
      debugPrint("プロフィール情報取得エラー: $e");
    }
  }

  // ======================================================
  // アイコンを選択
  // ======================================================

  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();

    final image = await picker.pickImage(source: source, imageQuality: 85);

    if (image == null) return;

    final selectedFile = File(image.path);

    if (!mounted) return;

    // アイコン調整画面へ
    final adjustedImage = await Navigator.push<File>(
      context,
      MaterialPageRoute(
        builder: (context) => ProfileIconAdjustScreen(image: selectedFile),
      ),
    );

    if (adjustedImage == null) return;

    setState(() {
      _selectedImage = adjustedImage;
      _iconRemoved = false;
    });
  }

  Future<void> _editName() async {
    _nameController.text = widget.data["name"] ?? "";

    final result = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: HomeTone.bg(context),
          title: Text(
            "名前を変更",
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: context.pal.text,
            ),
          ),
          content: TextField(
            controller: _nameController,
            maxLength: 20,
            autofocus: true,
            decoration: appFieldDecoration(context, "名前を入力する"),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: Text(
                "キャンセル",
                style: TextStyle(color: context.pal.secondary),
              ),
            ),
            TextButton(
              onPressed: () {
                final name = _nameController.text.trim();

                if (name.isEmpty) return;

                Navigator.pop(context, name);
              },
              child: Text(
                "変更",
                style: TextStyle(
                  color: AppColors.primaryInk,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (!mounted) return;

    // やめたときは、打ちかけの文字を元に戻す（そのまま保存されないように）
    if (result == null) {
      _nameController.text = (widget.data["name"] ?? "").toString();
      return;
    }

    setState(() {
      widget.data["name"] = result;
      _nameController.text = result;
    });
  }

  Future<void> _editUserId() async {
    _userIdController.text = userIdBody(
      (widget.data["userId"] ?? "").toString(),
    );
    String? problem;

    final result = await showDialog<String>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            backgroundColor: HomeTone.bg(context),
            title: Text(
              "ユーザーIDを変更",
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: context.pal.text,
              ),
            ),
            content: TextField(
              controller: _userIdController,
              maxLength: 20,
              autofocus: true,
              decoration: appFieldDecoration(
                context,
                "例）study1234",
              ).copyWith(prefixText: "@", errorText: problem, errorMaxLines: 4),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                },
                child: Text(
                  "キャンセル",
                  style: TextStyle(color: context.pal.secondary),
                ),
              ),

              TextButton(
                onPressed: () {
                  // 登録のときと同じ決まり（前のIDのままなら、そのまま閉じる）
                  final userId = normalizeUserId(_userIdController.text);
                  final found = userId == _savedUserId
                      ? null
                      : userIdProblem(userId);

                  if (found != null) {
                    setDialogState(() => problem = found);
                    return;
                  }

                  Navigator.pop(context, userId);
                },
                child: Text(
                  "変更",
                  style: TextStyle(
                    color: AppColors.primaryInk,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (!mounted) return;

    // やめたときは、打ちかけの文字を元に戻す（そのまま保存されないように）
    if (result == null) {
      _userIdController.text = (widget.data["userId"] ?? "").toString();
      return;
    }

    setState(() {
      widget.data["userId"] = result;
      _userIdController.text = result;
      _userIdError = null;
    });
  }

  Future<void> _showIconOptions() async {
    final result = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: HomeTone.bg(context),
      isScrollControlled: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 上のつまみ
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.pal.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),

                const SizedBox(height: 20),

                const Text(
                  "アイコンを変更",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 12),

                ListTile(
                  leading: AppIcon(AppIcons.camera, color: AppColors.primary),
                  title: const Text("カメラで撮影"),
                  onTap: () {
                    Navigator.pop(context, "camera");
                  },
                ),

                ListTile(
                  leading: AppIcon(AppIcons.images, color: AppColors.primary),
                  title: const Text("写真を選択"),
                  onTap: () {
                    Navigator.pop(context, "gallery");
                  },
                ),

                ListTile(
                  leading: AppIcon(AppIcons.trash, color: AppColors.red),
                  title: Text(
                    "アイコンを削除",
                    style: TextStyle(color: AppColors.red),
                  ),
                  onTap: () {
                    Navigator.pop(context, "delete");
                  },
                ),

                const SizedBox(height: 8),

                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                  },
                  child: Text(
                    "キャンセル",
                    style: TextStyle(color: context.pal.secondary),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || result == null) return;

    if (result == "camera") {
      await _pickImage(ImageSource.camera);
    } else if (result == "gallery") {
      await _pickImage(ImageSource.gallery);
    } else if (result == "delete") {
      setState(() {
        _selectedImage = null;
        _iconRemoved = true;
      });
    }
  }

  // ======================================================
  // 保存
  // ======================================================
  Future<void> _saveProfile() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      debugPrint("保存失敗: ユーザーがログインしていません");
      return;
    }

    setState(() {
      _isSaving = true;
      _userIdError = null;
      _saveError = null;
    });

    try {
      final String? oldIconUrl = widget.data["icon"];
      String? iconUrl = _iconRemoved ? "" : oldIconUrl;

      // ==========================================
      // ユーザーIDの重複チェック
      // （画像を上げる前に確かめる。だめなときに、使わない画像が残らないように）
      // ==========================================

      final userId = _userIdController.text.trim();

      // うまくいかない理由は、ユーザーIDの欄の下に赤い文字で出す
      if (userId.isEmpty) {
        setState(() => _userIdError = "ユーザーIDを入力してください");
        return;
      }

      // 変えたときだけ、登録と同じ決まりを確かめる
      final problem = userId == _savedUserId ? null : userIdProblem(userId);
      if (problem != null) {
        setState(() => _userIdError = problem);
        return;
      }

      // 同じユーザーIDを検索（変えたときだけ。圏外のときは確かめられないので、保存しない）
      var isUsed = false;
      if (userId != _savedUserId) {
        final existingUser = await serverOnly(
          FirebaseFirestore.instance
              .collection("users")
              .where("userId", isEqualTo: userId)
              .limit(2)
              .get,
        );
        isUsed = existingUser.docs.any((doc) => doc.id != user.uid);
      }

      // 自分以外が同じユーザーIDを使用している場合
      if (isUsed) {
        if (!mounted) return;

        setState(() => _userIdError = "このユーザーIDはすでに使用されています");

        return;
      }

      // ==========================================
      // アイコンが変更されている場合は、画像を上げる
      // ==========================================

      if (_selectedImage != null) {
        iconUrl = await IconStorage.upload(_selectedImage!);
      }

      // ==========================================
      // Firestoreへ保存
      // ==========================================

      await saveOrQueue(
        FirebaseFirestore.instance.collection("users").doc(user.uid).set({
          "name": _nameController.text.trim(),
          "userId": userId,
          "icon": iconUrl ?? "",
          "comment": _commentController.text.trim(),
          // 自由項目（見出しか中身が空の行は、入れない）
          "customFields": CustomProfileField.toSave(_customFields),
          // 一覧からえらんだものだけ保存する（前の自由入力のままなら、変えない）
          if (ProfileOptions.isGrade(_grade)) "grade": _grade,
          if (ProfileOptions.isGoal(_goal)) "goal": _goal,
        }, SetOptions(merge: true)),
      );

      // 新しいアイコンにしたら、前のアイコンは ImageKit から消す
      if (iconUrl != oldIconUrl) {
        unawaited(IconStorage.deleteOld(oldIconUrl));
      }

      // ==========================================
      // 現在の画面にも保存した画像を反映
      // ==========================================

      widget.data["icon"] = iconUrl ?? "";

      widget.data["comment"] = _commentController.text.trim();
      widget.data["customFields"] = CustomProfileField.toSave(_customFields);
      if (ProfileOptions.isGrade(_grade)) widget.data["grade"] = _grade;
      if (ProfileOptions.isGoal(_goal)) widget.data["goal"] = _goal;

      if (!mounted) return;

      // 保存できたら、そのまま前の画面へ戻る
      Navigator.pop(context, true);
    } catch (e, stackTrace) {
      debugPrint("プロフィール保存エラー: $e");

      debugPrint(stackTrace.toString());

      if (!mounted) return;

      // 画面のいちばん上に赤い文字で出す
      setState(() => _saveError = "保存できませんでした。通信の状態を確かめてください");
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  // ======================================================
  // アイコン表示
  // ======================================================

  Widget _buildProfileIcon() {
    if (_selectedImage != null) {
      return ClipOval(
        child: SizedBox(
          width: 96,
          height: 96,
          child: Image.file(
            _selectedImage!,
            width: 96,
            height: 96,
            fit: BoxFit.fill,
          ),
        ),
      );
    }

    final icon = _iconRemoved ? "" : (widget.data["icon"] ?? "");

    if (icon.isNotEmpty) {
      return ClipOval(
        child: SizedBox(
          width: 96,
          height: 96,
          child: Image.network(icon, width: 96, height: 96, fit: BoxFit.fill),
        ),
      );
    }

    // 初期アイコン：マイページと同じ、灰色の丸に人のマーク
    return CircleAvatar(
      radius: 48,
      backgroundColor: HomeTone.fill(context),
      child: NoPhotoMark(diameter: 96, semanticLabel: '写真なし'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.data["name"] ?? "名前未設定";

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        backgroundColor: HomeTone.bg(context),

        appBar: AppBar(
          titleSpacing: 0,
          backgroundColor: HomeTone.bg(context),
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          elevation: 0,

          leading: IconButton(
            icon: AppIcon(AppIcons.arrowLeft, color: context.pal.text),
            onPressed: _confirmLeave,
          ),

          title: Text(
            "プロフィールを編集",
            // 字を大きくする設定でも、右のアイコンにぶつからないよう 1.3倍まで
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.3),
            style: TextStyle(
              color: context.pal.text,
              fontSize: 21,
              fontWeight: FontWeight.bold,
            ),
          ),

          actions: [
            FilledButton(
              onPressed: _isSaving ? null : _saveProfile,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                disabledBackgroundColor: AppColors.primary.withValues(
                  alpha: 0.5,
                ),
                disabledForegroundColor: Colors.white,
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 20),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.all(Radius.circular(10)),
                ),
              ),
              child: Text(
                _isSaving ? "保存中…" : "保存",
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),

        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(17, 4, 17, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 保存できなかったとき
              if (_saveError != null) ...[
                Center(
                  child: Text(
                    _saveError!,
                    style: TextStyle(fontSize: 13, color: AppColors.red),
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // ==========================================
              // アイコン（箱で囲まず、白い地にそのまま。押すと写真をえらべる）
              // ==========================================
              Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: _showIconOptions,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                    child: Column(
                      children: [
                        // カードを横いっぱいに広げる
                        const SizedBox(width: double.infinity),
                        _buildProfileIcon(),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          // ホームの灰色の小さなボタンと同じ
                          decoration: BoxDecoration(
                            color: HomeTone.fill(context),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AppIcon(
                                AppIcons.camera,
                                color: AppColors.primary,
                                size: 18,
                              ),
                              SizedBox(width: 6),
                              Text(
                                "アイコンを変更",
                                style: TextStyle(
                                  color: context.pal.text,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 26),

              // ==========================================
              // 名前
              // ==========================================
              const AppFieldLabel("名前"),

              GestureDetector(
                onTap: _editName,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 15,
                  ),
                  decoration: BoxDecoration(
                    color: HomeTone.fill(context),
                    borderRadius: BorderRadius.circular(appFieldRadius),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          name,
                          style: TextStyle(
                            fontSize: 15,
                            // fontWeight: FontWeight.bold,
                            color: context.pal.text,
                          ),
                        ),
                      ),
                      AppIcon(
                        AppIcons.pencilSimple,
                        size: 19,
                        color: context.pal.muted,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 28),

              // ==========================================
              // ユーザーID
              // ==========================================
              const AppFieldLabel("ユーザーID"),

              GestureDetector(
                onTap: _editUserId,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 15,
                  ),
                  decoration: BoxDecoration(
                    color: HomeTone.fill(context),
                    borderRadius: BorderRadius.circular(appFieldRadius),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _userIdController.text.isEmpty
                              ? "未設定"
                              : _userIdController.text,
                          style: TextStyle(
                            fontSize: 15,
                            //fontWeight: FontWeight.bold,
                            color: context.pal.text,
                          ),
                        ),
                      ),

                      AppIcon(
                        AppIcons.pencilSimple,
                        size: 19,
                        color: context.pal.muted,
                      ),
                    ],
                  ),
                ),
              ),

              if (_userIdError != null) ...[
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text(
                    _userIdError!,
                    style: TextStyle(fontSize: 13, color: AppColors.red),
                  ),
                ),
              ],

              const SizedBox(height: 28),

              // ==========================================
              // プロフィールコメント
              // ==========================================
              const AppFieldLabel("プロフィールコメント"),

              TextField(
                controller: _commentController,
                maxLength: 50,
                maxLines: 3,
                decoration: appFieldDecoration(context, "プロフィールコメントを入力する"),
              ),

              const SizedBox(height: 20),

              ProfileEditFields(
                grade: _grade,
                goal: _goal,
                onGradeChanged: (v) => setState(() => _grade = v),
                onGoalChanged: (v) => setState(() => _goal = v),
              ),

              // 自由項目（見出しも中身も自分で書く）
              CustomFieldsEditor(
                fields: _customFields,
                onAdd: () =>
                    setState(() => _customFields.add(CustomProfileField())),
                onRemove: (index) => setState(() {
                  _customFields.removeAt(index).dispose();
                }),
              ),

              const SizedBox(height: 20),

              Center(
                child: Text(
                  "プロフィール情報を変更すると他のユーザーにも表示されます",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.pal.secondary, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
