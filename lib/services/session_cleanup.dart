// ======================================================================
// 【しくみ】ログアウト・アカウント削除のときの片づけ
//
// 主なクラス: SessionCleanup
// 使う場所: settings_screen.dart（ログアウト）／account_deleter.dart（アカウント削除）
// ・同じスマホで次に入った人に、前の人の時間・目標・計測中のタイマーが残らないようにする
// ======================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:study_support_app/main.dart' as app;
import 'package:study_support_app/services/current_subject.dart';
import 'package:study_support_app/services/home_wallpaper.dart';
import 'package:study_support_app/services/study_timer_remote.dart';

class SessionCleanup {
  SessionCleanup._();

  // ログアウトの前：タイマーを止めて、そこまでの時間を記録する
  static Future<void> before() async {
    await StudyTimerRemote.stop();

    try {
      // 記録が送られるまで、少しだけ待つ（通信がないときは、待ちつづけない）
      await FirebaseFirestore.instance.waitForPendingWrites().timeout(
        const Duration(seconds: 3),
      );
    } catch (e) {
      debugPrint('記録が送られるのを待てませんでした: $e');
    }
  }

  // ログアウトのあと：スマホに覚えている値を、はじめに戻す
  static Future<void> after() async {
    app.todayStudySeconds.value = 0;
    app.weeklyStudySeconds.value = 0;
    app.dailyTargetHours.value = 0;
    app.todayStudyLoaded.value = false;
    HomeWallpaper.path.value = null;

    await CurrentSubject.set(null);
  }
}
