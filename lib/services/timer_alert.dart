// ======================================================================
// 【しくみ】減るタイマーが終わったことを、音と振動で知らせる
//
// 主なクラス: TimerAlert
// ・Android の通知を出す（android/…/StudyLinkApp.kt）
// ・マナーモードなどの、スマホの設定にしたがう
// ======================================================================

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class TimerAlert {
  TimerAlert._();

  static const _channel = MethodChannel('study_link/timer_alert');

  static Future<void> show() => _call('show');

  // 前の「終わりました」を消す（残っていると、次に鳴らないため）
  static Future<void> cancel() => _call('cancel');

  static Future<void> _call(String method) async {
    if (kIsWeb) return;

    try {
      await _channel.invokeMethod<void>(method);
    } catch (e) {
      debugPrint('タイマーの終わりを知らせられませんでした: $e');
    }
  }
}
