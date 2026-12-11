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
import 'package:study_support_app/theme/line_tab_bar.dart';
import 'package:study_support_app/theme/home_tone.dart';
import 'package:study_support_app/theme/app_palette.dart';

import 'package:study_support_app/screens/link/room/create_tab/create_room_tab.dart';
import 'package:study_support_app/screens/link/room/search_tab/search_room_tab.dart';
import 'package:study_support_app/screens/notification/notification_bell.dart';

class RoomScreen extends StatefulWidget {
  const RoomScreen({super.key});

  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<RoomScreen>
    with SingleTickerProviderStateMixin {
  int _tab = 0;

  // 学習記録と同じ、字の下に細い線のタブ
  late final TabController _tabs = TabController(length: 2, vsync: this)
    ..addListener(() {
      if (_tabs.index != _tab) {
        FocusScope.of(context).unfocus();
        setState(() => _tab = _tabs.index);
      }
    });

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;

    return Scaffold(
      backgroundColor: HomeTone.bg(context),
      appBar: AppBar(
        titleSpacing: 0,
        backgroundColor: HomeTone.bg(context),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: AppIcon(AppIcons.arrowLeft, color: p.text),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          "ルーム",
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
        actions: [
          NotificationBellButton(
            color: p.text,
            badgeBorderColor: HomeTone.bg(context),
          ),
        ],
        bottom: LineTabBar(
          controller: _tabs,
          labels: const ["自分のルーム", "ルームをさがす"],
        ),
      ),
      body: Column(
        children: [
          const SizedBox(height: 14),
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
