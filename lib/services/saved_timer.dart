// ======================================================================
// 【しくみ】スマホに覚えておく、計測中のタイマー
//
// 主なクラス: SavedTimer
// ・アプリを閉じても計測を続けるために、始めた時刻などを SharedPreferences に入れる
// ・画面のタイマー（stopwatch_widget.dart）と、通知のタイマー（timer_service.dart）で使う
// ・1回の計測は12時間まで（止め忘れで、長すぎる時間が記録されないように）
// ======================================================================

import 'package:shared_preferences/shared_preferences.dart';

class SavedTimer {
  SavedTimer._();

  static const running = 'studyTimerRunning';
  static const startTime = 'studyTimerStartTime';
  static const base = 'studyTimerBaseMilliseconds';
  static const countdownTarget = 'studyTimerCountdownTarget';

  // アプリを閉じているあいだに、通知の「停止」などで止まった時刻
  static const stoppedAt = 'studyTimerStoppedAt';

  // 通知のタイマーが動いていた、最後の時刻（1分ごとに入れる）
  static const lastAlive = 'studyTimerLastAlive';

  static const maxSession = Duration(hours: 12);

  // 計測が終わったので、覚えていることを消す
  static Future<void> clear(SharedPreferences prefs) async {
    await prefs.setBool(running, false);
    for (final key in [
      startTime,
      base,
      countdownTarget,
      stoppedAt,
      lastAlive,
    ]) {
      await prefs.remove(key);
    }
  }

  // 計測が終わった時刻（まだ続いていれば null）。すべてミリ秒
  // ・止まった時刻がわかれば、その時刻
  // ・通知のタイマーがもう動いていなければ（電池切れなど）、最後に動いていた時刻
  // ・12時間をこえたら、始めてから12時間
  static int? endOf({
    required int start,
    required int now,
    required bool serviceRunning,
    int? stoppedAt,
    int? lastAlive,
  }) {
    final limit = start + maxSession.inMilliseconds;
    int? end;

    if (stoppedAt != null && stoppedAt >= start) {
      end = stoppedAt;
    } else if (!serviceRunning && lastAlive != null && lastAlive >= start) {
      end = lastAlive;
    }

    if ((end ?? now) >= limit) return limit;
    return end;
  }
}
