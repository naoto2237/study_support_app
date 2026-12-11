// ======================================================================
// 【画面】新しいルームの作成
//
// 主なクラス: RoomMakingScreen
// 開き方: 「作成」タブ（create_room_tab.dart）
// ・ルームの情報を入力して rooms / members に保存し、ルームの中へ進む
// ・旧ファイル名: room_making.dart
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:study_support_app/services/save_or_queue.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/theme/app_field.dart';
import 'package:study_support_app/theme/app_palette.dart';

import 'package:study_support_app/screens/link/room/space/room_space_screen.dart';
import 'package:study_support_app/theme/app_colors.dart';
import 'package:study_support_app/data/profile_options.dart';
import 'package:study_support_app/screens/link/room/room_tags.dart';

class RoomMakingScreen extends StatefulWidget {
  const RoomMakingScreen({super.key});

  @override
  State<RoomMakingScreen> createState() => _RoomMakingScreenState();
}

class _RoomMakingScreenState extends State<RoomMakingScreen> {
  // =========================================================
  // 0 = 全体公開
  // 1 = 非公開
  // =========================================================

  int _selectedVisibility = 0;

  final TextEditingController _titleController = TextEditingController();

  final TextEditingController _descriptionController = TextEditingController();

  bool _isCreating = false;

  // ルームのタグ（えらばなくてもよい。いくつかえらべる）
  List<String> _tags = [];

  // 作れなかったときに、作成ボタンの上に出す文（なければ出さない）
  String? _errorText;

  @override
  void initState() {
    super.initState();

    // 作成ボタンの押せる・押せないを、タイトルの入力に合わせて変える
    _titleController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  // =========================================================
  // ルーム作成
  // =========================================================

  Future<void> _createRoom() async {
    // -------------------------------------------------------
    // タイトルチェック
    // -------------------------------------------------------

    final title = _titleController.text.trim();

    final description = _descriptionController.text.trim();

    // タイトルが空のときは、ボタンが押せないようになっている
    if (title.isEmpty) return;

    try {
      setState(() {
        _isCreating = true;
        _errorText = null;
      });

      // -----------------------------------------------------
      // ログインユーザー取得
      // -----------------------------------------------------

      User? user = FirebaseAuth.instance.currentUser;

      // ログインしていない場合は匿名ログイン
      if (user == null) {
        final credential = await FirebaseAuth.instance.signInAnonymously();

        user = credential.user;
      }

      if (user == null) {
        throw Exception("ユーザー情報を取得できませんでした");
      }

      // -----------------------------------------------------
      // roomsに追加
      // -----------------------------------------------------

      // 圏外でも止まらないように、少し待ったら先へ進む（つながったときに送られる）
      final roomRef = FirebaseFirestore.instance.collection("rooms").doc();

      // ルームと作成者のメンバー登録を、1つの書きこみにまとめる
      // （片方だけ保存されて、作成者がいないルームができることを防ぐ。圏外でも6秒で先へ進む）
      final batch = FirebaseFirestore.instance.batch()
        ..set(roomRef, {
          "title": title,

          "description": description,

          // 0 = 公開
          // 1 = 非公開
          "isPublic": _selectedVisibility == 0,

          // タグ（ルームを探すときの絞り込みに使う）
          "tags": _tags,

          // ルームを作ったユーザー
          "ownerId": user.uid,

          // 作成日時
          "createdAt": FieldValue.serverTimestamp(),
        })
        ..set(roomRef.collection("members").doc(user.uid), {
          "joinedAt": FieldValue.serverTimestamp(),
        });
      await saveOrQueue(batch.commit());

      // -----------------------------------------------------
      // 画面遷移
      // -----------------------------------------------------

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => RoomSpaceScreen(roomTitle: title, roomId: roomRef.id),
        ),
      );
    } catch (e) {
      debugPrint("ルームの作成に失敗しました: $e");

      if (!mounted) return;

      // 作成ボタンの上に、赤い文字で出す
      setState(() {
        _errorText = "ルームを作成できませんでした。もう一度お試しください。";
      });
    } finally {
      if (mounted) {
        setState(() {
          _isCreating = false;
        });
      }
    }
  }

  static Color get _blue => AppColors.primary;

  // 公開設定の1枚分のカード（押すと選ぶ。選んだカードはうすい青の面とチェック）
  Widget _buildVisibilityOption({
    required int value,
    required IconData icon,
    required String title,
    required String subtitle,
    required Color textColor,
    required Color subtitleColor,
    required Color borderColor,
  }) {
    final selected = _selectedVisibility == value;

    // 箱にせず、Instagram の設定の行のように、下の細い線で区切る。右に丸のしるし
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          setState(() {
            _selectedVisibility = value;
          });
        },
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
                child: AppIcon(icon, size: 24, color: textColor),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 14, color: subtitleColor),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              // 選んでいるかどうかの丸
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? _blue : Colors.transparent,
                  border: Border.all(
                    color: selected ? _blue : borderColor,
                    width: 2,
                  ),
                ),
                child: selected
                    ? const AppIcon(
                        AppIcons.check,
                        size: 14,
                        color: Colors.white,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = HomeTone.bg(context);

    final cardColor = HomeTone.bg(context);

    final textColor = context.pal.text;

    final subtitleColor = context.pal.secondary;

    // 選んでいないときの丸のしるしの線（StoryRing のえらんでいない輪と同じ）
    final borderColor = HomeTone.ringOff(context);

    final canCreate = _titleController.text.trim().isNotEmpty && !_isCreating;

    return GestureDetector(
      onTap: () {
        FocusScope.of(context).unfocus();
      },

      child: Scaffold(
        backgroundColor: bgColor,

        appBar: AppBar(
          titleSpacing: 0,
          backgroundColor: cardColor,
          foregroundColor: textColor,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,

          title: Text(
            "ルームを作る",
            // 字を大きくする設定でも、右のアイコンにぶつからないよう 1.3倍まで
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.3),

            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
        ),

        body: SafeArea(
          child: Column(
            children: [
              // ==========================================
              // 入力欄（スクロールできる）
              // ==========================================
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(17, 4, 17, 16),

                  children: [
                    // ==========================================
                    // タイトル
                    // ==========================================
                    AppFieldLabel("ルームのタイトル"),

                    TextField(
                      controller: _titleController,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                      cursorColor: _blue,
                      textInputAction: TextInputAction.next,
                      decoration: appFieldDecoration(
                        context,
                        "例）TOEIC800点を目指す仲間のルーム",
                      ),
                    ),

                    const SizedBox(height: 20),

                    // ==========================================
                    // 説明
                    // ==========================================
                    AppFieldLabel("ルームの説明（なくても作れます）"),

                    TextField(
                      controller: _descriptionController,
                      minLines: 4,
                      maxLines: 8,
                      keyboardType: TextInputType.multiline,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 15,
                        height: 1.5,
                      ),
                      cursorColor: _blue,
                      decoration: appFieldDecoration(
                        context,
                        "このルームの目的や活動内容を書いてください",
                      ),
                    ),

                    const SizedBox(height: 20),

                    // ==========================================
                    // タグ（いくつかえらぶ。ルームを探すときの絞り込みに使う）
                    // ==========================================
                    AppFieldLabel(
                      "タグ（${ProfileOptions.maxRoomTags}つまで・なくても作れます）",
                    ),

                    RoomTagsField(
                      tags: _tags,
                      onChanged: (v) => setState(() => _tags = v),
                    ),

                    const SizedBox(height: 24),

                    // ==========================================
                    // 公開設定（2枚のカードから選ぶ）
                    // ==========================================
                    AppFieldLabel("公開設定"),

                    _buildVisibilityOption(
                      value: 0,
                      icon: AppIcons.globe,
                      title: "全体公開",
                      subtitle: "すべてのユーザーが参加できます",
                      textColor: textColor,
                      subtitleColor: subtitleColor,
                      borderColor: borderColor,
                    ),

                    const SizedBox.shrink(),

                    _buildVisibilityOption(
                      value: 1,
                      icon: AppIcons.lock,
                      title: "非公開",
                      subtitle: "自分だけが入れます",
                      textColor: textColor,
                      subtitleColor: subtitleColor,
                      borderColor: borderColor,
                    ),
                  ],
                ),
              ),

              // ==========================================
              // 作成ボタン（下に固定。タイトルが空のときは押せない）
              // ==========================================
              Container(
                padding: const EdgeInsets.fromLTRB(17, 10, 17, 12),
                decoration: BoxDecoration(color: cardColor),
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
                      height: 44,

                      child: ElevatedButton(
                        onPressed: canCreate ? _createRoom : null,

                        style: ElevatedButton.styleFrom(
                          backgroundColor: _blue,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: _isCreating
                              ? _blue
                              : HomeTone.fill(context),
                          // 押せないときは、灰色の面にうすい字（読める濃さ）
                          disabledForegroundColor: context.pal.muted,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),

                        child: _isCreating
                            ? const SizedBox(
                                width: 22,
                                height: 22,

                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2.5,
                                ),
                              )
                            : const Text(
                                "ルームを作成する",

                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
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
      ),
    );
  }
}
