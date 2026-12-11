// ======================================================================
// 【画面】ルームの機能画面の共通レイアウト（メンバー／チャット／共有ノート）
//
// 主なクラス: RoomFeatureScreen
// 開き方: ルームの中（room_space_screen.dart）でメンバー・チャット・共有ノートを押す
// ・タイトルと中身（child）をまとめて表示する
// ・壁紙の設定はなくした（2026-12-11 に決定）
// ======================================================================

import 'package:flutter/material.dart';
import 'package:study_support_app/theme/home_tone.dart';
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
      backgroundColor: HomeTone.bg(context),
      appBar: AppBar(
        titleSpacing: 0,
        backgroundColor: HomeTone.bg(context),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,

        // 文字の位置は、ほかの画面（Q&A・ユーザー検索・ルームの中など）と同じ
        iconTheme: IconThemeData(color: p.text),

        title: Text(
          title,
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
      body: child,
    );
  }
}
