// ======================================================================
// 【しくみ】ホームの壁紙（利用者がえらんだ写真）
//
// 主なクラス: HomeWallpaper
// 使う場所: home_screen.dart（表示）／wallpaper_sheet.dart（えらぶ画面）
// ・写真はアプリの中に写して覚えておく（サーバーには送らない）
// ・アカウントごとに覚える（同じスマホで別の人が入っても、写真は見えない）
// ======================================================================

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HomeWallpaper {
  HomeWallpaper._();

  static String _key(String uid) => 'home_wallpaper_$uid';

  // 写真の場所（えらんでいないときは null）
  static final ValueNotifier<String?> path = ValueNotifier<String?>(null);

  static Future<void> load(String uid) async {
    path.value = null;

    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_key(uid));
      if (saved != null && await File(saved).exists()) path.value = saved;
    } catch (e) {
      debugPrint('壁紙を読みこめませんでした: $e');
    }
  }

  // 失敗したときは例外を投げる（前の壁紙はそのまま残る）
  static Future<void> set(String uid, File photo) async {
    final prefs = await SharedPreferences.getInstance();
    final old = prefs.getString(_key(uid));

    // 毎回ちがう名前にする（同じ名前だと、前の写真が表示されたままになる）
    final dir = await getApplicationDocumentsDirectory();
    final name = 'wallpaper_${uid}_${DateTime.now().millisecondsSinceEpoch}';
    final copy = await photo.copy('${dir.path}/$name');

    await prefs.setString(_key(uid), copy.path);
    path.value = copy.path;

    await _delete(old);
  }

  static Future<void> clear(String uid) async {
    path.value = null;

    try {
      final prefs = await SharedPreferences.getInstance();
      final old = prefs.getString(_key(uid));
      await prefs.remove(_key(uid));
      await _delete(old);
    } catch (e) {
      debugPrint('壁紙を消せませんでした: $e');
    }
  }

  static Future<void> _delete(String? filePath) async {
    if (filePath == null) return;

    try {
      await File(filePath).delete();
    } catch (e) {
      debugPrint('前の壁紙を消せませんでした: $e');
    }
  }
}
