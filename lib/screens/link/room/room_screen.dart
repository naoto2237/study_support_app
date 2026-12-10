// ======================================================================
// 【画面】ルーム（「自分のルーム」と「ルームをさがす」の切りかえ）
//
// 主なクラス: RoomScreen
// 開き方: Link 画面の「ルーム」
// ・自分のルーム: create_tab/create_room_tab.dart（ルームを作る・作ったルーム）
// ・ルームをさがす: search_tab/search_room_tab.dart（公開ルーム）
// ・切りかえても、それぞれの入力やスクロールの位置は残す（IndexedStack）
// ======================================================================

import 'package:study_support_app/theme/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:study_support_app/theme/app_palette.dart';

import 'package:study_support_app/screens/link/link_widgets.dart';
import 'package:study_support_app/screens/link/room/create_tab/create_room_tab.dart';
import 'package:study_support_app/screens/link/room/search_tab/search_room_tab.dart';
import 'package:study_support_app/screens/notification/notification_bell.dart';

class RoomScreen extends StatefulWidget {
  const RoomScreen({super.key});

  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<RoomScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return Scaffold(
      backgroundColor: p.page,
      appBar: AppBar(
        // 戻る矢印のすぐ右に画面の名前を出す（ほかの画面と同じ位置）
        titleSpacing: 0,
        backgroundColor: p.page,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: false,
        leading: IconButton(
          icon: AppIcon(AppIcons.arrowLeft, color: p.text),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          "ルーム",
          style: TextStyle(
            color: p.text,
            fontSize: 19,
            fontWeight: FontWeight.bold,
          ),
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
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 14),
            child: LinkSegmented(
              labels: const ["自分のルーム", "ルームをさがす"],
              selected: _tab,
              onSelected: (i) {
                FocusScope.of(context).unfocus();
                setState(() => _tab = i);
              },
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: const [CreateRoomTab(), SearchRoomTab()],
            ),
          ),
        ],
      ),
    );
  }
}
