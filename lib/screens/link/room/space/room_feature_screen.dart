// ======================================================================
// 【画面】ルームの機能画面の共通レイアウト（メンバー／チャット／共有ノート）
//
// 主なクラス: RoomFeatureScreen
// 開き方: ルームの中（room_space_screen.dart）でメンバー・チャット・共有ノートを押す
// ・タイトルと中身（child）をまとめて表示する
// ・壁紙の設定はなくした（2026-12-11 に決定）
// ======================================================================

import 'package:flutter/material.dart';
import 'package:study_support_app/theme/app_palette.dart';

class RoomFeatureScreen extends StatelessWidget {
  final String title;
  final Widget child;

  const RoomFeatureScreen({
    super.key,
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return Scaffold(
      // キーボードの高さは、中身（チャットの入力欄など）が自分で合わせる
      resizeToAvoidBottomInset: false,
      backgroundColor: p.card,
      appBar: AppBar(
        backgroundColor: p.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,

        // 文字の位置は、ほかの画面（Q&A・ユーザー検索・ルームの中など）と同じ
        // （戻るボタンのすぐ右に、左寄せで出す）
        titleSpacing: 0,
        iconTheme: IconThemeData(color: p.text),

        title: Text(
          title,
          style: TextStyle(
            color: p.text,
            fontSize: 19,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: child,
    );
  }
}
